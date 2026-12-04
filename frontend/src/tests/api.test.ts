import { describe, it, expect, vi, beforeEach } from 'vitest'
import { ApiClient, ApiError, errorMessage } from '../lib/api'
import type { TokenPair } from '../lib/types'

describe('ApiClient', () => {
  let memoryStore: TokenPair | null = null
  const mockStore = {
    get: () => memoryStore,
    set: (t: TokenPair | null) => {
      memoryStore = t
    },
  }

  beforeEach(() => {
    memoryStore = null
  })

  it('correctly tracks session state', () => {
    const client = new ApiClient(mockStore)
    expect(client.hasSession()).toBe(false)

    client.setSession({
      access_token: 'acc-123',
      refresh_token: 'ref-123',
      token_type: 'bearer',
      expires_in: 900,
    })
    expect(client.hasSession()).toBe(true)

    client.clearSession()
    expect(client.hasSession()).toBe(false)
  })

  it('attaches authorization header when authenticated', async () => {
    const mockFetch = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ id: 1, full_name: 'Alex' }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      })
    )

    const client = new ApiClient(mockStore, mockFetch as unknown as typeof fetch)
    client.setSession({
      access_token: 'test-token',
      refresh_token: 'test-refresh',
      token_type: 'bearer',
      expires_in: 900,
    })

    const res = await client.request<{ id: number; full_name: string }>('/auth/me')
    expect(res.full_name).toBe('Alex')
    expect(mockFetch).toHaveBeenCalledTimes(1)
    const [url, init] = mockFetch.mock.calls[0]
    expect(url).toBe('/api/v1/auth/me')
    expect((init.headers as Headers).get('Authorization')).toBe('Bearer test-token')
  })

  it('throws 401 when requesting authenticated route without a session', async () => {
    const client = new ApiClient(mockStore)
    await expect(client.request('/auth/me')).rejects.toThrow(ApiError)
  })

  it('attempts token refresh on 401 and retries original request', async () => {
    let callCount = 0
    const mockFetch = vi.fn().mockImplementation((url: string) => {
      callCount++
      if (url === '/api/v1/auth/me' && callCount === 1) {
        return Promise.resolve(new Response(JSON.stringify({ detail: 'Token expired' }), { status: 401 }))
      }
      if (url === '/api/v1/auth/refresh') {
        return Promise.resolve(
          new Response(
            JSON.stringify({
              access_token: 'new-access',
              refresh_token: 'new-refresh',
              token_type: 'bearer',
              expires_in: 900,
            }),
            { status: 200 }
          )
        )
      }
      if (url === '/api/v1/auth/me' && callCount >= 3) {
        return Promise.resolve(
          new Response(JSON.stringify({ id: 1, full_name: 'Alex Morgan' }), { status: 200 })
        )
      }
      return Promise.reject(new Error('Unexpected call'))
    })

    const client = new ApiClient(mockStore, mockFetch as unknown as typeof fetch)
    client.setSession({
      access_token: 'old-access',
      refresh_token: 'old-refresh',
      token_type: 'bearer',
      expires_in: 900,
    })

    const result = await client.request<{ id: number; full_name: string }>('/auth/me')
    expect(result.full_name).toBe('Alex Morgan')
    expect(mockStore.get()?.access_token).toBe('new-access')
  })

  it('formats validation errors cleanly', async () => {
    const mockFetch = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          detail: [
            { loc: ['body', 'email'], msg: 'value is not a valid email address' },
            { loc: ['body', 'password'], msg: 'String should have at least 12 characters' },
          ],
        }),
        { status: 422 }
      )
    )

    const client = new ApiClient(mockStore, mockFetch as unknown as typeof fetch)
    await expect(client.request('/auth/register', {}, false)).rejects.toThrow(
      'email: value is not a valid email address. password: String should have at least 12 characters'
    )
  })
})

describe('errorMessage helper', () => {
  it('extracts Error message', () => {
    expect(errorMessage(new Error('Network disconnected'))).toBe('Network disconnected')
  })

  it('provides fallback for non-Error values', () => {
    expect(errorMessage('some string')).toBe('Something went wrong. Please try again.')
    expect(errorMessage(null)).toBe('Something went wrong. Please try again.')
  })
})


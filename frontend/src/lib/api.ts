import type { TokenPair } from './types'

export class ApiError extends Error {
  constructor(public status: number, message: string) { super(message) }
}
interface TokenStore { get(): TokenPair | null; set(tokens: TokenPair | null): void }

export class ApiClient {
  private refreshing: Promise<void> | null = null
  private generation = 0
  constructor(private store: TokenStore, private transport: typeof fetch = fetch, private expired = () => {}) {}

  hasSession() { return Boolean(this.store.get()) }
  setSession(tokens: TokenPair | null) { this.generation++; this.store.set(tokens) }
  clearSession() { this.setSession(null); this.expired() }

  private async parse(response: Response) {
    if (response.ok && response.headers.get('Content-Type')?.startsWith('image/')) return response.blob()
    const data = await response.json().catch(() => null)
    if (!response.ok) {
      const detail = data?.detail
      const message = typeof detail === 'string' ? detail : Array.isArray(detail)
        ? detail.map((item: {loc?: string[]; msg?: string}) => `${item.loc?.slice(1).join(' ') || 'Input'}: ${item.msg || 'Invalid value'}`).join('. ')
        : response.status >= 500 ? 'We couldn’t reach the service. Please try again shortly.' : 'Something went wrong. Please try again.'
      const wait = response.headers.get('Retry-After')
      throw new ApiError(response.status, response.status === 429 && wait ? `Too many attempts. Please wait ${wait} seconds before trying again.` : message)
    }
    return data
  }

  private async send(path: string, init: RequestInit, access?: string) {
    const headers = new Headers(init.headers)
    if (init.body && !(init.body instanceof FormData) && !headers.has('Content-Type')) {
      headers.set('Content-Type', 'application/json')
    }
    if (access) headers.set('Authorization', `Bearer ${access}`)
    try { return await this.transport(`/api/v1${path}`, { ...init, headers }) }
    catch { throw new ApiError(0, 'Unable to connect. Check your connection and that the backend is running.') }
  }

  private refresh() {
    if (!this.refreshing) {
      const version = this.generation
      const token = this.store.get()?.refresh_token
      this.refreshing = (async () => {
        if (!token) throw new ApiError(401, 'Please sign in to continue.')
        try {
          const response = await this.send('/auth/refresh', { method: 'POST', body: JSON.stringify({refresh_token: token}) })
          const tokens = await this.parse(response) as TokenPair
          if (version !== this.generation) throw new ApiError(401, 'Session changed. Please sign in again.')
          this.store.set(tokens)
        } catch (error) {
          if (error instanceof ApiError && error.status === 401 && version === this.generation) this.clearSession()
          throw error
        }
      })().finally(() => { this.refreshing = null })
    }
    return this.refreshing
  }

  async request<T>(path: string, init: RequestInit = {}, authenticated = true): Promise<T> {
    const access = authenticated ? this.store.get()?.access_token : undefined
    if (authenticated && !access) throw new ApiError(401, 'Please sign in to continue.')
    const version = this.generation
    let response = await this.send(path, init, access)
    if (response.status === 401 && authenticated) {
      if (version !== this.generation) throw new ApiError(401, 'Your session has ended.')
      // Reuse a token already rotated by another concurrent request.
      if (this.store.get()?.access_token === access) await this.refresh()
      if (!this.store.get()) throw new ApiError(401, 'Please sign in again.')
      response = await this.send(path, init, this.store.get()?.access_token)
      if (response.status === 401) this.clearSession()
    }
    return this.parse(response) as Promise<T>
  }
}

const STORAGE_KEY = 'aurum.session.v1'
let memory: TokenPair | null = null
const store: TokenStore = {
  get() {
    try {
      const raw = sessionStorage.getItem(STORAGE_KEY)
      if (!raw) return memory
      const value = JSON.parse(raw)
      return typeof value.access_token === 'string' && typeof value.refresh_token === 'string' ? value : null
    } catch { return memory }
  },
  set(tokens) {
    memory = tokens
    try { if (tokens) sessionStorage.setItem(STORAGE_KEY, JSON.stringify(tokens)); else sessionStorage.removeItem(STORAGE_KEY) } catch { /* memory-only fallback */ }
  },
}
export const api = new ApiClient(store, (...args) => fetch(...args), () => window.dispatchEvent(new Event('aurum:session-ended')))
export const body = (value: unknown): RequestInit => ({ method: 'POST', body: JSON.stringify(value) })
export const errorMessage = (error: unknown) => error instanceof Error ? error.message : 'Something went wrong. Please try again.'

export async function downloadReportCsv(gymId: number, reportType: string, startDate?: string, endDate?: string) {
  const token = store.get()?.access_token
  const params = new URLSearchParams({ report_type: reportType })
  if (startDate) params.set('start_date', startDate)
  if (endDate) params.set('end_date', endDate)

  const res = await fetch(`/api/v1/gyms/${gymId}/reports/export/csv?${params.toString()}`, {
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  })
  if (!res.ok) {
    const errData = await res.json().catch(() => null)
    throw new Error(errData?.detail || 'Failed to download CSV export.')
  }
  const blob = await res.blob()
  const url = window.URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `aurum_${reportType}_report_${startDate || 'all'}_${endDate || 'all'}.csv`
  document.body.appendChild(a)
  a.click()
  a.remove()
  window.URL.revokeObjectURL(url)
}


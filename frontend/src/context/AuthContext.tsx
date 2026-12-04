import { createContext, useCallback, useContext, useEffect, useState } from 'react'
import type { ReactNode } from 'react'
import { api, ApiError, body, errorMessage } from '../lib/api'
import type { TokenPair, User } from '../lib/types'

interface AuthState {
  user: User | null; loading: boolean; error: string
  reload: () => Promise<User | null>
  login: (email: string, password: string) => Promise<User>
  logout: (all?: boolean) => Promise<void>
}
const Context = createContext<AuthState | null>(null)

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const reload = useCallback(async () => {
    setError('')
    if (!api.hasSession()) { setUser(null); setLoading(false); return null }
    try {
      const profile = await api.request<User>('/auth/me')
      setUser(profile)
      return profile
    } catch (err) {
      if (err instanceof ApiError && err.status === 401) setUser(null)
      else setError(errorMessage(err))
      return null
    } finally { setLoading(false) }
  }, [])
  useEffect(() => {
    void reload()
    const ended = () => { setUser(null); setError(''); setLoading(false) }
    window.addEventListener('aurum:session-ended', ended)
    return () => window.removeEventListener('aurum:session-ended', ended)
  }, [reload])
  async function login(email: string, password: string) {
    const pair = await api.request<TokenPair>('/auth/login', body({email, password}), false)
    api.setSession(pair)
    const profile = await api.request<User>('/auth/me')
    setUser(profile); setError('')
    return profile
  }
  async function logout(all = false) {
    await api.request(`/auth/${all ? 'logout-all' : 'logout'}`, {method: 'POST'})
    api.clearSession()
    setUser(null)
  }
  return <Context.Provider value={{user, loading, error, reload, login, logout}}>{children}</Context.Provider>
}
export function useAuth() {
  const value = useContext(Context)
  if (!value) throw new Error('AuthProvider is required')
  return value
}

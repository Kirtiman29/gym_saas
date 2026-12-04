import { createContext, useCallback, useContext, useEffect, useState } from 'react'
import type { ReactNode } from 'react'
import { api, errorMessage } from '../lib/api'
import type { Membership } from '../lib/types'
import { useAuth } from './AuthContext'

interface ClubState {
  clubs: Membership[]; selected: Membership | null; loading: boolean; error: string
  select: (id: number) => void; reload: () => Promise<void>
}
const Context = createContext<ClubState | null>(null)
export function ClubProvider({children}: {children: ReactNode}) {
  const {user} = useAuth()
  const [clubs, setClubs] = useState<Membership[]>([])
  const [selectedId, setSelectedId] = useState<number | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const reload = useCallback(async () => {
    setError(''); setLoading(true)
    try {
      const result: Membership[] = []
      for (let offset = 0; ; offset += 100) {
        const page = await api.request<Membership[]>(`/gyms?offset=${offset}&limit=100`)
        result.push(...page)
        if (page.length < 100) break
      }
      setClubs(result)
    } catch(err) {setError(errorMessage(err))} finally {setLoading(false)}
  }, [])
  useEffect(() => {void reload()}, [reload])
  useEffect(() => {try {setSelectedId(Number(localStorage.getItem(`aurum.club.${user?.id}`)) || null)} catch {/* preferences are optional */}}, [user?.id])
  function select(id: number) {setSelectedId(id); try {localStorage.setItem(`aurum.club.${user?.id}`, String(id))} catch {/* optional */}}
  const selected = clubs.find(item => item.gym.id === selectedId) || clubs[0] || null
  return <Context.Provider value={{clubs, selected, loading, error, select, reload}}>{children}</Context.Provider>
}
export function useClubs() {const context = useContext(Context); if (!context) throw new Error('ClubProvider is required'); return context}

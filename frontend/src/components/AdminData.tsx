import { useEffect, useState } from 'react'
import { Alert } from './ui'
import { api, errorMessage } from '../lib/api'

export function useAdminData<T>(url: string, revision = 0) {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [attempt, setAttempt] = useState(0)
  useEffect(() => {
    let alive = true
    setLoading(true)
    setData(null)
    setError('')
    api.request<T>(url).then(value => { if (alive) setData(value) })
      .catch(err => { if (alive) setError(errorMessage(err)) })
      .finally(() => { if (alive) setLoading(false) })
    return () => { alive = false }
  }, [url, revision, attempt])
  return { data, loading, error, retry: () => setAttempt(value => value + 1) }
}

export function AdminError({ error, retry }: { error: string; retry: () => void }) {
  return <div className="admin-error"><Alert>{error}</Alert><button type="button" className="button secondary" onClick={retry}>Try again</button></div>
}

export function AdminPagination({ page, total, size, onPage }: { page: number; total: number; size: number; onPage: (page: number) => void }) {
  return <div className="table-footer"><span>{total} results · Page {page + 1} of {Math.max(1, Math.ceil(total / size))}</span><div>
    <button type="button" className="button secondary" disabled={page === 0} onClick={() => onPage(page - 1)}>Previous page</button>
    <button type="button" className="button secondary" disabled={(page + 1) * size >= total} onClick={() => onPage(page + 1)}>Next page</button>
  </div></div>
}

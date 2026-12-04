import { useState } from 'react'
import { Link, useSearchParams } from 'react-router'
import { AdminError, AdminPagination, useAdminData } from '../components/AdminData'
import { EmptyState, PageTitle, Spinner } from '../components/ui'
import type { AuditList } from '../lib/types'

const SIZE = 20
const keys = ['gym_id', 'actor_id', 'event', 'date_from', 'date_to'] as const

export default function AdminAudit() {
  const [params] = useSearchParams()
  return <AuditHistory key={params.toString()} initialGym={params.get('gym_id') || ''} />
}

function AuditHistory({ initialGym }: { initialGym: string }) {
  const initial = { gym_id: initialGym, actor_id: '', event: '', date_from: '', date_to: '' }
  const [draft, setDraft] = useState(initial)
  const [filters, setFilters] = useState(initial)
  const [page, setPage] = useState(0)
  const params = new URLSearchParams({ offset: String(page * SIZE), limit: String(SIZE) })
  keys.forEach(key => { if (filters[key].trim()) params.set(key, filters[key].trim()) })
  const result = useAdminData<AuditList>(`/admin/audit-logs?${params}`)
  return <>
    <PageTitle eyebrow="PLATFORM ACTIVITY" title="Audit history" description="Recorded account, gym and membership-plan events, newest first. Dates and times are shown in UTC." action={<Link className="button secondary" to="/admin">Back to administration</Link>} />
    <section className="panel admin-detail-panel">
      <form className="admin-filters" onSubmit={event => { event.preventDefault(); setPage(0); setFilters({...draft}) }}>
        {keys.map(key => <label key={key}>{({gym_id: 'Gym ID', actor_id: 'Actor ID', event: 'Event contains', date_from: 'From date (UTC)', date_to: 'To date (UTC)'})[key]}
          <input type={key.endsWith('_id') ? 'number' : key.startsWith('date_') ? 'date' : 'text'} min={key.endsWith('_id') ? 1 : key === 'date_to' ? draft.date_from || undefined : undefined} step={key.endsWith('_id') ? 1 : undefined} maxLength={key === 'event' ? 64 : undefined} value={draft[key]} onChange={event => setDraft({...draft, [key]: event.target.value})} />
        </label>)}
        <button type="submit" className="button secondary">Apply filters</button>
        <button type="button" className="button ghost" onClick={() => { const empty = {gym_id: '', actor_id: '', event: '', date_from: '', date_to: ''}; setDraft(empty); setFilters(empty); setPage(0) }}>Clear filters</button>
      </form>
      <p className="muted">Names reflect current accounts and gyms. This history contains recorded event names and references; previous field values are not recorded.</p>
      {result.loading ? <Spinner label="Loading audit history…" /> : result.error ? <AdminError error={result.error} retry={result.retry} /> : result.data && <>
        {!result.data.items.length ? <EmptyState title="No events found.">Try a different date range or clear the filters.</EmptyState> : <div className="table-scroll"><table><thead><tr><th>Time (UTC)</th><th>Event</th><th>Actor</th><th>Gym</th></tr></thead><tbody>
          {result.data.items.map(entry => <tr key={entry.id}><td><time dateTime={entry.created_at}>{new Date(entry.created_at).toLocaleString('en-GB', {timeZone: 'UTC'})}</time><small>Event #{entry.id}</small></td><td><code>{entry.event}</code></td><td>{entry.actor_name || 'System / unavailable'}{entry.actor_id !== null && <small>User #{entry.actor_id}</small>}</td><td>{entry.gym_id !== null ? <Link className="text-link" to={`/admin/gyms/${entry.gym_id}`}>{entry.gym_name || 'Gym'} #{entry.gym_id}</Link> : 'No gym / unavailable'}</td></tr>)}
        </tbody></table></div>}
        <AdminPagination page={page} total={result.data.total} size={SIZE} onPage={setPage} />
      </>}
    </section>
  </>
}

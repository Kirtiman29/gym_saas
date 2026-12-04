import { useState } from 'react'
import { Link, useParams } from 'react-router'
import { AdminError, AdminPagination, useAdminData } from '../components/AdminData'
import { EmptyState, PageTitle, Spinner, Status } from '../components/ui'
import type { AdminGym, PlanList } from '../lib/types'

const SIZE = 10

export default function AdminGymDetails() {
  const { id = '' } = useParams()
  return <GymDetails key={id} id={id} />
}

function GymDetails({ id }: { id: string }) {
  const gym = useAdminData<AdminGym>(`/admin/gyms/${id}`)
  return <>
    <PageTitle eyebrow="PLATFORM DIRECTORY" title={gym.data?.name ?? 'Gym details'} description="Gym information and owner accounts across your platform." action={<Link to="/admin" className="button secondary">Back to administration</Link>} />
    {gym.loading ? <Spinner label="Loading gym details…" /> : gym.error ? <AdminError error={gym.error} retry={gym.retry} /> : gym.data && <>
      <div className="admin-detail-grid">
        <section className="panel admin-detail-panel"><div className="panel-heading"><h2>Gym information</h2><Status value={gym.data.status} /></div>
          <dl className="admin-facts"><dt>Gym ID</dt><dd>#{gym.data.id}</dd><dt>Email</dt><dd>{gym.data.email || 'Not provided'}</dd><dt>Phone</dt><dd>{gym.data.phone || 'Not provided'}</dd><dt>Address</dt><dd>{gym.data.address || 'Not provided'}</dd></dl>
          <Link className="text-link" to={`/admin/audit?gym_id=${id}`}>View this gym's audit history</Link>
        </section>
        <section className="panel admin-detail-panel"><div className="panel-heading"><h2>Owner details</h2></div>
          {!gym.data.owners.length ? <p className="muted">No owner is assigned to this gym.</p> : gym.data.owners.map(owner => <article className="admin-owner" key={owner.id}>
            <h3>{owner.full_name}</h3><p>{owner.email}</p><small>User #{owner.id}</small>
            <dl className="admin-facts"><dt>Account</dt><dd>{owner.is_active ? 'Active' : 'Inactive'}</dd><dt>Email</dt><dd>{owner.is_email_verified ? 'Verified' : 'Not verified'}</dd><dt>Gym access</dt><dd>{owner.membership_active ? 'Active' : 'Inactive'}</dd></dl>
          </article>)}
        </section>
      </div>
      <GymPlans id={id} />
    </>}
  </>
}

function GymPlans({ id }: { id: string }) {
  const [page, setPage] = useState(0)
  const [search, setSearch] = useState('')
  const [q, setQ] = useState('')
  const [status, setStatus] = useState('')
  const params = new URLSearchParams({ offset: String(page * SIZE), limit: String(SIZE), q })
  if (status) params.set('is_active', status)
  const result = useAdminData<PlanList>(`/admin/gyms/${id}/plans?${params}`)
  return <section className="panel admin-detail-panel">
    <div className="panel-heading"><div><p className="eyebrow">READ-ONLY CATALOG</p><h2>Membership plans</h2></div><span className="admin-badge">Read-only</span></div>
    <p className="muted">Pricing and plan changes are managed by the gym owner. Plans remain visible here when a gym is inactive or suspended.</p>
    <form className="admin-filters" onSubmit={event => { event.preventDefault(); setPage(0); setQ(search.trim()) }}>
      <label>Search plans<input value={search} maxLength={100} onChange={event => setSearch(event.target.value)} placeholder="Plan name" /></label>
      <label>Plan status<select value={status} onChange={event => { setStatus(event.target.value); setPage(0) }}><option value="">All plans</option><option value="true">Active</option><option value="false">Inactive</option></select></label>
      <button className="button secondary" type="submit">Search</button>
      <button className="button ghost" type="button" onClick={() => {setSearch(''); setQ(''); setStatus(''); setPage(0)}}>Clear filters</button>
    </form>
    {result.loading ? <Spinner label="Loading membership plans…" /> : result.error ? <AdminError error={result.error} retry={result.retry} /> : result.data && <>
      {!result.data.items.length ? <EmptyState title="No plans found.">No membership plans match these filters.</EmptyState> : <div className="table-scroll"><table><thead><tr><th>Plan</th><th>Price</th><th>Duration</th><th>Status</th></tr></thead><tbody>
        {result.data.items.map(plan => <tr key={plan.id}><td><strong>{plan.name}</strong><small className="admin-description">{plan.description || 'No description'}</small></td><td>{new Intl.NumberFormat('en-IN', {style: 'currency', currency: plan.currency}).format(Number(plan.price))}</td><td>{plan.duration_value} {plan.duration_unit === 'months' ? 'calendar months' : 'days'}</td><td><Status value={plan.is_active ? 'active' : 'inactive'} /></td></tr>)}
      </tbody></table></div>}
      <AdminPagination page={page} total={result.data.total} size={SIZE} onPage={setPage} />
    </>}
  </section>
}

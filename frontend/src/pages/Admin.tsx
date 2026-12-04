import { ArrowLeft, ArrowRight, Building2, LoaderCircle, Shield } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Link } from 'react-router'
import { AdminError, useAdminData } from '../components/AdminData'
import { Alert, Dialog, EmptyState, PageTitle, Spinner, Status } from '../components/ui'
import { api, errorMessage } from '../lib/api'
import type { AdminCounts, Gym, GymStatus } from '../lib/types'
import { useClubs } from '../context/ClubContext'

const PAGE_SIZE = 10

export default function Admin() {
  const [gyms, setGyms] = useState<Gym[]>([])
  const [page, setPage] = useState(0)
  const [hasNext, setHasNext] = useState(false)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [attempt, setAttempt] = useState(0)
  const [pending, setPending] = useState<{ gym: Gym; status: GymStatus } | null>(null)
  const [busy, setBusy] = useState(false)
  const [dialogError, setDialogError] = useState('')
  const { reload } = useClubs()
  const counts = useAdminData<AdminCounts>('/admin/overview', attempt)

  useEffect(() => {
    let alive = true
    setLoading(true)
    setError('')
    api
      .request<Gym[]>(`/admin/gyms?offset=${page * PAGE_SIZE}&limit=${PAGE_SIZE + 1}`)
      .then((data) => {
        if (alive) {
          setGyms(data.slice(0, PAGE_SIZE))
          setHasNext(data.length > PAGE_SIZE)
        }
      })
      .catch((err) => {
        if (alive) setError(errorMessage(err))
      })
      .finally(() => {
        if (alive) setLoading(false)
      })
    return () => {
      alive = false
    }
  }, [page, attempt])

  async function updateStatus() {
    if (!pending) return
    setBusy(true)
    setDialogError('')
    try {
      const updated = await api.request<Gym>(`/admin/gyms/${pending.gym.id}/status`, {
        method: 'PATCH',
        body: JSON.stringify({ status: pending.status }),
      })
      setGyms((old) => old.map((g) => (g.id === updated.id ? updated : g)))
      setSuccess(`Status of "${updated.name}" changed to ${updated.status}.`)
      setPending(null)
      setAttempt(value => value + 1)
      await reload()
    } catch (err) {
      setDialogError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <>
      <PageTitle
        eyebrow="THE WIDER PERSPECTIVE"
        title="Platform Administration"
        description="Manage registered gyms, monitor account health, and control gym statuses across the platform."
        action={
          <span className="admin-badge">
            <Shield size={15} />
            Platform administrator
          </span>
        }
      />

      <div className="admin-links"><Link className="button secondary" to="/admin/audit">View audit history</Link></div>
      {counts.error ? <AdminError error={counts.error} retry={counts.retry} /> : (
        <section className="stat-grid" aria-label="Platform gym counts" aria-busy={counts.loading}>
          {(['total', 'active', 'inactive', 'suspended'] as const).map(key => <div className="stat-card" key={key}>
            <div className="stat-top"><span>{key === 'total' ? 'Total gyms' : `${key[0].toUpperCase()}${key.slice(1)} gyms`}</span><Building2 size={18} /></div>
            <strong>{counts.loading ? '…' : counts.data?.[key] ?? '—'}</strong><span className="stat-caption">Across the platform</span>
          </div>)}
        </section>
      )}

      {success && <Alert success>{success}</Alert>}
      {error && (
        <>
          <Alert>{error}</Alert>
          <button
            className="button secondary"
            type="button"
            onClick={() => setAttempt((v) => v + 1)}
          >
            Try again
          </button>
        </>
      )}

      <section className="panel admin-panel">
        <div className="panel-heading">
          <div>
            <p className="eyebrow">PLATFORM DIRECTORY</p>
            <h2>Registered Gyms.</h2>
          </div>
          <Building2 size={22} />
        </div>

        {loading ? (
          <Spinner label="Loading registered gyms…" />
        ) : error ? null : !gyms.length ? (
          <EmptyState title="No registered gyms found.">
            Registered gyms on your SaaS platform will appear here.
          </EmptyState>
        ) : (
          <>
            <div className="table-scroll">
              <table>
                <thead>
                  <tr>
                    <th>Club / Gym</th>
                    <th>Contact Info</th>
                    <th>Current Status</th>
                    <th>Change Status</th>
                  </tr>
                </thead>
                <tbody>
                  {gyms.map((gym) => (
                    <tr key={gym.id}>
                      <td>
                        <div className="table-club">
                          <span className="table-monogram">{gym.name.charAt(0)}</span>
                          <span>
                            <Link className="text-link" to={`/admin/gyms/${gym.id}`}><strong>{gym.name}</strong></Link>
                            <small>#{String(gym.id).padStart(4, '0')}</small>
                          </span>
                        </div>
                      </td>
                      <td>
                        <span>{gym.email || 'No email provided'}</span>
                        <small>{gym.phone || 'No phone provided'}</small>
                      </td>
                      <td>
                        <Status value={gym.status} />
                      </td>
                      <td>
                        <select
                          aria-label={`Change status for ${gym.name}`}
                          value={gym.status}
                          onChange={(e) => {
                            setDialogError('')
                            setPending({ gym, status: e.target.value as GymStatus })
                          }}
                        >
                          <option value="active">Active</option>
                          <option value="inactive">Inactive</option>
                          <option value="suspended">Suspended</option>
                        </select>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div className="table-footer">
              <span>
                Page {page + 1} · {gyms.length} gyms shown
              </span>
              <div>
                <button
                  className="icon-button"
                  aria-label="Previous page"
                  type="button"
                  disabled={page === 0}
                  onClick={() => setPage((p) => p - 1)}
                >
                  <ArrowLeft size={17} />
                </button>
                <button
                  className="icon-button"
                  aria-label="Next page"
                  type="button"
                  disabled={!hasNext}
                  onClick={() => setPage((p) => p + 1)}
                >
                  <ArrowRight size={17} />
                </button>
              </div>
            </div>
          </>
        )}
      </section>

      {pending && (
        <Dialog title="Confirm Status Change" onClose={() => !busy && setPending(null)}>
          <p className="muted">
            Are you sure you want to change the status of <strong>{pending.gym.name}</strong> to{' '}
            <strong style={{ textTransform: 'uppercase' }}>{pending.status}</strong>?
            {pending.status !== 'active'
              ? ' Gym members will be blocked from accessing this workspace until reactivated.'
              : ' Active members will regain full workspace access.'}
          </p>
          {dialogError && <Alert>{dialogError}</Alert>}
          <div className="dialog-actions">
            <button
              disabled={busy}
              className="button secondary"
              type="button"
              onClick={() => setPending(null)}
            >
              Cancel
            </button>
            <button
              disabled={busy}
              className="button primary"
              type="button"
              onClick={() => void updateStatus()}
            >
              {busy && <LoaderCircle className="spin" size={16} />}
              Confirm change
            </button>
          </div>
        </Dialog>
      )}
    </>
  )
}

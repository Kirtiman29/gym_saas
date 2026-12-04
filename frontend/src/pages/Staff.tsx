import {
  AlertCircle,
  Award,
  Check,
  CheckCircle2,
  ChevronDown,
  Clock,
  Dumbbell,
  HelpCircle,
  LoaderCircle,
  MoreVertical,
  Plus,
  RefreshCw,
  Search,
  Shield,
  ShieldCheck,
  Trash2,
  UserCheck,
  UserCog,
  UserMinus,
  UserPlus,
  Users,
  X,
} from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner } from '../components/ui'
import { useAuth } from '../context/AuthContext'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type {
  Member,
  MemberList,
  StaffCreate,
  StaffList,
  StaffMember,
  StaffSummary,
  TraineeItem,
  TrainerTraineesList,
} from '../lib/types'

export default function Staff() {
  const { user } = useAuth()
  const { selected } = useClubs()

  if (!selected) {
    return (
      <section className="panel">
        <EmptyState
          title="Select your gym first."
          action={
            <Link to="/clubs" className="button secondary">
              View my clubs
            </Link>
          }
        >
          Staff & trainer directories belong to a gym. No gym is currently selected for this account.
        </EmptyState>
      </section>
    )
  }

  return <StaffContent key={`${selected.gym.id}:${selected.role}`} membership={selected} />
}

function StaffContent({ membership }: { membership: import('../lib/types').Membership }) {
  const { user } = useAuth()
  const gym = membership.gym
  const canManage = membership.role === 'owner'
  const isStaffOrTrainer = membership.role === 'staff' || membership.role === 'trainer'

  const [staffList, setStaffList] = useState<StaffList | null>(null)
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [search, setSearch] = useState('')
  const [roleFilter, setRoleFilter] = useState<'all' | 'trainer' | 'staff' | 'owner'>('all')
  const [statusFilter, setStatusFilter] = useState<'all' | 'active' | 'inactive'>('all')

  const [addModal, setAddModal] = useState(false)
  const [manageTrainer, setManageTrainer] = useState<StaffMember | null>(null)
  const [deleteTarget, setDeleteTarget] = useState<StaffMember | null>(null)
  const [actionBusy, setActionBusy] = useState(false)
  const [notification, setNotification] = useState<{ text: string; success?: boolean } | null>(null)

  // Fetch staff list
  async function fetchStaff(silent = false) {
    if (!gym?.id) return
    if (!silent) setLoading(true)
    else setRefreshing(true)

    try {
      const data = await api.request<StaffList>(`/gyms/${gym.id}/staff`)
      setStaffList(data)
    } catch (err) {
      setNotification({ text: errorMessage(err) })
    } finally {
      setLoading(false)
      setRefreshing(false)
    }
  }

  useEffect(() => {
    fetchStaff()
  }, [gym?.id])

  // Filter staff list
  const filteredStaff = useMemo(() => {
    if (!staffList?.items) return []
    return staffList.items.filter((item) => {
      if (roleFilter !== 'all' && item.role !== roleFilter) return false
      if (statusFilter === 'active' && !item.is_active) return false
      if (statusFilter === 'inactive' && item.is_active) return false
      if (search.trim()) {
        const q = search.toLowerCase()
        const matchName = item.full_name.toLowerCase().includes(q)
        const matchEmail = item.email.toLowerCase().includes(q)
        const matchPhone = item.phone?.toLowerCase().includes(q)
        if (!matchName && !matchEmail && !matchPhone) return false
      }
      return true
    })
  }, [staffList?.items, roleFilter, statusFilter, search])

  // Toggle active status
  async function handleToggleStatus(staff: StaffMember) {
    if (!gym?.id || !canManage) return
    setActionBusy(true)
    setNotification(null)
    try {
      const updated = await api.request<StaffMember>(`/gyms/${gym.id}/staff/${staff.gym_user_id}`, {
        method: 'PATCH',
        body: JSON.stringify({ is_active: !staff.is_active }),
      })
      setStaffList((prev) => {
        if (!prev) return prev
        const items = prev.items.map((i) => (i.gym_user_id === staff.gym_user_id ? updated : i))
        const activeTrainers = items.filter((i) => i.role === 'trainer' && i.is_active).length
        const activeFrontDesk = items.filter((i) => i.role === 'staff' && i.is_active).length
        return {
          ...prev,
          summary: {
            ...prev.summary,
            active_trainers: activeTrainers,
            active_front_desk: activeFrontDesk,
          },
          items,
        }
      })
      setNotification({
        text: `${staff.full_name} is now ${updated.is_active ? 'active' : 'deactivated'}.`,
        success: true,
      })
    } catch (err) {
      setNotification({ text: errorMessage(err) })
    } finally {
      setActionBusy(false)
    }
  }

  // Remove staff
  async function handleRemoveStaff() {
    if (!gym?.id || !deleteTarget || !canManage) return
    setActionBusy(true)
    setNotification(null)
    try {
      await api.request<{ success: boolean }>(`/gyms/${gym.id}/staff/${deleteTarget.gym_user_id}`, {
        method: 'DELETE',
      })
      setNotification({
        text: `${deleteTarget.full_name} removed from club staff roster.`,
        success: true,
      })
      setDeleteTarget(null)
      await fetchStaff(true)
    } catch (err) {
      setNotification({ text: errorMessage(err) })
    } finally {
      setActionBusy(false)
    }
  }

  if (!membership || !gym) {
    return (
      <div className="page-shell">
        <EmptyState title="Select a club">
          Choose a club from the top-left dropdown to manage staff & trainers.
        </EmptyState>
      </div>
    )
  }

  return (
    <div className="page-shell staff-page">
      <style>{`
        .staff-page, .staff-page * {
          scrollbar-width: none !important;
          -ms-overflow-style: none !important;
        }
        .staff-page *::-webkit-scrollbar {
          display: none !important;
          width: 0 !important;
          height: 0 !important;
        }
        .staff-kpi-grid {
          display: grid;
          grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
          gap: 1rem;
          margin-bottom: 1.5rem;
        }
        .staff-kpi-card {
          background: var(--surface, #1e222a);
          border: 1px solid var(--border, rgba(255, 255, 255, 0.08));
          border-radius: 12px;
          padding: 1.15rem 1.25rem;
          display: flex;
          align-items: center;
          gap: 1rem;
          transition: transform 0.15s ease, border-color 0.15s ease;
        }
        .staff-kpi-card:hover {
          border-color: rgba(212, 175, 55, 0.35);
          transform: translateY(-2px);
        }
        .staff-kpi-icon {
          width: 44px;
          height: 44px;
          border-radius: 10px;
          display: flex;
          align-items: center;
          justify-content: center;
          background: rgba(255, 255, 255, 0.04);
          color: #d4af37;
          flex-shrink: 0;
        }
        .staff-kpi-icon.trainers {
          color: #818cf8;
          background: rgba(129, 140, 248, 0.12);
        }
        .staff-kpi-icon.frontdesk {
          color: #38bdf8;
          background: rgba(56, 189, 248, 0.12);
        }
        .staff-kpi-icon.trainees {
          color: #34d399;
          background: rgba(52, 211, 153, 0.12);
        }
        .staff-kpi-content h4 {
          margin: 0;
          font-size: 0.8rem;
          text-transform: uppercase;
          letter-spacing: 0.06em;
          color: var(--muted, #94a3b8);
          font-weight: 600;
        }
        .staff-kpi-val {
          font-size: 1.65rem;
          font-weight: 700;
          color: #f8fafc;
          line-height: 1.2;
          margin-top: 0.2rem;
        }
        .staff-controls-bar {
          display: flex;
          flex-wrap: wrap;
          align-items: center;
          justify-content: space-between;
          gap: 0.75rem;
          margin-bottom: 1.25rem;
          background: var(--surface, #1e222a);
          border: 1px solid var(--border, rgba(255, 255, 255, 0.08));
          padding: 0.75rem 1rem;
          border-radius: 10px;
        }
        .staff-search-box {
          position: relative;
          min-width: 260px;
          flex: 1;
        }
        .staff-search-box input {
          width: 100%;
          padding-left: 2.25rem;
          height: 38px;
          border-radius: 8px;
          background: rgba(0, 0, 0, 0.2);
          border: 1px solid var(--border, rgba(255, 255, 255, 0.1));
          color: #f8fafc;
          font-size: 0.9rem;
        }
        .staff-search-icon {
          position: absolute;
          left: 0.75rem;
          top: 50%;
          transform: translateY(-50%);
          color: var(--muted, #94a3b8);
          pointer-events: none;
        }
        .staff-filters {
          display: flex;
          align-items: center;
          gap: 0.5rem;
          flex-wrap: wrap;
        }
        .filter-pill {
          background: transparent;
          border: 1px solid var(--border, rgba(255, 255, 255, 0.12));
          color: var(--muted, #94a3b8);
          padding: 0.35rem 0.8rem;
          border-radius: 20px;
          font-size: 0.82rem;
          font-weight: 500;
          cursor: pointer;
          transition: all 0.15s ease;
        }
        .filter-pill.active {
          background: #d4af37;
          border-color: #d4af37;
          color: #0f172a;
          font-weight: 600;
        }
        .staff-table-wrap {
          background: var(--surface, #1e222a);
          border: 1px solid var(--border, rgba(255, 255, 255, 0.08));
          border-radius: 12px;
          overflow: hidden;
        }
        .staff-table {
          width: 100%;
          border-collapse: collapse;
          text-align: left;
        }
        .staff-table th {
          padding: 0.9rem 1.1rem;
          background: rgba(0, 0, 0, 0.18);
          font-size: 0.76rem;
          text-transform: uppercase;
          letter-spacing: 0.06em;
          color: var(--muted, #94a3b8);
          font-weight: 600;
          border-bottom: 1px solid var(--border, rgba(255, 255, 255, 0.08));
        }
        .staff-table td {
          padding: 0.9rem 1.1rem;
          font-size: 0.9rem;
          border-bottom: 1px solid var(--border, rgba(255, 255, 255, 0.05));
          vertical-align: middle;
        }
        .staff-table tr:hover td {
          background: rgba(255, 255, 255, 0.015);
        }
        .staff-avatar-cell {
          display: flex;
          align-items: center;
          gap: 0.85rem;
        }
        .staff-avatar-circle {
          width: 38px;
          height: 38px;
          border-radius: 50%;
          display: flex;
          align-items: center;
          justify-content: center;
          font-weight: 700;
          font-size: 0.9rem;
          background: linear-gradient(135deg, rgba(212, 175, 55, 0.2), rgba(212, 175, 55, 0.05));
          color: #d4af37;
          border: 1px solid rgba(212, 175, 55, 0.3);
          flex-shrink: 0;
        }
        .staff-avatar-circle.trainer {
          background: linear-gradient(135deg, rgba(129, 140, 248, 0.2), rgba(129, 140, 248, 0.05));
          color: #818cf8;
          border-color: rgba(129, 140, 248, 0.3);
        }
        .staff-avatar-circle.staff {
          background: linear-gradient(135deg, rgba(56, 189, 248, 0.2), rgba(56, 189, 248, 0.05));
          color: #38bdf8;
          border-color: rgba(56, 189, 248, 0.3);
        }
        .staff-name-title {
          font-weight: 600;
          color: #f8fafc;
          display: block;
        }
        .staff-name-sub {
          font-size: 0.78rem;
          color: var(--muted, #94a3b8);
          display: block;
        }
        .role-badge {
          display: inline-flex;
          align-items: center;
          gap: 0.35rem;
          padding: 0.25rem 0.65rem;
          border-radius: 6px;
          font-size: 0.78rem;
          font-weight: 600;
          text-transform: capitalize;
        }
        .role-badge.owner {
          background: rgba(212, 175, 55, 0.15);
          color: #d4af37;
          border: 1px solid rgba(212, 175, 55, 0.3);
        }
        .role-badge.trainer {
          background: rgba(129, 140, 248, 0.15);
          color: #a5b4fc;
          border: 1px solid rgba(129, 140, 248, 0.3);
        }
        .role-badge.staff {
          background: rgba(56, 189, 248, 0.15);
          color: #7dd3fc;
          border: 1px solid rgba(56, 189, 248, 0.3);
        }
        .status-pill {
          display: inline-flex;
          align-items: center;
          gap: 0.3rem;
          padding: 0.2rem 0.55rem;
          border-radius: 999px;
          font-size: 0.76rem;
          font-weight: 600;
        }
        .status-pill.active {
          background: rgba(16, 185, 129, 0.15);
          color: #34d399;
          border: 1px solid rgba(16, 185, 129, 0.3);
        }
        .status-pill.inactive {
          background: rgba(239, 68, 68, 0.12);
          color: #f87171;
          border: 1px solid rgba(239, 68, 68, 0.25);
        }
        .trainee-count-btn {
          display: inline-flex;
          align-items: center;
          gap: 0.4rem;
          padding: 0.25rem 0.65rem;
          border-radius: 6px;
          font-size: 0.8rem;
          font-weight: 600;
          background: rgba(255, 255, 255, 0.04);
          color: #f8fafc;
          border: 1px solid var(--border, rgba(255, 255, 255, 0.1));
          cursor: pointer;
          transition: all 0.15s ease;
        }
        .trainee-count-btn:hover {
          border-color: #818cf8;
          color: #818cf8;
          background: rgba(129, 140, 248, 0.08);
        }
        .staff-actions {
          display: flex;
          align-items: center;
          gap: 0.5rem;
        }
        .btn-action-icon {
          width: 32px;
          height: 32px;
          border-radius: 6px;
          display: inline-flex;
          align-items: center;
          justify-content: center;
          background: rgba(255, 255, 255, 0.04);
          border: 1px solid var(--border, rgba(255, 255, 255, 0.08));
          color: var(--muted, #94a3b8);
          cursor: pointer;
          transition: all 0.15s ease;
        }
        .btn-action-icon:hover {
          color: #f8fafc;
          border-color: rgba(255, 255, 255, 0.2);
        }
        .btn-action-icon.danger:hover {
          color: #ef4444;
          border-color: rgba(239, 68, 68, 0.35);
          background: rgba(239, 68, 68, 0.08);
        }
      `}</style>

      <PageTitle
        eyebrow="TEAM & PERMISSIONS"
        title="Staff & Trainers"
        description={`Manage coaching team, front desk personnel, permissions, and member assignments for ${gym.name}.`}
        action={
          <div style={{ display: 'flex', gap: '0.5rem' }}>
            <button
              className="button secondary icon"
              onClick={() => fetchStaff(true)}
              disabled={refreshing}
              title="Refresh staff roster"
              type="button"
            >
              <RefreshCw size={15} className={refreshing ? 'spin' : ''} />
            </button>
            {canManage && (
              <button
                className="button primary"
                onClick={() => setAddModal(true)}
                type="button"
              >
                <UserPlus size={16} />
                <span>Add Staff / Trainer</span>
              </button>
            )}
          </div>
        }
      />

      {notification && (
        <div style={{ marginBottom: '1.25rem' }}>
          <Alert success={notification.success}>{notification.text}</Alert>
        </div>
      )}

      {/* Top 4 KPI Cards */}
      <div className="staff-kpi-grid">
        <div className="staff-kpi-card">
          <div className="staff-kpi-icon">
            <Users size={22} />
          </div>
          <div className="staff-kpi-content">
            <h4>Total Staff Roster</h4>
            <div className="staff-kpi-val">{staffList?.summary?.total_staff ?? '—'}</div>
          </div>
        </div>

        <div className="staff-kpi-card">
          <div className="staff-kpi-icon trainers">
            <Dumbbell size={22} />
          </div>
          <div className="staff-kpi-content">
            <h4>Active Trainers</h4>
            <div className="staff-kpi-val">{staffList?.summary?.active_trainers ?? '—'}</div>
          </div>
        </div>

        <div className="staff-kpi-card">
          <div className="staff-kpi-icon frontdesk">
            <UserCheck size={22} />
          </div>
          <div className="staff-kpi-content">
            <h4>Front Desk Staff</h4>
            <div className="staff-kpi-val">{staffList?.summary?.active_front_desk ?? '—'}</div>
          </div>
        </div>

        <div className="staff-kpi-card">
          <div className="staff-kpi-icon trainees">
            <ShieldCheck size={22} />
          </div>
          <div className="staff-kpi-content">
            <h4>Assigned Trainees</h4>
            <div className="staff-kpi-val">{staffList?.summary?.total_assigned_trainees ?? '—'}</div>
          </div>
        </div>
      </div>

      {/* Controls Bar: Search & Role Filters */}
      <div className="staff-controls-bar">
        <div className="staff-search-box">
          <Search size={15} className="staff-search-icon" />
          <input
            type="search"
            placeholder="Search staff by name or email…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>

        <div className="staff-filters">
          <button
            type="button"
            className={`filter-pill ${roleFilter === 'all' ? 'active' : ''}`}
            onClick={() => setRoleFilter('all')}
          >
            All Roles
          </button>
          <button
            type="button"
            className={`filter-pill ${roleFilter === 'trainer' ? 'active' : ''}`}
            onClick={() => setRoleFilter('trainer')}
          >
            Trainers ({staffList?.items.filter((i) => i.role === 'trainer').length ?? 0})
          </button>
          <button
            type="button"
            className={`filter-pill ${roleFilter === 'staff' ? 'active' : ''}`}
            onClick={() => setRoleFilter('staff')}
          >
            Front Desk ({staffList?.items.filter((i) => i.role === 'staff').length ?? 0})
          </button>
          <button
            type="button"
            className={`filter-pill ${roleFilter === 'owner' ? 'active' : ''}`}
            onClick={() => setRoleFilter('owner')}
          >
            Owners
          </button>
        </div>

        <div className="staff-filters">
          <button
            type="button"
            className={`filter-pill ${statusFilter === 'all' ? 'active' : ''}`}
            onClick={() => setStatusFilter('all')}
          >
            All Status
          </button>
          <button
            type="button"
            className={`filter-pill ${statusFilter === 'active' ? 'active' : ''}`}
            onClick={() => setStatusFilter('active')}
          >
            Active
          </button>
          <button
            type="button"
            className={`filter-pill ${statusFilter === 'inactive' ? 'active' : ''}`}
            onClick={() => setStatusFilter('inactive')}
          >
            Inactive
          </button>
        </div>
      </div>

      {/* Staff Directory Table */}
      {loading ? (
        <div className="staff-table-wrap" style={{ padding: '3rem', textAlign: 'center' }}>
          <Spinner />
          <p className="muted" style={{ marginTop: '0.75rem' }}>Loading club staff directory…</p>
        </div>
      ) : filteredStaff.length === 0 ? (
        <EmptyState
          title="No staff members found"
          action={
            canManage ? (
              <button className="button primary" onClick={() => setAddModal(true)} type="button">
                <UserPlus size={16} /> Add Staff Member
              </button>
            ) : undefined
          }
        >
          {search
            ? 'No staff matched your search query. Try clearing your search.'
            : 'Add your first certified trainer or front desk staff member to get started.'}
        </EmptyState>
      ) : (
        <div className="staff-table-wrap">
          <table className="staff-table">
            <thead>
              <tr>
                <th>Staff Member</th>
                <th>Role</th>
                <th>Status</th>
                <th>Trainees</th>
                <th>Joined</th>
                <th style={{ textAlign: 'right' }}>Actions</th>
              </tr>
            </thead>
            <tbody>
              {filteredStaff.map((staff) => {
                const initials = staff.full_name
                  .split(' ')
                  .filter(Boolean)
                  .slice(0, 2)
                  .map((s) => s[0])
                  .join('')
                  .toUpperCase()
                const isOwner = staff.role === 'owner'

                return (
                  <tr key={staff.gym_user_id}>
                    <td>
                      <div className="staff-avatar-cell">
                        <div className={`staff-avatar-circle ${staff.role}`}>
                          {initials}
                        </div>
                        <div>
                          <span className="staff-name-title">{staff.full_name}</span>
                          <span className="staff-name-sub">
                            {staff.email} {staff.phone ? `· ${staff.phone}` : ''}
                          </span>
                        </div>
                      </div>
                    </td>

                    <td>
                      <span className={`role-badge ${staff.role}`}>
                        {staff.role === 'trainer' && <Dumbbell size={13} />}
                        {staff.role === 'staff' && <UserCheck size={13} />}
                        {staff.role === 'owner' && <Award size={13} />}
                        {staff.role === 'staff' ? 'Front Desk' : staff.role}
                      </span>
                    </td>

                    <td>
                      <span className={`status-pill ${staff.is_active ? 'active' : 'inactive'}`}>
                        {staff.is_active ? 'Active' : 'Inactive'}
                      </span>
                      {staff.is_email_verified === false && <small className="muted">Email setup pending</small>}
                    </td>

                    <td>
                      {staff.role === 'trainer' ? (
                        <button
                          type="button"
                          className="trainee-count-btn"
                          onClick={() => setManageTrainer(staff)}
                          title="View and assign members to this trainer"
                        >
                          <Users size={13} />
                          <span>{staff.assigned_trainees_count} Trainees</span>
                        </button>
                      ) : (
                        <span className="muted" style={{ fontSize: '0.82rem' }}>—</span>
                      )}
                    </td>

                    <td style={{ color: 'var(--muted, #94a3b8)', fontSize: '0.84rem' }}>
                      {new Date(staff.created_at).toLocaleDateString(undefined, {
                        year: 'numeric',
                        month: 'short',
                        day: 'numeric',
                      })}
                    </td>

                    <td style={{ textAlign: 'right' }}>
                      <div className="staff-actions" style={{ justifyContent: 'flex-end' }}>
                        {staff.role === 'trainer' && (
                          <button
                            type="button"
                            className="button secondary small"
                            onClick={() => setManageTrainer(staff)}
                            title="Manage assigned trainees"
                          >
                            <Users size={13} />
                            <span>Trainees</span>
                          </button>
                        )}

                        {canManage && !isOwner && (
                          <>
                            {staff.is_active && staff.is_email_verified === false && <button type="button" className="button secondary small" disabled={actionBusy} onClick={async () => {
                              setActionBusy(true)
                              try {
                                await api.request(`/gyms/${gym.id}/staff/${staff.gym_user_id}/resend-invitation`, {method: 'POST'})
                                setNotification({text: 'Invitation queued. Ask the staff member to open /accept-invitation.', success: true})
                              } catch (err) {setNotification({text: errorMessage(err)})}
                              finally {setActionBusy(false)}
                            }}>Resend invitation</button>}
                            <button
                              type="button"
                              className="btn-action-icon"
                              title={staff.is_active ? 'Deactivate staff account' : 'Reactivate staff account'}
                              disabled={actionBusy}
                              onClick={() => handleToggleStatus(staff)}
                            >
                              <UserCog size={15} />
                            </button>
                            <button
                              type="button"
                              className="btn-action-icon danger"
                              title="Remove staff member from club"
                              disabled={actionBusy}
                              onClick={() => setDeleteTarget(staff)}
                            >
                              <Trash2 size={15} />
                            </button>
                          </>
                        )}
                        {isOwner && (
                          <span className="muted" style={{ fontSize: '0.8rem', fontStyle: 'italic' }}>
                            Club Owner
                          </span>
                        )}
                      </div>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      )}

      {/* Add Staff / Trainer Modal */}
      {addModal && gym && (
        <AddStaffModal
          gymId={gym.id}
          onClose={() => setAddModal(false)}
          onSuccess={(newStaff) => {
            setAddModal(false)
            setNotification({
              text: `Added ${newStaff.full_name} (${newStaff.role}) to ${gym.name} successfully.`,
              success: true,
            })
            fetchStaff(true)
          }}
        />
      )}

      {/* Manage Trainer Trainees Modal */}
      {manageTrainer && gym && (
        <ManageTraineesModal
          gymId={gym.id}
          trainer={manageTrainer}
          canManage={canManage || isStaffOrTrainer}
          onClose={() => setManageTrainer(null)}
          onUpdated={() => {
            fetchStaff(true)
          }}
        />
      )}

      {/* Remove Staff Confirmation Dialog */}
      {deleteTarget && (
        <Dialog
          title={`Remove ${deleteTarget.full_name}?`}
          onClose={() => setDeleteTarget(null)}
        >
          <div style={{ padding: '0.5rem 0' }}>
            <p style={{ color: '#cbd5e1', marginBottom: '1rem', lineHeight: 1.5 }}>
              Are you sure you want to remove <strong>{deleteTarget.full_name}</strong> ({deleteTarget.role}) from this club?
            </p>
            {deleteTarget.role === 'trainer' && deleteTarget.assigned_trainees_count > 0 && (
              <Alert>
                This trainer currently has <strong>{deleteTarget.assigned_trainees_count} assigned members</strong>.
                Removing them will automatically unassign their trainees.
              </Alert>
            )}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '0.75rem', marginTop: '1.25rem' }}>
              <button
                type="button"
                className="button secondary"
                onClick={() => setDeleteTarget(null)}
                disabled={actionBusy}
              >
                Cancel
              </button>
              <button
                type="button"
                className="button danger"
                onClick={handleRemoveStaff}
                disabled={actionBusy}
              >
                {actionBusy ? <LoaderCircle size={14} className="spin" /> : <Trash2 size={14} />}
                <span>Remove Staff</span>
              </button>
            </div>
          </div>
        </Dialog>
      )}
    </div>
  )
}

function AddStaffModal({
  gymId,
  onClose,
  onSuccess,
}: {
  gymId: number
  onClose: () => void
  onSuccess: (staff: StaffMember) => void
}) {
  const [fullName, setFullName] = useState('')
  const [email, setEmail] = useState('')
  const [phone, setPhone] = useState('')
  const [role, setRole] = useState<'trainer' | 'staff'>('trainer')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!fullName.trim() || !email.trim()) return
    setBusy(true)
    setError('')

    const payload: StaffCreate = {
      full_name: fullName.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim() || null,
      role,
    }

    try {
      const created = await api.request<StaffMember>(`/gyms/${gymId}/staff`, {
        method: 'POST',
        body: JSON.stringify(payload),
      })
      onSuccess(created)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title="Add Staff or Trainer" onClose={onClose}>
      <form
        onSubmit={handleSubmit}
        style={{
          display: 'flex',
          flexDirection: 'column',
          flex: 1,
          minHeight: 0,
          overflow: 'hidden',
        }}
      >
        <p style={{ marginTop: '-4px', marginBottom: '14px', fontSize: '0.82rem', color: 'var(--muted, #94a3b8)' }}>
          Invite a certified coach or front desk operations team member to your club.
        </p>

        {error && <Alert>{error}</Alert>}

        {/* Scrollable form fields container */}
        <div
          className="dialog-scrollable"
          style={{
            flex: 1,
            minHeight: 0,
            overflowY: 'auto',
            paddingRight: '4px',
            display: 'flex',
            flexDirection: 'column',
            gap: '12px',
          }}
        >
          <Field
            label="Full Name"
            required
            maxLength={100}
            placeholder="e.g. Vikram Singhania"
            value={fullName}
            onChange={(e) => setFullName(e.target.value)}
          />

          <Field
            label="Email Address"
            type="email"
            required
            placeholder="e.g. vikram@aurumfitness.com"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />

          <Field
            label="Phone Number (Optional)"
            type="tel"
            placeholder="e.g. +91 98765 43210"
            value={phone}
            onChange={(e) => setPhone(e.target.value)}
          />

          {/* Team Role Selector - Clean luxury cards WITHOUT ugly radio circles */}
          <div className="field" style={{ marginBottom: 4 }}>
            <label style={{ display: 'block', marginBottom: '8px', fontSize: '11px', fontWeight: 600, color: '#dfded5' }}>
              Team Role
            </label>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
              <div
                role="button"
                tabIndex={0}
                onClick={() => setRole('trainer')}
                onKeyDown={(e) => { if (e.key === ' ' || e.key === 'Enter') setRole('trainer') }}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '10px',
                  padding: '12px 14px',
                  borderRadius: '10px',
                  border: role === 'trainer' ? '1.5px solid #818cf8' : '1px solid rgba(255, 255, 255, 0.1)',
                  background: role === 'trainer' ? 'rgba(129, 140, 248, 0.15)' : 'rgba(255, 255, 255, 0.03)',
                  boxShadow: role === 'trainer' ? '0 0 16px rgba(129, 140, 248, 0.2)' : 'none',
                  cursor: 'pointer',
                  transition: 'all 0.15s ease',
                }}
              >
                <div
                  style={{
                    width: 36,
                    height: 36,
                    borderRadius: '8px',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    background: role === 'trainer' ? 'rgba(129, 140, 248, 0.25)' : 'rgba(255, 255, 255, 0.05)',
                    color: role === 'trainer' ? '#818cf8' : '#94a3b8',
                    flexShrink: 0,
                  }}
                >
                  <Dumbbell size={18} />
                </div>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                    <strong style={{ color: role === 'trainer' ? '#f8fafc' : '#cbd5e1', fontSize: '0.9rem' }}>
                      Trainer
                    </strong>
                    {role === 'trainer' && (
                      <span style={{ color: '#818cf8', display: 'flex', alignItems: 'center' }}>
                        <Check size={16} />
                      </span>
                    )}
                  </div>
                  <span style={{ fontSize: '0.74rem', color: '#94a3b8', display: 'block', lineHeight: 1.3, marginTop: '2px' }}>
                    Coach & personal trainer
                  </span>
                </div>
              </div>

              <div
                role="button"
                tabIndex={0}
                onClick={() => setRole('staff')}
                onKeyDown={(e) => { if (e.key === ' ' || e.key === 'Enter') setRole('staff') }}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '10px',
                  padding: '12px 14px',
                  borderRadius: '10px',
                  border: role === 'staff' ? '1.5px solid #38bdf8' : '1px solid rgba(255, 255, 255, 0.1)',
                  background: role === 'staff' ? 'rgba(56, 189, 248, 0.15)' : 'rgba(255, 255, 255, 0.03)',
                  boxShadow: role === 'staff' ? '0 0 16px rgba(56, 189, 248, 0.2)' : 'none',
                  cursor: 'pointer',
                  transition: 'all 0.15s ease',
                }}
              >
                <div
                  style={{
                    width: 36,
                    height: 36,
                    borderRadius: '8px',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    background: role === 'staff' ? 'rgba(56, 189, 248, 0.25)' : 'rgba(255, 255, 255, 0.05)',
                    color: role === 'staff' ? '#38bdf8' : '#94a3b8',
                    flexShrink: 0,
                  }}
                >
                  <UserCheck size={18} />
                </div>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                    <strong style={{ color: role === 'staff' ? '#f8fafc' : '#cbd5e1', fontSize: '0.9rem' }}>
                      Front Desk
                    </strong>
                    {role === 'staff' && (
                      <span style={{ color: '#38bdf8', display: 'flex', alignItems: 'center' }}>
                        <Check size={16} />
                      </span>
                    )}
                  </div>
                  <span style={{ fontSize: '0.74rem', color: '#94a3b8', display: 'block', lineHeight: 1.3, marginTop: '2px' }}>
                    Check-in & reception ops
                  </span>
                </div>
              </div>
            </div>
          </div>

          <p className="muted">New accounts receive a single-use invitation email to verify their address and set their own password at /accept-invitation. Existing verified accounts keep their current password.</p>
        </div>

        {/* Pinned Action Buttons Footer: Always 100% visible & accessible */}
        <div
          className="dialog-actions"
          style={{
            display: 'flex',
            justifyContent: 'flex-end',
            alignItems: 'center',
            gap: '10px',
            marginTop: '16px',
            paddingTop: '16px',
            borderTop: '1px solid rgba(255, 255, 255, 0.08)',
            flexShrink: 0,
          }}
        >
          <button
            type="button"
            className="button secondary"
            onClick={onClose}
            disabled={busy}
          >
            Cancel
          </button>
          <button
            type="submit"
            className="button primary"
            disabled={busy}
            style={{ minWidth: 160 }}
          >
            {busy ? <LoaderCircle size={14} className="spin" /> : <UserPlus size={15} />}
            <span>Add Team Member</span>
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function ManageTraineesModal({
  gymId,
  trainer,
  canManage,
  onClose,
  onUpdated,
}: {
  gymId: number
  trainer: StaffMember
  canManage: boolean
  onClose: () => void
  onUpdated: () => void
}) {
  const [data, setData] = useState<TrainerTraineesList | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [successMsg, setSuccessMsg] = useState('')

  // Member search for assigning new trainee
  const [searchMember, setSearchMember] = useState('')
  const [allMembers, setAllMembers] = useState<Member[]>([])
  const [loadingMembers, setLoadingMembers] = useState(false)
  const [selectedMemberId, setSelectedMemberId] = useState<number | null>(null)
  const [assignBusy, setAssignBusy] = useState(false)

  // Fetch trainees
  async function fetchTrainees() {
    setLoading(true)
    setError('')
    try {
      const res = await api.request<TrainerTraineesList>(`/gyms/${gymId}/trainers/${trainer.user_id}/trainees`)
      setData(res)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  // Fetch all members for assignment dropdown
  async function fetchAssignableMembers() {
    setLoadingMembers(true)
    try {
      const res = await api.request<MemberList>(`/gyms/${gymId}/members?status=active&limit=100`)
      setAllMembers(res.items || [])
    } catch {
      // Ignore
    } finally {
      setLoadingMembers(false)
    }
  }

  useEffect(() => {
    fetchTrainees()
    if (canManage) {
      fetchAssignableMembers()
    }
  }, [gymId, trainer.user_id])

  // Assign trainee
  async function handleAssignTrainee() {
    if (!selectedMemberId) return
    setAssignBusy(true)
    setError('')
    setSuccessMsg('')
    try {
      await api.request(`/gyms/${gymId}/members/${selectedMemberId}/assign-trainer`, {
        method: 'POST',
        body: JSON.stringify({ trainer_user_id: trainer.user_id }),
      })
      setSuccessMsg('Member assigned to trainer successfully!')
      setSelectedMemberId(null)
      await fetchTrainees()
      onUpdated()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setAssignBusy(false)
    }
  }

  // Unassign trainee
  async function handleUnassign(memberId: number, memberName: string) {
    setAssignBusy(true)
    setError('')
    setSuccessMsg('')
    try {
      await api.request(`/gyms/${gymId}/members/${memberId}/assign-trainer`, {
        method: 'POST',
        body: JSON.stringify({ trainer_user_id: null }),
      })
      setSuccessMsg(`${memberName} unassigned from ${trainer.full_name}.`)
      await fetchTrainees()
      onUpdated()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setAssignBusy(false)
    }
  }

  // Filter members eligible to be assigned (active members not already assigned to this trainer)
  const eligibleMembers = useMemo(() => {
    const currentTraineeIds = new Set(data?.trainees.map((t) => t.member_id) || [])
    return allMembers.filter((m) => !currentTraineeIds.has(m.id))
  }, [allMembers, data?.trainees])

  return (
    <Dialog
      title={`${trainer.full_name}'s Trainees`}
      className="dialog-wide"
      onClose={onClose}
    >
      <div style={{ display: 'flex', flexDirection: 'column', flex: 1, minHeight: 0, overflow: 'hidden' }}>
        {error && <Alert>{error}</Alert>}
        {successMsg && <Alert success>{successMsg}</Alert>}

        <div className="dialog-scrollable" style={{ flex: 1, minHeight: 0, overflowY: 'auto', paddingRight: '4px', display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
          {/* Section 1: Assign a new trainee */}
          {canManage && (
            <div
              style={{
                background: 'linear-gradient(135deg, rgba(129, 140, 248, 0.08), rgba(0, 0, 0, 0.25))',
                border: '1px solid rgba(129, 140, 248, 0.25)',
                borderRadius: '12px',
                padding: '1.15rem',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '0.75rem' }}>
                <h4 style={{ margin: 0, fontSize: '0.88rem', color: '#f8fafc', display: 'flex', alignItems: 'center', gap: '0.5rem', fontWeight: 600 }}>
                  <UserPlus size={16} color="#818cf8" />
                  <span>Assign New Trainee to {trainer.full_name}</span>
                </h4>
                <span style={{ fontSize: '0.76rem', color: '#94a3b8' }}>
                  {eligibleMembers.length} active members available
                </span>
              </div>

              <div style={{ display: 'flex', gap: '0.75rem', alignItems: 'center' }}>
                <div style={{ position: 'relative', flex: 1 }}>
                  <select
                    style={{
                      width: '100%',
                      height: '42px',
                      borderRadius: '8px',
                      background: '#1c201c',
                      border: '1px solid #3c4239',
                      color: '#f0ede4',
                      padding: '0 2.25rem 0 0.85rem',
                      fontSize: '0.88rem',
                      colorScheme: 'dark',
                      cursor: 'pointer',
                      appearance: 'none',
                      WebkitAppearance: 'none',
                    }}
                    value={selectedMemberId ?? ''}
                    onChange={(e) => setSelectedMemberId(e.target.value ? Number(e.target.value) : null)}
                    disabled={loadingMembers || assignBusy}
                  >
                    <option key="opt-default" value="" style={{ background: '#1c201c', color: '#94a3b8' }}>
                      {loadingMembers ? 'Loading members…' : '— Select a member to assign —'}
                    </option>
                    {eligibleMembers.map((m, idx) => (
                      <option
                        key={`opt-member-${m.id ?? idx}`}
                        value={m.id}
                        style={{
                          background: '#1c201c',
                          color: '#f0ede4',
                          padding: '10px 14px',
                        }}
                      >
                        {m.full_name} ({m.member_code}) · {m.phone}
                      </option>
                    ))}
                  </select>
                  <div
                    style={{
                      position: 'absolute',
                      right: '12px',
                      top: '50%',
                      transform: 'translateY(-50%)',
                      pointerEvents: 'none',
                      color: 'var(--muted, #94a3b8)',
                      display: 'flex',
                      alignItems: 'center',
                    }}
                  >
                    <ChevronDown size={16} />
                  </div>
                </div>

                <button
                  type="button"
                  className="button primary"
                  style={{ minHeight: '42px', padding: '0 18px', whiteSpace: 'nowrap' }}
                  disabled={!selectedMemberId || assignBusy}
                  onClick={handleAssignTrainee}
                >
                  {assignBusy ? <LoaderCircle size={14} className="spin" /> : <UserPlus size={15} />}
                  <span>Assign Trainee</span>
                </button>
              </div>
            </div>
          )}

          {/* Section 2: Current Assigned Trainees List */}
          <div>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '0.75rem' }}>
              <span style={{ fontSize: '0.82rem', fontWeight: 600, textTransform: 'uppercase', color: '#94a3b8', letterSpacing: '0.06em', display: 'flex', alignItems: 'center', gap: '0.4rem' }}>
                <Users size={14} />
                <span>Assigned Members ({data?.trainees.length ?? 0})</span>
              </span>
            </div>

            {loading ? (
              <div style={{ textAlign: 'center', padding: '2.5rem' }}>
                <Spinner />
                <p className="muted" style={{ marginTop: '0.5rem', fontSize: '0.84rem' }}>Loading trainees…</p>
              </div>
            ) : !data?.trainees || data.trainees.length === 0 ? (
              <div
                style={{
                  textAlign: 'center',
                  padding: '2.5rem 1.5rem',
                  background: 'rgba(255, 255, 255, 0.02)',
                  borderRadius: '12px',
                  border: '1px solid rgba(255, 255, 255, 0.06)',
                  display: 'flex',
                  flexDirection: 'column',
                  alignItems: 'center',
                  gap: '0.75rem',
                }}
              >
                <div
                  style={{
                    width: '46px',
                    height: '46px',
                    borderRadius: '50%',
                    background: 'rgba(129, 140, 248, 0.12)',
                    color: '#818cf8',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Users size={22} />
                </div>
                <div>
                  <h5 style={{ margin: 0, fontSize: '0.92rem', color: '#f8fafc', fontWeight: 600 }}>
                    No Trainees Assigned Yet
                  </h5>
                  <p style={{ margin: '4px 0 0 0', fontSize: '0.82rem', color: '#94a3b8', maxWidth: '380px', lineHeight: 1.5 }}>
                    {trainer.full_name} has no members assigned currently. Select any active member from the selector above to assign them for personal coaching.
                  </p>
                </div>
              </div>
            ) : (
              <div
                style={{
                  border: '1px solid rgba(255, 255, 255, 0.08)',
                  borderRadius: '8px',
                  overflow: 'hidden',
                }}
              >
                <table style={{ width: '100%', borderCollapse: 'collapse', textAlign: 'left', fontSize: '0.86rem' }}>
                  <thead>
                    <tr style={{ background: 'rgba(0, 0, 0, 0.25)', borderBottom: '1px solid rgba(255, 255, 255, 0.08)' }}>
                      <th style={{ padding: '0.65rem 0.85rem', color: '#94a3b8', fontWeight: 600, fontSize: '0.74rem' }}>MEMBER</th>
                      <th style={{ padding: '0.65rem 0.85rem', color: '#94a3b8', fontWeight: 600, fontSize: '0.74rem' }}>MEMBERSHIP PLAN</th>
                      <th style={{ padding: '0.65rem 0.85rem', color: '#94a3b8', fontWeight: 600, fontSize: '0.74rem' }}>STATUS</th>
                      {canManage && <th style={{ padding: '0.65rem 0.85rem', textAlign: 'right', color: '#94a3b8', fontWeight: 600, fontSize: '0.74rem' }}>ACTION</th>}
                    </tr>
                  </thead>
                  <tbody>
                    {data.trainees.map((t) => (
                      <tr
                        key={t.member_id}
                        style={{ borderBottom: '1px solid rgba(255, 255, 255, 0.05)' }}
                      >
                        <td style={{ padding: '0.65rem 0.85rem' }}>
                          <strong style={{ color: '#f8fafc', display: 'block' }}>{t.member_name}</strong>
                          <span style={{ color: '#94a3b8', fontSize: '0.76rem' }}>
                            {t.member_code} · {t.phone}
                          </span>
                        </td>

                        <td style={{ padding: '0.65rem 0.85rem', color: '#cbd5e1' }}>
                          {t.plan_name ? (
                            <span style={{ color: '#d4af37', fontWeight: 500 }}>{t.plan_name}</span>
                          ) : (
                            <span style={{ color: '#64748b' }}>No active plan</span>
                          )}
                        </td>

                        <td style={{ padding: '0.65rem 0.85rem' }}>
                          <span
                            style={{
                              display: 'inline-block',
                              padding: '0.15rem 0.45rem',
                              borderRadius: '4px',
                              fontSize: '0.72rem',
                              fontWeight: 600,
                              textTransform: 'uppercase',
                              background: t.status === 'active' ? 'rgba(16, 185, 129, 0.15)' : 'rgba(239, 68, 68, 0.15)',
                              color: t.status === 'active' ? '#34d399' : '#f87171',
                            }}
                          >
                            {t.status}
                          </span>
                        </td>

                        {canManage && (
                          <td style={{ padding: '0.65rem 0.85rem', textAlign: 'right' }}>
                            <button
                              type="button"
                              className="button secondary small"
                              style={{ color: '#ef4444', borderColor: 'rgba(239, 68, 68, 0.3)' }}
                              onClick={() => handleUnassign(t.member_id, t.member_name)}
                              disabled={assignBusy}
                              title="Unassign this member"
                            >
                              <UserMinus size={13} />
                              <span>Unassign</span>
                            </button>
                          </td>
                        )}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>

        <div
          className="dialog-actions"
          style={{
            display: 'flex',
            justifyContent: 'flex-end',
            marginTop: '16px',
            paddingTop: '16px',
            borderTop: '1px solid rgba(255, 255, 255, 0.08)',
            flexShrink: 0,
          }}
        >
          <button type="button" className="button secondary" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </Dialog>
  )
}

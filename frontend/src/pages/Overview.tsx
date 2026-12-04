import {
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  ArrowUpRight,
  Building2,
  Calendar,
  CalendarCheck,
  Check,
  CheckCircle2,
  Clock,
  CreditCard,
  Flame,
  IndianRupee,
  LoaderCircle,
  LockKeyhole,
  LogOut,
  Mail,
  MapPin,
  MessageCircle,
  Phone,
  Plus,
  QrCode,
  Receipt,
  RotateCcw,
  Search,
  ShieldCheck,
  Timer,
  UserCheck,
  UserPlus,
  UserRound,
  Users,
  X,
  Zap,
} from 'lucide-react'
import { useCallback, useEffect, useRef, useState } from 'react'
import type { FormEvent } from 'react'
import { Link, Navigate } from 'react-router'
import { ActionLink, Alert, EmptyState, PageTitle, Spinner, Status } from '../components/ui'
import { useAuth } from '../context/AuthContext'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type {
  DashboardActivityItem,
  DashboardDueItem,
  DashboardExpiringItem,
  DashboardLiveFloorItem,
  DashboardOverview,
  Member,
  MemberMembership,
} from '../lib/types'
import { DigitalPassModal } from './Attendance'
import { RenewMembershipModal } from './Members'
import { RecordPaymentModal } from './Payments'

export default function Overview() {
  const {selected} = useClubs()
  if (selected && selected.role !== 'owner' && selected.role !== 'staff') return <Navigate to="/members" replace />
  return <OverviewContent key={`${selected?.gym.id}:${selected?.role}`} />
}

function OverviewContent() {
  const { user } = useAuth()
  const { clubs, selected, loading: clubsLoading, error: clubsError, reload } = useClubs()

  const [overview, setOverview] = useState<DashboardOverview | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [revision, setRevision] = useState(0)

  // Radar Action Tab (Expiring Soon, Pending Dues, Absentee Alert)
  const [radarTab, setRadarTab] = useState<'expiring' | 'dues' | 'absentees'>('expiring')

  // Kiosk Fast Punch Bar
  const [kioskInput, setKioskInput] = useState('')
  const [kioskBusy, setKioskBusy] = useState(false)
  const [kioskAlert, setKioskAlert] = useState<{
    success: boolean
    message: string
    record?: any
  } | null>(null)

  // 1-Click Punch Out loading ID
  const [punchOutBusyId, setPunchOutBusyId] = useState<number | null>(null)

  // Modals state
  const [renewItem, setRenewItem] = useState<DashboardExpiringItem | null>(null)
  const [renewMemberData, setRenewMemberData] = useState<{
    member: Member
    membership: MemberMembership
  } | null>(null)
  const [renewLoading, setRenewLoading] = useState(false)

  const [payModalData, setPayModalData] = useState<{
    memberId: number
    membershipId: number
  } | null>(null)
  const [viewPassMemberId, setViewPassMemberId] = useState<number | null>(null)

  const kioskInputRef = useRef<HTMLInputElement>(null)

  const date = new Intl.DateTimeFormat('en', {
    weekday: 'long',
    day: 'numeric',
    month: 'long',
    year: 'numeric',
  }).format(new Date())

  const selectedGymId = selected?.gym?.id
  const role = selected?.role
  const canManage = role === 'owner' || role === 'staff'

  useEffect(() => {
    let alive = true
    let inFlight = false
    async function fetchOverview(initial = false) {
      if (!selectedGymId || inFlight) return
      inFlight = true
      if (initial) setLoading(true)
      try {
        const data = await api.request<DashboardOverview>(`/gyms/${selectedGymId}/dashboard/overview`)
        if (alive) { setOverview(data); setError('') }
      } catch (err) {
        if (alive) setError(errorMessage(err))
      } finally {
        inFlight = false
        if (alive) setLoading(false)
      }
    }
    void fetchOverview(true)
    const interval = setInterval(() => void fetchOverview(), 15000)
    return () => { alive = false; clearInterval(interval) }
  }, [selectedGymId, revision])

  // Handle Quick Reception Punch In/Out
  async function handleKioskSubmit(e: FormEvent) {
    e.preventDefault()
    const val = kioskInput.trim()
    if (!val || !selectedGymId) return
    setKioskBusy(true)
    setKioskAlert(null)
    try {
      const isNum = /^\d+$/.test(val)
      const payload = val.startsWith('AURUM:') ? {qr_token: val, punch_source: 'staff_scan'} : isNum && val.length >= 7 ? { phone: val } : { member_code: val }
      const res = await api.request<any>(`/gyms/${selectedGymId}/attendance/quick-toggle`, {
        method: 'POST',
        body: JSON.stringify(payload),
      })
      const isInside = res.status === 'inside'
      setKioskAlert({
        success: true,
        message: isInside
          ? `Welcome, ${res.member_name}! Punched IN successfully.`
          : `Goodbye, ${res.member_name}! Punched OUT (Workout: ${res.duration_minutes || 0}m).`,
        record: res,
      })
      setKioskInput('')
      setRevision((v) => v + 1)
    } catch (err) {
      setKioskAlert({ success: false, message: errorMessage(err) })
    } finally {
      setKioskBusy(false)
      if (kioskInputRef.current) kioskInputRef.current.focus()
    }
  }

  // Handle 1-Click Punch Out from Live Floor widget
  async function handlePunchOut(item: DashboardLiveFloorItem) {
    if (!selectedGymId) return
    setPunchOutBusyId(item.attendance_id)
    try {
      await api.request(
        `/gyms/${selectedGymId}/attendance/${item.attendance_id}/punch-out`,
        {
          method: 'POST',
          body: JSON.stringify({}),
        }
      )
      setRevision((v) => v + 1)
    } catch (err) {
      alert(errorMessage(err))
    } finally {
      setPunchOutBusyId(null)
    }
  }

  // Open 1-Click Renew Modal for expiring member
  async function openRenewModal(expiring: DashboardExpiringItem) {
    if (!selectedGymId) return
    setRenewLoading(true)
    try {
      const [member, membership] = await Promise.all([
        api.request<Member>(`/gyms/${selectedGymId}/members/${expiring.member_id}`),
        api.request<MemberMembership>(
          `/gyms/${selectedGymId}/memberships/${expiring.membership_id}`
        ),
      ])
      setRenewMemberData({ member, membership })
      setRenewItem(expiring)
    } catch (err) {
      alert(errorMessage(err))
    } finally {
      setRenewLoading(false)
    }
  }

  if (clubsLoading) return <Spinner label="Loading workspace overview…" />
  if (clubsError) {
    return (
      <>
        <Alert>{clubsError}</Alert>
        <button className="button secondary" onClick={() => void reload()} type="button">
          Try again
        </button>
      </>
    )
  }

  if (!selected || !selected.gym) {
    return (
      <div className="empty-state">
        <h2>No club selected</h2>
        <p>Please select a club from the switcher or create a new gym workspace.</p>
        <Link to="/clubs" className="button primary">
          Go to My Clubs
        </Link>
      </div>
    )
  }

  const gym = selected.gym

  const kpis = overview?.kpis

  return (
    <>
      <PageTitle
        eyebrow="EXECUTIVE COMMAND CENTER"
        title={`Welcome back, ${user?.full_name.split(' ')[0] || 'there'}.`}
        description={`${gym?.name || 'Club'} · Real-time operational pulse, floor headcount, collections, and retention radar.`}
        action={
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <span className="date-label">{date}</span>
            <button
              type="button"
              className="button secondary small"
              title="Refresh Dashboard"
              onClick={() => setRevision((v) => v + 1)}
            >
              <RotateCcw size={13} />
            </button>
          </div>
        }
      />

      {error && <Alert>{error}</Alert>}

      {/* Top 4 Executive Live KPI Pulse Bar */}
      <section className="stat-grid member-stat-grid" aria-label="Executive KPIs">
        {/* KPI 1: Live Athletes On Floor */}
        <Link
          to="/attendance"
          className="stat-card"
          style={{ textDecoration: 'none', cursor: 'pointer', borderColor: 'rgba(194,165,104,0.35)' }}
          title="Click to view Attendance & Live Floor"
        >
          <div className="stat-top">
            <span style={{ display: 'flex', alignItems: 'center', gap: 6, color: 'var(--cream)' }}>
              <span className="live-pulse-dot" /> LIVE ON FLOOR
            </span>
            <Users size={18} style={{ color: 'var(--gold-light)' }} />
          </div>
          <strong style={{ color: 'var(--gold-light)' }}>
            {kpis ? kpis.currently_on_floor : 0}
            <small
              style={{
                fontSize: 12,
                marginLeft: 8,
                textTransform: 'uppercase',
                letterSpacing: 1,
                color: 'var(--muted)',
                fontWeight: 600,
              }}
            >
              ({kpis?.crowd_level || 'low'} crowd)
            </small>
          </strong>
          <span className="stat-caption">Active athletes currently working out</span>
        </Link>

        {/* KPI 2: Today's Fee Collection */}
        <Link
          to="/payments"
          className="stat-card"
          style={{ textDecoration: 'none', cursor: 'pointer' }}
          title="Click to view Payments & Fee Receipts"
        >
          <div className="stat-top">
            <span>TODAY'S COLLECTION</span>
            <IndianRupee size={18} style={{ color: '#86efac' }} />
          </div>
          <strong className="stat-active-num">
            ₹{kpis ? Number(kpis.today_collection).toLocaleString('en-IN') : '0'}
          </strong>
          <span className="stat-caption">
            Month: ₹{kpis ? Number(kpis.this_month_collection).toLocaleString('en-IN') : '0'}
          </span>
        </Link>

        {/* KPI 3: Active Members Ratio */}
        <Link
          to="/members"
          className="stat-card"
          style={{ textDecoration: 'none', cursor: 'pointer' }}
          title="Click to view Member Directory"
        >
          <div className="stat-top">
            <span>ACTIVE ATHLETES</span>
            <UserCheck size={18} style={{ color: '#7dd3fc' }} />
          </div>
          <strong style={{ color: '#7dd3fc' }}>
            {kpis ? kpis.total_active_members : 0}
            <small style={{ fontSize: 13, marginLeft: 6, color: 'var(--muted)', fontWeight: 400 }}>
              / {kpis ? kpis.total_members : 0} total
            </small>
          </strong>
          <span className="stat-caption">Enrolled active club members</span>
        </Link>

        {/* KPI 4: Today's Check-ins Footfall */}
        <Link
          to="/attendance"
          className="stat-card"
          style={{ textDecoration: 'none', cursor: 'pointer' }}
          title="Click to view Attendance Logs"
        >
          <div className="stat-top">
            <span>TODAY'S CHECK-INS</span>
            <Clock size={18} />
          </div>
          <strong>{kpis ? kpis.today_checkins : 0}</strong>
          <span className="stat-caption">Total gym entries recorded today</span>
        </Link>
      </section>

      {/* Kiosk Fast Punch Bar (Reception Mode on Home) */}
      {canManage && (
        <section className="kiosk-punch-bar">
          <div className="kiosk-bar-left">
            <div className="kiosk-icon-box">
              <Zap size={22} />
            </div>
            <div>
              <strong>Quick Reception Desk Kiosk</strong>
              <p className="subtle">Scan barcode / QR or type Member Code (MEM-0001) or Phone to toggle punch.</p>
            </div>
          </div>

          <form onSubmit={handleKioskSubmit} className="kiosk-form">
            <div className="kiosk-input-wrap">
              <Search size={18} className="kiosk-search-icon" />
              <input
                ref={kioskInputRef}
                value={kioskInput}
                onChange={(e) => setKioskInput(e.target.value)}
                placeholder="Type MEM-0001 or phone number…"
                disabled={kioskBusy}
                autoComplete="off"
              />
            </div>
            <button className="button primary" disabled={kioskBusy || !kioskInput.trim()}>
              {kioskBusy ? <LoaderCircle size={15} className="spin" /> : <RotateCcw size={15} />}
              <span>{kioskBusy ? 'Verifying…' : 'Quick Punch'}</span>
            </button>
          </form>
        </section>
      )}

      {/* Live Punch Flash Alert Banner */}
      {kioskAlert && (
        <div className={`punch-flash-banner ${kioskAlert.success ? 'flash-success' : 'flash-error'}`}>
          <div className="flash-icon-box">
            {kioskAlert.success ? <CheckCircle2 size={24} /> : <AlertCircle size={24} />}
          </div>
          <div className="flash-content">
            <strong>{kioskAlert.message}</strong>
            {kioskAlert.record && (
              <div className="flash-badges">
                <span>Code: <strong>{kioskAlert.record.member_code}</strong></span>
                {kioskAlert.record.plan_name && <span>Plan: <strong>{kioskAlert.record.plan_name}</strong></span>}
                {kioskAlert.record.membership_is_expiring_soon && (
                  <span className="days-counter-pill days-warn" style={{ fontSize: 9 }}>
                    ⚠️ Expiring in {kioskAlert.record.membership_days_remaining}d!
                  </span>
                )}
                {Number(kioskAlert.record.balance_due) > 0 && (
                  <span className="days-counter-pill days-warn" style={{ fontSize: 9 }}>
                    ⚠️ Balance Due: ₹{kioskAlert.record.balance_due}
                  </span>
                )}
              </div>
            )}
          </div>
          <button
            type="button"
            className="icon-button"
            onClick={() => setKioskAlert(null)}
            aria-label="Dismiss alert"
          >
            <X size={16} />
          </button>
        </div>
      )}

      {/* Main Two-Column Executive Grid */}
      <div className="overview-executive-grid">
        {/* Left Column: Urgent Action Radar (3 Tabs) */}
        <section className="executive-section-card">
          <div className="executive-card-header">
            <div className="executive-card-title-group">
              <ShieldCheck size={18} style={{ color: 'var(--gold-light)' }} />
              <div>
                <strong>Urgent Action Radar</strong>
                <span className="subtle">Renewals, fee dues, and retention alerts needing owner attention.</span>
              </div>
            </div>
            <span className="subtle" style={{ fontSize: 9 }}>
              Auto-syncs every 15s
            </span>
          </div>

          {/* Radar Navigation Tabs */}
          <div className="radar-tab-nav">
            <button
              type="button"
              className={`radar-tab-btn ${radarTab === 'expiring' ? 'active' : ''}`}
              onClick={() => setRadarTab('expiring')}
            >
              <AlertTriangle size={14} style={{ color: '#fbbf24' }} />
              <span>Expiring Soon (&lt; 7d)</span>
              {overview && overview.expiring_soon.length > 0 && (
                <span className="radar-tab-badge badge-alert">{overview.expiring_soon.length}</span>
              )}
            </button>

            <button
              type="button"
              className={`radar-tab-btn ${radarTab === 'dues' ? 'active' : ''}`}
              onClick={() => setRadarTab('dues')}
            >
              <CreditCard size={14} style={{ color: '#f87171' }} />
              <span>Pending Fee Dues</span>
              {overview && overview.pending_dues.length > 0 && (
                <span className="radar-tab-badge badge-alert">
                  ₹{Number(overview.kpis.total_dues_amount).toLocaleString('en-IN')}
                </span>
              )}
            </button>

            <button
              type="button"
              className={`radar-tab-btn ${radarTab === 'absentees' ? 'active' : ''}`}
              onClick={() => setRadarTab('absentees')}
            >
              <Flame size={14} style={{ color: '#f59e0b' }} />
              <span>Absentee Alert (7+d)</span>
              {overview && overview.absentees.length > 0 && (
                <span className="radar-tab-badge badge-alert">{overview.absentees.length}</span>
              )}
            </button>
          </div>

          {/* Tab 1 Content: Expiring Soon */}
          {radarTab === 'expiring' && (
            <div style={{ padding: '4px 0' }}>
              {!overview?.expiring_soon.length ? (
                <div style={{ padding: '30px 20px', textAlign: 'center' }}>
                  <CheckCircle2 size={28} style={{ color: '#86efac', margin: '0 auto 8px' }} />
                  <strong style={{ display: 'block', fontSize: 13, color: 'var(--cream)' }}>
                    No Memberships Expiring This Week!
                  </strong>
                  <p className="subtle" style={{ marginTop: 4 }}>
                    All active athlete plans have valid runway beyond 7 days.
                  </p>
                </div>
              ) : (
                <table className="data-table">
                  <thead>
                    <tr>
                      <th>Athlete</th>
                      <th>Plan</th>
                      <th>Expires In</th>
                      <th className="table-actions-col">Action</th>
                    </tr>
                  </thead>
                  <tbody>
                    {overview.expiring_soon.map((em) => (
                      <tr key={em.membership_id}>
                        <td>
                          <strong>{em.member_name}</strong>
                          <small style={{ display: 'block', color: 'var(--muted)' }}>
                            {em.member_code} · {em.phone}
                          </small>
                        </td>
                        <td>{em.plan_name}</td>
                        <td>
                          <span className="days-counter-pill days-warn" style={{ fontSize: 10 }}>
                            <Clock size={11} /> {em.days_remaining}d left ({em.end_date})
                          </span>
                        </td>
                        <td className="table-actions-col">
                          <div style={{ display: 'flex', gap: 6, justifyContent: 'flex-end' }}>
                            <a
                              href={`https://wa.me/${em.phone.replace(/[^0-9]/g, '')}?text=Hi%20${encodeURIComponent(em.member_name)},%20your%20${encodeURIComponent(em.plan_name)}%20plan%20at%20${encodeURIComponent(gym?.name || 'our gym')}%20is%20expiring%20in%20${em.days_remaining}%20days.%20Click%20here%20to%20renew!`}
                              target="_blank"
                              rel="noreferrer"
                              className="button secondary small"
                              title="Send WhatsApp renewal reminder"
                              style={{ padding: '5px 8px', fontSize: 10 }}
                            >
                              <MessageCircle size={12} /> WhatsApp
                            </a>
                            {canManage && (
                              <button
                                type="button"
                                className="button primary small"
                                style={{ padding: '5px 9px', fontSize: 10 }}
                                disabled={renewLoading}
                                onClick={() => openRenewModal(em)}
                              >
                                <RotateCcw size={12} /> Renew
                              </button>
                            )}
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          )}

          {/* Tab 2 Content: Pending Fee Dues */}
          {radarTab === 'dues' && (
            <div style={{ padding: '4px 0' }}>
              {!overview?.pending_dues.length ? (
                <div style={{ padding: '30px 20px', textAlign: 'center' }}>
                  <CheckCircle2 size={28} style={{ color: '#86efac', margin: '0 auto 8px' }} />
                  <strong style={{ display: 'block', fontSize: 13, color: 'var(--cream)' }}>
                    Zero Outstanding Fee Dues!
                  </strong>
                  <p className="subtle" style={{ marginTop: 4 }}>
                    100% of agreed membership fees are collected in full.
                  </p>
                </div>
              ) : (
                <table className="data-table">
                  <thead>
                    <tr>
                      <th>Athlete</th>
                      <th>Plan Fee</th>
                      <th>Paid (₹)</th>
                      <th>Due (₹)</th>
                      <th className="table-actions-col">Action</th>
                    </tr>
                  </thead>
                  <tbody>
                    {overview.pending_dues.map((d) => (
                      <tr key={d.membership_id}>
                        <td>
                          <strong>{d.member_name}</strong>
                          <small style={{ display: 'block', color: 'var(--muted)' }}>
                            {d.member_code} · {d.phone}
                          </small>
                        </td>
                        <td>
                          <span>₹{Number(d.agreed_price).toLocaleString('en-IN')}</span>
                          <small style={{ display: 'block', color: 'var(--muted)' }}>{d.plan_name}</small>
                        </td>
                        <td style={{ color: '#86efac', fontWeight: 600 }}>
                          ₹{Number(d.total_paid).toLocaleString('en-IN')}
                        </td>
                        <td>
                          <span className="days-counter-pill days-warn" style={{ fontSize: 10 }}>
                            ₹{Number(d.balance_due).toLocaleString('en-IN')} Due
                          </span>
                        </td>
                        <td className="table-actions-col">
                          {canManage && (
                            <button
                              type="button"
                              className="button primary small"
                              style={{ padding: '5px 9px', fontSize: 10 }}
                              onClick={() =>
                                setPayModalData({
                                  memberId: d.member_id,
                                  membershipId: d.membership_id,
                                })
                              }
                            >
                              <CreditCard size={12} /> Collect
                            </button>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          )}

          {/* Tab 3 Content: Absentee Retention Alert */}
          {radarTab === 'absentees' && (
            <div style={{ padding: '4px 0' }}>
              {!overview?.absentees.length ? (
                <div style={{ padding: '30px 20px', textAlign: 'center' }}>
                  <Flame size={28} style={{ color: 'var(--gold-light)', margin: '0 auto 8px' }} />
                  <strong style={{ display: 'block', fontSize: 13, color: 'var(--cream)' }}>
                    High Member Consistency!
                  </strong>
                  <p className="subtle" style={{ marginTop: 4 }}>
                    All active club members have logged workout visits within the last 7 days!
                  </p>
                </div>
              ) : (
                <table className="data-table">
                  <thead>
                    <tr>
                      <th>Athlete</th>
                      <th>Contact</th>
                      <th>Inactive For</th>
                      <th className="table-actions-col">Re-Engage</th>
                    </tr>
                  </thead>
                  <tbody>
                    {overview.absentees.map((a) => (
                      <tr key={a.member_id}>
                        <td>
                          <strong>{a.member_name}</strong>
                          <small style={{ display: 'block', color: 'var(--muted)' }}>{a.member_code}</small>
                        </td>
                        <td>{a.phone}</td>
                        <td>
                          <span className="days-counter-pill days-warn" style={{ fontSize: 10 }}>
                            <Flame size={11} /> {a.days_since_last_visit ? `${a.days_since_last_visit} days absent` : 'New member'}
                          </span>
                        </td>
                        <td className="table-actions-col">
                          <div style={{ display: 'flex', gap: 6, justifyContent: 'flex-end' }}>
                            <a
                              href={`https://wa.me/${a.phone.replace(/[^0-9]/g, '')}?text=Hi%20${encodeURIComponent(a.member_name)},%20we%20missed%20you%20at%20${encodeURIComponent(gym?.name || 'our gym')}!%20Let's%20crush%20your%20workout%20goal%20this%20week!`}
                              target="_blank"
                              rel="noreferrer"
                              className="button primary small"
                              style={{ padding: '5px 8px', fontSize: 10, background: '#16a34a', borderColor: '#16a34a', color: '#fff' }}
                            >
                              <MessageCircle size={12} /> WhatsApp
                            </a>
                            <a
                              href={`tel:${a.phone}`}
                              className="button secondary small"
                              style={{ padding: '5px 8px', fontSize: 10 }}
                            >
                              <Phone size={12} /> Call
                            </a>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          )}
        </section>

        {/* Right Column: Live Floor Preview & Recent Stream */}
        <div style={{ display: 'flex', flexDirection: 'column', gap: 22 }}>
          {/* Widget 1: Currently on Floor (Live Mini-Roster) */}
          <section className="executive-section-card">
            <div className="executive-card-header">
              <div className="executive-card-title-group">
                <span className="live-pulse-dot" />
                <div>
                  <strong>Live Floor Roster</strong>
                  <span className="subtle">Athletes currently inside the workout area.</span>
                </div>
              </div>
              <Link to="/attendance" className="text-link" style={{ fontSize: 10 }}>
                View full roster →
              </Link>
            </div>

            {!overview?.live_floor.length ? (
              <div style={{ padding: '24px 20px', textAlign: 'center' }}>
                <Users size={24} style={{ color: 'var(--muted)', margin: '0 auto 6px' }} />
                <p className="subtle">Gym floor is clear right now. Punch in arriving members above!</p>
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column' }}>
                {overview.live_floor.map((item) => (
                  <div
                    key={item.attendance_id}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                      padding: '12px 18px',
                      borderBottom: '1px solid rgba(255,255,255,0.04)',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                      <div
                        className="member-avatar-fallback"
                        style={{ width: 30, height: 30, fontSize: 10 }}
                      >
                        {item.member_name.slice(0, 2).toUpperCase()}
                      </div>
                      <div>
                        <strong style={{ fontSize: 12, color: 'var(--cream)', display: 'block' }}>
                          {item.member_name}
                        </strong>
                        <span className="subtle" style={{ fontSize: 10 }}>
                          {item.member_code} · {item.plan_name || 'General Access'}
                        </span>
                      </div>
                    </div>

                    <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                      <span className="days-counter-pill days-good" style={{ fontSize: 10 }}>
                        <Timer size={11} /> {item.minutes_inside}m
                      </span>
                      {canManage && (
                        <button
                          type="button"
                          className="button secondary small"
                          title="Punch out from floor"
                          style={{ padding: '4px 8px', fontSize: 10 }}
                          disabled={punchOutBusyId === item.attendance_id}
                          onClick={() => handlePunchOut(item)}
                        >
                          {punchOutBusyId === item.attendance_id ? (
                            <LoaderCircle size={11} className="spin" />
                          ) : (
                            <LogOut size={11} />
                          )}
                          Out
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </section>

          {/* Widget 2: Recent Live Activity Feed */}
          <section className="executive-section-card">
            <div className="executive-card-header">
              <div className="executive-card-title-group">
                <Receipt size={17} style={{ color: 'var(--gold-light)' }} />
                <div>
                  <strong>Live Activity Stream</strong>
                  <span className="subtle">Latest payments, entries, and registrations.</span>
                </div>
              </div>
            </div>

            {!overview?.recent_activity.length ? (
              <div style={{ padding: '24px 20px', textAlign: 'center' }}>
                <Clock size={24} style={{ color: 'var(--muted)', margin: '0 auto 6px' }} />
                <p className="subtle">No recent activities logged yet.</p>
              </div>
            ) : (
              <div className="activity-stream-list">
                {overview.recent_activity.map((act) => {
                  const isPayment = act.activity_type === 'payment'
                  const isCheckin = act.activity_type === 'check_in'
                  const isCheckout = act.activity_type === 'check_out'
                  const isMember = act.activity_type === 'member_joined'

                  const timeStr = new Date(act.timestamp).toLocaleTimeString([], {
                    hour: '2-digit',
                    minute: '2-digit',
                  })

                  return (
                    <div key={act.id} className="activity-stream-item">
                      <div
                        className={`act-icon-box ${
                          isPayment
                            ? 'act-payment'
                            : isCheckin
                            ? 'act-checkin'
                            : isCheckout
                            ? 'act-checkout'
                            : 'act-member'
                        }`}
                      >
                        {isPayment && <IndianRupee size={16} />}
                        {isCheckin && <Clock size={16} />}
                        {isCheckout && <LogOut size={16} />}
                        {isMember && <UserPlus size={16} />}
                      </div>

                      <div className="act-content">
                        <div className="act-top-row">
                          <strong>{act.title}</strong>
                          <span className="act-time">{timeStr}</span>
                        </div>
                        <p className="act-desc">{act.description}</p>
                      </div>
                    </div>
                  )
                })}
              </div>
            )}
          </section>
        </div>
      </div>

      {/* Modals from Dashboard Actions */}
      {renewItem && renewMemberData && (
        <RenewMembershipModal
          gymId={gym.id}
          member={renewMemberData.member}
          previousMembership={renewMemberData.membership}
          onClose={() => {
            setRenewItem(null)
            setRenewMemberData(null)
          }}
          onSuccess={() => {
            setRenewItem(null)
            setRenewMemberData(null)
            setRevision((v) => v + 1)
          }}
        />
      )}

      {payModalData && (
        <RecordPaymentModal
          gymId={gym.id}
          prefilledMemberId={payModalData.memberId}
          prefilledMembershipId={payModalData.membershipId}
          onClose={() => setPayModalData(null)}
          onSuccess={() => {
            setPayModalData(null)
            setRevision((v) => v + 1)
          }}
        />
      )}

      {viewPassMemberId && (
        <DigitalPassModal
          gymId={gym.id}
          memberId={viewPassMemberId}
          onClose={() => setViewPassMemberId(null)}
        />
      )}
    </>
  )
}

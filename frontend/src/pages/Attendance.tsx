import PrivateImage from '../components/PrivateImage'
import { businessDate } from '../lib/time'
import {
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  Calendar,
  Check,
  CheckCircle2,
  Clock,
  ExternalLink,
  Flame,
  LoaderCircle,
  LockKeyhole,
  LogOut,
  MessageCircle,
  Phone,
  Plus,
  QrCode,
  RotateCcw,
  Search,
  ShieldCheck,
  Sparkles,
  Timer,
  UserCheck,
  Users,
  X,
  Zap,
} from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner, Status } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type {
  AbsenteeMemberItem,
  AttendanceAnalyticsSummary,
  AttendanceList,
  AttendanceRecord,
  LiveFloorRosterItem,
  LiveFloorSummary,
  Member,
  MemberDigitalPass,
  MemberList,
  Membership,
  PunchSource,
} from '../lib/types'

const PAGE_SIZE = 15

export function DigitalPassModal({
  gymId,
  memberId,
  onClose,
}: {
  gymId: number
  memberId: number
  onClose: () => void
}) {
  const [pass, setPass] = useState<MemberDigitalPass | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    setLoading(true)
    api
      .request<MemberDigitalPass>(`/gyms/${gymId}/attendance/members/${memberId}/digital-pass`)
      .then((data) => {
        if (alive) setPass(data)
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
  }, [gymId, memberId])

  function handlePrint() {
    window.print()
  }

  return (
    <Dialog title="Digital Gym ID Pass" className="dialog-wide digital-pass-dialog" onClose={onClose}>
      <div className="dialog-scrollable">
        {loading ? (
          <div className="loading-state" style={{ minHeight: 250 }}>
            <LoaderCircle size={20} className="spin" /> Generating digital pass…
          </div>
        ) : error ? (
          <Alert>{error}</Alert>
        ) : pass ? (
          <div className="pass-card-container" id="printable-digital-pass">
            <div className="pass-card">
              {/* Card Header */}
              <div className="pass-header">
                <div className="pass-club-identity">
                  <div className="pass-monogram">A</div>
                  <div>
                    <span className="pass-club-name">{pass.gym_name}</span>
                    <span className="pass-sub-label">OFFICIAL MEMBER ACCESS PASS</span>
                  </div>
                </div>
                <span className="pass-chip">AURUM PASS</span>
              </div>

              {/* Card Body */}
              <div className="pass-body">
                <div className="pass-avatar-box">
                  {pass.photo_url ? (
                    <PrivateImage src={pass.photo_url} alt={pass.full_name} className="pass-avatar-img" />
                  ) : (
                    <div className="pass-avatar-fallback">
                      {pass.full_name.slice(0, 2).toUpperCase()}
                    </div>
                  )}
                  <span className="pass-code-pill">{pass.member_code}</span>
                </div>

                <div className="pass-info-meta">
                  <h3 className="pass-member-name">{pass.full_name}</h3>
                  <div className="pass-meta-row">
                    <span className="pass-meta-label">MEMBERSHIP PLAN</span>
                    <strong className="pass-meta-val">{pass.plan_name || 'General Access'}</strong>
                  </div>
                  <div className="pass-meta-row">
                    <span className="pass-meta-label">VALIDITY</span>
                    <strong className="pass-meta-val">
                      {pass.valid_until ? `Valid till ${pass.valid_until}` : 'Lifetime Access'}
                    </strong>
                  </div>
                  <div className="pass-meta-row">
                    <span className="pass-meta-label">STATUS</span>
                    <span
                      className={`status ${
                        pass.membership_status === 'active' ? 'status-active' : 'status-inactive'
                      }`}
                      style={{ fontSize: 9, padding: '2px 8px' }}
                    >
                      <span />
                      {pass.membership_status}
                    </span>
                  </div>
                </div>
              </div>

              {/* QR Code Graphic Frame */}
              <div className="pass-qr-section">
                <div className="pass-qr-frame">
                  <img src={pass.qr_image} width={220} height={220} alt="Member attendance QR pass" />
                  <span className="pass-qr-caption">SCAN AT GYM ENTRANCE</span>
                </div>
                <div className="pass-qr-details">
                  <small>Valid for 15 minutes. Scan with a reception USB/Bluetooth QR scanner, or paste the pass into the reception field. Reopen this pass to refresh it.</small>
                  <button type="button" className="button secondary" onClick={() => void navigator.clipboard.writeText(pass.qr_data)}>Copy scan code</button>
                  {Number(pass.balance_due) > 0 && (
                    <div className="pass-due-alert">
                      <AlertTriangle size={12} /> Fee Balance Due: ₹{pass.balance_due}
                    </div>
                  )}
                </div>
              </div>

              {/* Card Footer */}
              <div className="pass-footer">
                <span>AURUM LUXURY WELLNESS CLUB</span>
                <span>MEMBER ID: #{pass.member_id}</span>
              </div>
            </div>
          </div>
        ) : null}
      </div>

      <div className="dialog-actions">
        {pass && (
          <button type="button" className="button primary" onClick={handlePrint}>
            Print / Save Pass
          </button>
        )}
        <button type="button" className="button secondary" onClick={onClose}>
          Close
        </button>
      </div>
    </Dialog>
  )
}

function ManualCheckInModal({
  gymId,
  onClose,
  onSuccess,
}: {
  gymId: number
  onClose: () => void
  onSuccess: (record: AttendanceRecord) => void
}) {
  const [members, setMembers] = useState<Member[]>([])
  const [loadingMembers, setLoadingMembers] = useState(true)
  const [selectedMemberId, setSelectedMemberId] = useState<number | ''>('')
  const [punchSource, setPunchSource] = useState<PunchSource>('desk_manual')
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    api
      .request<MemberList>(`/gyms/${gymId}/members?limit=100`)
      .then((data) => {
        if (!alive) return
        setMembers(data.items)
        if (data.items.length > 0) setSelectedMemberId(data.items[0].id)
      })
      .catch((err) => {
        if (alive) setError(errorMessage(err))
      })
      .finally(() => {
        if (alive) setLoadingMembers(false)
      })
    return () => {
      alive = false
    }
  }, [gymId])

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!selectedMemberId) return
    setBusy(true)
    setError('')
    try {
      const created = await api.request<AttendanceRecord>(`/gyms/${gymId}/attendance/punch-in`, {
        method: 'POST',
        body: JSON.stringify({
          member_id: Number(selectedMemberId),
          punch_source: punchSource,
          notes: notes.trim() || undefined,
        }),
      })
      onSuccess(created)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title="Manual Check-In Punch" className="dialog-wide" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}
          <p className="dialog-subtitle">
            Record manual check-in entry for walk-in or phone-verified members.
          </p>

          <div className="form-section-card">
            <span className="form-section-title">Member Selection</span>
            <div className="field">
              <label htmlFor="manual-checkin-member">Select Member</label>
              <select
                id="manual-checkin-member"
                value={selectedMemberId}
                disabled={loadingMembers}
                onChange={(e) => setSelectedMemberId(Number(e.target.value))}
              >
                {members.map((m) => (
                  <option key={m.id} value={m.id}>
                    {m.full_name} ({m.member_code}) · {m.phone}
                  </option>
                ))}
              </select>
            </div>

            <div className="form-grid">
              <div className="field">
                <label htmlFor="manual-punch-source">Punch Entry Source</label>
                <select
                  id="manual-punch-source"
                  value={punchSource}
                  onChange={(e) => setPunchSource(e.target.value as PunchSource)}
                >
                  <option value="desk_manual">Reception Desk Manual Entry</option>
                  <option value="staff_scan">Staff Barcode / QR Scan</option>
                  <option value="member_app_qr">Member Mobile App Self Scan</option>
                  <option value="biometric">Biometric Gate / Turnstile</option>
                </select>
              </div>

              <Field
                label="Workout Note / Remarks · optional"
                placeholder="e.g. Personal training session, Guest pass"
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
              />
            </div>
          </div>
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button className="button primary" disabled={busy || !selectedMemberId}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Punching In…' : 'Punch In Member'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function GymAttendance({ membership }: { membership: Membership }) {
  const { gym, role } = membership
  const canManage = role === 'owner' || role === 'staff'

  const [tab, setTab] = useState<'live' | 'logs' | 'absentees'>('live')

  // Top KPI analytics
  const [analytics, setAnalytics] = useState<AttendanceAnalyticsSummary | null>(null)
  const [revision, setRevision] = useState(0)

  // Kiosk Fast Punch Bar
  const [kioskInput, setKioskInput] = useState('')
  const [kioskBusy, setKioskBusy] = useState(false)
  const [kioskAlert, setKioskAlert] = useState<{
    success: boolean
    message: string
    record?: AttendanceRecord
  } | null>(null)

  // Live Floor Roster
  const [liveFloor, setLiveFloor] = useState<LiveFloorSummary | null>(null)
  const [loadingLive, setLoadingLive] = useState(true)

  // Daily Logs Register
  const [logsResult, setLogsResult] = useState<AttendanceList | null>(null)
  const [selectedDate, setSelectedDate] = useState<string>(businessDate())
  const [statusFilter, setStatusFilter] = useState<string>('all')
  const [query, setQuery] = useState('')
  const [draftQuery, setDraftQuery] = useState('')
  const [page, setPage] = useState(0)
  const [loadingLogs, setLoadingLogs] = useState(false)

  // Absentee Retention Tracker
  const [absentees, setAbsentees] = useState<AbsenteeMemberItem[]>([])
  const [loadingAbsentees, setLoadingAbsentees] = useState(false)

  // Modals
  const [manualModal, setManualModal] = useState(false)
  const [viewPassMemberId, setViewPassMemberId] = useState<number | null>(null)
  const [punchOutBusyId, setPunchOutBusyId] = useState<number | null>(null)

  const kioskInputRef = useRef<HTMLInputElement>(null)

  // Load Analytics
  useEffect(() => {
    let alive = true
    api
      .request<AttendanceAnalyticsSummary>(`/gyms/${gym.id}/attendance/analytics`)
      .then((data) => {
        if (alive) setAnalytics(data)
      })
      .catch(() => {})
    return () => {
      alive = false
    }
  }, [gym.id, revision])

  // Load Live Floor Roster
  useEffect(() => {
    let alive = true
    setLoadingLive(true)
    api
      .request<LiveFloorSummary>(`/gyms/${gym.id}/attendance/live`)
      .then((data) => {
        if (alive) setLiveFloor(data)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingLive(false)
      })
    return () => {
      alive = false
    }
  }, [gym.id, revision])

  // Load Daily Logs
  useEffect(() => {
    if (tab !== 'logs') return
    let alive = true
    setLoadingLogs(true)

    const params = new URLSearchParams({
      offset: String(page * PAGE_SIZE),
      limit: String(PAGE_SIZE),
    })
    if (selectedDate) params.set('log_date', selectedDate)
    if (statusFilter !== 'all') params.set('status', statusFilter)
    if (query.trim()) params.set('q', query.trim())

    api
      .request<AttendanceList>(`/gyms/${gym.id}/attendance?${params}`)
      .then((data) => {
        if (alive) setLogsResult(data)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingLogs(false)
      })

    return () => {
      alive = false
    }
  }, [gym.id, tab, selectedDate, statusFilter, query, page, revision])

  // Load Absentee Members
  useEffect(() => {
    if (tab !== 'absentees') return
    let alive = true
    setLoadingAbsentees(true)
    api
      .request<AbsenteeMemberItem[]>(`/gyms/${gym.id}/attendance/absentees`)
      .then((data) => {
        if (alive) setAbsentees(data)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingAbsentees(false)
      })
    return () => {
      alive = false
    }
  }, [gym.id, tab, revision])

  // Handle Kiosk Quick Punch (Enter in search bar)
  async function handleKioskSubmit(e: FormEvent) {
    e.preventDefault()
    const val = kioskInput.trim()
    if (!val) return
    setKioskBusy(true)
    setKioskAlert(null)
    try {
      const isNum = /^\d+$/.test(val)
      const payload = val.startsWith('AURUM:') ? {qr_token: val, punch_source: 'staff_scan'} : isNum && val.length >= 7 ? { phone: val } : { member_code: val }

      const record = await api.request<AttendanceRecord>(`/gyms/${gym.id}/attendance/quick-toggle`, {
        method: 'POST',
        body: JSON.stringify(payload),
      })

      const isInside = record.status === 'inside'
      setKioskAlert({
        success: true,
        message: isInside
          ? `Welcome, ${record.member_name}! Punched IN successfully.`
          : `Goodbye, ${record.member_name}! Punched OUT (Workout Duration: ${record.duration_minutes}m).`,
        record,
      })
      setKioskInput('')
      setRevision((v) => v + 1)
    } catch (err) {
      setKioskAlert({
        success: false,
        message: errorMessage(err),
      })
    } finally {
      setKioskBusy(false)
      if (kioskInputRef.current) kioskInputRef.current.focus()
    }
  }

  // 1-Click Punch Out from Live Floor
  async function handlePunchOut(item: LiveFloorRosterItem) {
    setPunchOutBusyId(item.attendance_id)
    try {
      await api.request<AttendanceRecord>(
        `/gyms/${gym.id}/attendance/${item.attendance_id}/punch-out`,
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

  return (
    <>
      <PageTitle
        eyebrow="ATTENDANCE & ACCESS GATE"
        title="Daily Floor Check-in & Live Occupancy."
        description={`${gym.name} · Real-time gym floor roster, reception desk quick-punch, and member digital access passes.`}
        action={
          canManage && (
            <button
              className="button primary"
              onClick={() => {
                setKioskAlert(null)
                setManualModal(true)
              }}
            >
              <Plus size={17} /> Manual check-in
            </button>
          )
        }
      />

      {/* Top 4 Attendance Metric Cards */}
      <div className="stat-grid member-stat-grid" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))' }}>
        {/* Today's Footfall */}
        <div className="stat-card">
          <div className="stat-top">
            <span>TODAY'S CHECK-INS</span>
            <Calendar size={18} style={{ color: '#86efac' }} />
          </div>
          <strong className="stat-active-num">
            {analytics ? analytics.today_checkins : 0}
          </strong>
          <span className="stat-caption">Total member visits logged today</span>
        </div>

        {/* Live on Floor */}
        <div
          className="stat-card"
          style={{ cursor: 'pointer', borderColor: tab === 'live' ? 'var(--gold)' : undefined }}
          onClick={() => setTab('live')}
          title="Click to view Live Floor Roster"
        >
          <div className="stat-top">
            <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
              <span className="live-pulse-dot" /> CURRENTLY ON FLOOR
            </span>
            <Users size={18} style={{ color: 'var(--gold-light)' }} />
          </div>
          <strong style={{ color: 'var(--gold-light)' }}>
            {analytics ? analytics.currently_on_floor : 0}
            <small style={{ fontSize: 13, marginLeft: 8, textTransform: 'uppercase', letterSpacing: 1, color: 'var(--muted)' }}>
              ({liveFloor?.crowd_level || 'low'} crowd)
            </small>
          </strong>
          <span className="stat-caption">Active athletes currently working out</span>
        </div>

        {/* Avg Workout Time */}
        <div className="stat-card">
          <div className="stat-top">
            <span>AVG WORKOUT TIME</span>
            <Timer size={18} style={{ color: '#7dd3fc' }} />
          </div>
          <strong style={{ color: '#7dd3fc' }}>
            {analytics ? analytics.avg_duration_minutes : 0}
            <small style={{ fontSize: 14, marginLeft: 4, fontWeight: 400, color: 'var(--muted)' }}>mins</small>
          </strong>
          <span className="stat-caption">Average workout session length</span>
        </div>

        {/* Month Footfall */}
        <div className="stat-card">
          <div className="stat-top">
            <span>THIS MONTH'S VISITS</span>
            <ShieldCheck size={18} />
          </div>
          <strong>{analytics ? analytics.month_total_visits : 0}</strong>
          <span className="stat-caption">Month-to-date total attendance</span>
        </div>
      </div>

      {!canManage && (
        <p className="notice-inline">
          <LockKeyhole size={16} /> You have trainer view-only access to live rosters and attendance logs.
        </p>
      )}

      {/* Kiosk Fast Punch Bar (Reception Desk Mode) */}
      {canManage && (
        <section className="kiosk-punch-bar">
          <div className="kiosk-bar-left">
            <div className="kiosk-icon-box">
              <Zap size={22} />
            </div>
            <div>
              <strong>Quick Reception Punch In / Out</strong>
              <p className="subtle">Scan barcode / QR or type Member Code (e.g. MEM-0001) or Phone and hit Enter.</p>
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
                {kioskAlert.record.plan_name && (
                  <span>Plan: <strong>{kioskAlert.record.plan_name}</strong></span>
                )}
                {kioskAlert.record.membership_is_expiring_soon && (
                  <span className="days-counter-pill days-warn" style={{ fontSize: 9 }}>
                    ⚠️ Plan Expiring in {kioskAlert.record.membership_days_remaining}d!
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

      {/* 3 Tab Navigation */}
      <div className="payment-tab-nav" style={{ marginTop: 24 }}>
        <button
          type="button"
          className={`payment-tab-btn ${tab === 'live' ? 'active' : ''}`}
          onClick={() => setTab('live')}
        >
          <span className="live-pulse-dot" style={{ marginRight: 2 }} /> Currently on Floor
          {liveFloor && <span className="count-pill" style={{ marginLeft: 6 }}>{liveFloor.currently_inside_count}</span>}
        </button>
        <button
          type="button"
          className={`payment-tab-btn ${tab === 'logs' ? 'active' : ''}`}
          onClick={() => setTab('logs')}
        >
          <Calendar size={16} /> Attendance Register (Daily Logs)
        </button>
        <button
          type="button"
          className={`payment-tab-btn ${tab === 'absentees' ? 'active' : ''}`}
          onClick={() => setTab('absentees')}
        >
          <AlertTriangle size={16} /> Absentee Tracker (7+ Days Inactive)
          {analytics && analytics.absentee_7_days_count > 0 && (
            <span className="days-counter-pill days-warn" style={{ marginLeft: 6 }}>
              {analytics.absentee_7_days_count}
            </span>
          )}
        </button>
      </div>

      {/* Tab 1: Live Floor Roster */}
      {tab === 'live' && (
        <section className="panel members-table-panel">
          <div style={{ padding: '16px 20px', borderBottom: '1px solid #30372d', display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 10 }}>
            <div>
              <strong style={{ fontSize: 16 }}>Live Workout Roster</strong>
              <p className="subtle" style={{ margin: '2px 0 0' }}>
                All athletes currently on floor. Sessions over 4 hours auto check out.
              </p>
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
              <span className={`crowd-badge crowd-${liveFloor?.crowd_level || 'low'}`}>
                Crowd Level: {liveFloor?.crowd_level?.toUpperCase() || 'LOW'}
              </span>
              <button
                type="button"
                className="button secondary small"
                title="Refresh Live Floor"
                onClick={() => setRevision((v) => v + 1)}
              >
                <RotateCcw size={13} /> Refresh
              </button>
            </div>
          </div>

          {loadingLive ? (
            <Spinner label="Checking live gym floor…" />
          ) : !liveFloor?.items.length ? (
            <EmptyState title="Gym floor is currently clear.">
              No active workout sessions right now. Use the Quick Punch Bar above or Manual Check-In to record arriving members!
            </EmptyState>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Member</th>
                  <th>ID Code</th>
                  <th>Check-In Time</th>
                  <th>Time on Floor</th>
                  <th>Membership Plan</th>
                  <th>Status & Alerts</th>
                  <th className="table-actions-col">Action</th>
                </tr>
              </thead>
              <tbody>
                {liveFloor.items.map((item) => (
                  <tr key={item.attendance_id}>
                    <td>
                      <div className="member-name-cell">
                        {item.member_photo_url ? (
                          <PrivateImage src={item.member_photo_url} alt="" className="member-avatar-img" width={32} height={32} />
                        ) : (
                          <div className="member-avatar-fallback" style={{ width: 32, height: 32, fontSize: 11 }}>
                            {item.member_name.slice(0, 2).toUpperCase()}
                          </div>
                        )}
                        <div>
                          <strong>{item.member_name}</strong>
                          {item.member_phone && <small style={{ display: 'block', color: 'var(--muted)' }}>{item.member_phone}</small>}
                        </div>
                      </div>
                    </td>
                    <td>
                      <span className="member-code-tag">{item.member_code}</span>
                    </td>
                    <td>
                      <span style={{ fontSize: 12 }}>
                        {new Date(item.check_in_time).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </span>
                    </td>
                    <td>
                      <span className="days-counter-pill days-good" style={{ fontSize: 11 }}>
                        <Timer size={12} /> {item.minutes_inside}m inside
                      </span>
                    </td>
                    <td>
                      {item.plan_name || 'General Access'}
                    </td>
                    <td>
                      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                        {item.membership_is_expiring_soon && (
                          <span className="days-counter-pill days-warn" style={{ fontSize: 9 }}>
                            Expiring Soon
                          </span>
                        )}
                        {Number(item.balance_due) > 0 ? (
                          <span className="days-counter-pill days-warn" style={{ fontSize: 9 }}>
                            Due: ₹{item.balance_due}
                          </span>
                        ) : (
                          <span className="status status-active" style={{ fontSize: 9, padding: '2px 7px' }}>
                            <span />
                            Access Valid
                          </span>
                        )}
                      </div>
                    </td>
                    <td className="table-actions-col">
                      <div style={{ display: 'flex', gap: 6, justifyContent: 'flex-end' }}>
                        <button
                          type="button"
                          className="button secondary small"
                          title="View Digital Pass & QR"
                          onClick={() => setViewPassMemberId(item.member_id)}
                        >
                          <QrCode size={13} /> Pass
                        </button>
                        {canManage && (
                          <button
                            type="button"
                            className="button primary small"
                            disabled={punchOutBusyId === item.attendance_id}
                            onClick={() => handlePunchOut(item)}
                          >
                            {punchOutBusyId === item.attendance_id ? (
                              <LoaderCircle size={13} className="spin" />
                            ) : (
                              <LogOut size={13} />
                            )}
                            Punch Out
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </section>
      )}

      {/* Tab 2: Attendance Register (Daily History) */}
      {tab === 'logs' && (
        <>
          <div className="list-toolbar plan-toolbar">
            <h2>Attendance Register</h2>

            <div className="plan-filters">
              {/* Quick Date Chips */}
              <button
                type="button"
                className={`button secondary small ${selectedDate === businessDate() ? 'primary' : ''}`}
                onClick={() => {
                  setPage(0)
                  setSelectedDate(businessDate())
                }}
              >
                Today
              </button>

              <button
                type="button"
                className="button secondary small"
                onClick={() => {
                  setPage(0)
                  const d = new Date()
                  d.setDate(d.getDate() - 1)
                  setSelectedDate(businessDate(d))
                }}
              >
                Yesterday
              </button>

              <input
                type="date"
                value={selectedDate}
                onChange={(e) => {
                  setPage(0)
                  setSelectedDate(e.target.value)
                }}
                style={{
                  background: 'var(--surface)',
                  border: '1px solid var(--border)',
                  color: 'var(--cream)',
                  borderRadius: 5,
                  padding: '8px 12px',
                  fontSize: 11,
                }}
              />

              <select
                aria-label="Filter by session status"
                value={statusFilter}
                onChange={(e) => {
                  setPage(0)
                  setStatusFilter(e.target.value)
                }}
              >
                <option value="all">All Sessions</option>
                <option value="inside">Currently Inside</option>
                <option value="completed">Completed</option>
              </select>

              <form
                className="search-field"
                onSubmit={(e) => {
                  e.preventDefault()
                  setPage(0)
                  setQuery(draftQuery.trim())
                }}
              >
                <Search size={16} />
                <input
                  aria-label="Search attendance records"
                  value={draftQuery}
                  onChange={(e) => setDraftQuery(e.target.value)}
                  placeholder="Member name, code, phone…"
                />
                <button type="submit" className="icon-button" aria-label="Submit search">
                  <ArrowRight size={15} />
                </button>
              </form>
            </div>
          </div>

          {loadingLogs ? (
            <Spinner label="Loading attendance register…" />
          ) : !logsResult?.items.length ? (
            <section className="panel">
              <EmptyState title="No attendance logs found for this filter.">
                Try selecting a different date or clearing your search filters.
              </EmptyState>
            </section>
          ) : (
            <section className="panel members-table-panel">
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Member</th>
                    <th>Code</th>
                    <th>Plan</th>
                    <th>Check In</th>
                    <th>Check Out</th>
                    <th style={{ textAlign: 'right' }}>Workout Duration</th>
                    <th>Source</th>
                    <th>Status</th>
                    <th className="table-actions-col">Pass</th>
                  </tr>
                </thead>
                <tbody>
                  {logsResult.items.map((r) => (
                    <tr key={r.id}>
                      <td>
                        <strong>{r.member_name}</strong>
                        {r.member_phone && <small style={{ display: 'block', color: 'var(--muted)' }}>{r.member_phone}</small>}
                      </td>
                      <td>
                        <span className="member-code-tag">{r.member_code}</span>
                      </td>
                      <td>{r.plan_name || 'General Access'}</td>
                      <td>
                        {new Date(r.check_in_time).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </td>
                      <td>
                        {r.check_out_time ? (
                          new Date(r.check_out_time).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
                        ) : (
                          <span className="subtle">Active Session</span>
                        )}
                      </td>
                      <td style={{ textAlign: 'right', fontWeight: 600 }}>
                        {r.duration_minutes ? (
                          <span style={{ color: '#86efac' }}>{r.duration_minutes}m</span>
                        ) : (
                          <span style={{ color: 'var(--gold-light)' }}>Working out…</span>
                        )}
                      </td>
                      <td>
                        <span style={{ textTransform: 'capitalize', fontSize: 10, color: 'var(--muted)' }}>
                          {r.punch_source.replace('_', ' ')}
                        </span>
                      </td>
                      <td>
                        <span
                          className={`status ${
                            r.status === 'inside'
                              ? 'status-active'
                              : r.status === 'completed'
                              ? 'status-active'
                              : 'status-inactive'
                          }`}
                          style={{ fontSize: 9, padding: '2px 7px' }}
                        >
                          <span />
                          {r.status === 'inside' ? 'Inside' : r.status}
                        </span>
                      </td>
                      <td className="table-actions-col">
                        <button
                          type="button"
                          className="button secondary small"
                          title="View Digital Pass & QR"
                          onClick={() => setViewPassMemberId(r.member_id)}
                        >
                          <QrCode size={13} /> Pass
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>

              {logsResult.total > PAGE_SIZE && (
                <div className="table-footer">
                  <span>
                    Showing {logsResult.offset + 1}–{Math.min(logsResult.offset + PAGE_SIZE, logsResult.total)} of {logsResult.total} logs
                  </span>
                  <div>
                    <button
                      type="button"
                      className="button secondary small"
                      disabled={page === 0}
                      onClick={() => setPage((p) => p - 1)}
                    >
                      Previous
                    </button>
                    <button
                      type="button"
                      className="button secondary small"
                      disabled={(page + 1) * PAGE_SIZE >= logsResult.total}
                      onClick={() => setPage((p) => p + 1)}
                    >
                      Next
                    </button>
                  </div>
                </div>
              )}
            </section>
          )}
        </>
      )}

      {/* Tab 3: Absentee & Retention Tracker */}
      {tab === 'absentees' && (
        <section className="panel members-table-panel">
          <div style={{ padding: '16px 20px', borderBottom: '1px solid #30372d', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div>
              <strong style={{ fontSize: 16 }}>Absentee & Retention Tracker (7+ Days Inactive)</strong>
              <p className="subtle" style={{ margin: '2px 0 0' }}>
                Active members who haven't attended the gym in a week or more. Connect via WhatsApp to retain them!
              </p>
            </div>
            <span className="days-counter-pill days-warn" style={{ fontSize: 12 }}>
              {absentees.length} Members At-Risk
            </span>
          </div>

          {loadingAbsentees ? (
            <Spinner label="Checking inactive member records…" />
          ) : !absentees.length ? (
            <EmptyState title="Awesome! High member consistency!">
              All active members have attended workout sessions within the last 7 days!
            </EmptyState>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Member</th>
                  <th>ID Code</th>
                  <th>Contact Phone</th>
                  <th>Current Plan</th>
                  <th>Last Visit</th>
                  <th>Days Inactive</th>
                  <th className="table-actions-col">Re-Engage</th>
                </tr>
              </thead>
              <tbody>
                {absentees.map((m) => (
                  <tr key={m.member_id}>
                    <td>
                      <strong>{m.member_name}</strong>
                    </td>
                    <td>
                      <span className="member-code-tag">{m.member_code}</span>
                    </td>
                    <td>{m.phone}</td>
                    <td>{m.plan_name || 'Active Membership'}</td>
                    <td>
                      {m.last_visit_date ? m.last_visit_date : <span className="subtle">Never visited yet</span>}
                    </td>
                    <td>
                      <span className="days-counter-pill days-warn" style={{ fontSize: 11 }}>
                        <Flame size={12} /> {m.days_since_last_visit ? `${m.days_since_last_visit} days absent` : 'New member'}
                      </span>
                    </td>
                    <td className="table-actions-col">
                      <div style={{ display: 'flex', gap: 6, justifyContent: 'flex-end' }}>
                        <a
                          href={`https://wa.me/${m.phone.replace(/[^0-9]/g, '')}?text=Hi%20${encodeURIComponent(m.member_name)},%20we%20missed%20you%20at%20${encodeURIComponent(gym.name)}!%20Let's%20get%20that%20workout%20in%20this%20week!`}
                          target="_blank"
                          rel="noreferrer"
                          className="button primary small"
                          style={{ padding: '6px 10px', fontSize: 11, background: '#16a34a', borderColor: '#16a34a', color: '#fff' }}
                        >
                          <MessageCircle size={13} /> WhatsApp
                        </a>
                        <a
                          href={`tel:${m.phone}`}
                          className="button secondary small"
                          style={{ padding: '6px 10px', fontSize: 11 }}
                        >
                          <Phone size={13} /> Call
                        </a>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </section>
      )}

      {/* Manual Check-In Modal */}
      {manualModal && (
        <ManualCheckInModal
          gymId={gym.id}
          onClose={() => setManualModal(false)}
          onSuccess={(record) => {
            setRevision((v) => v + 1)
            setKioskAlert({
              success: true,
              message: `Manual check-in recorded for ${record.member_name}.`,
              record,
            })
          }}
        />
      )}

      {/* Digital Member ID Pass Modal */}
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

export default function Attendance() {
  const { selected, loading } = useClubs()
  if (loading) return <Spinner label="Loading gym workspace…" />
  if (!selected) {
    return (
      <div className="empty-state">
        <h2>No club selected</h2>
        <p>Please select a club from the switcher to view attendance & access tracking.</p>
        <Link to="/clubs" className="button primary">
          Go to My Clubs
        </Link>
      </div>
    )
  }
  return <GymAttendance key={`${selected.gym.id}:${selected.role}`} membership={selected} />
}

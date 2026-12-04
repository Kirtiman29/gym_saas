import PrivateImage from '../components/PrivateImage'
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Ban,
  Calendar,
  Camera,
  Check,
  Clock,
  CreditCard,
  Dumbbell,
  Edit,
  Eye,
  Filter,
  Flame,
  IndianRupee,
  Link as LinkIcon,
  LoaderCircle,
  LockKeyhole,
  Pencil,
  Phone,
  Plus,
  Power,
  QrCode,
  Receipt,
  RotateCcw,
  Search,
  ShieldCheck,
  Snowflake,
  Timer,
  Trash2,
  Unlink,
  UserCheck,
  UserMinus,
  UserRound,
  Users,
  UserX,
  X,
} from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import type { ChangeEvent, FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner, Status } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type {
  Gender,
  Member,
  MemberAttendanceStats,
  MemberCreate,
  MemberList,
  MemberMembership,
  Membership,
  MembershipList,
  MembershipPlan,
  MemberStatus,
  Payment,
  PaymentList,
  PlanList,
  StaffList,
  StaffMember,
} from '../lib/types'
import { DigitalPassModal } from './Attendance'
import { ReceiptModal, RecordPaymentModal } from './Payments'

const PAGE_SIZE = 10

function calculateEndDate(
  startDateStr: string,
  durationUnit: 'days' | 'months',
  durationValue: number
): string {
  const parts = startDateStr.split('-').map(Number)
  if (parts.length !== 3 || parts.some(isNaN)) return startDateStr
  const [year, month, day] = parts
  const start = new Date(year, month - 1, day)
  if (durationUnit === 'months') {
    const targetMonth = start.getMonth() + durationValue
    const targetDate = new Date(start.getFullYear(), targetMonth, start.getDate())
    if (targetDate.getMonth() !== ((targetMonth % 12) + 12) % 12) {
      targetDate.setDate(0)
    }
    targetDate.setDate(targetDate.getDate() - 1)
    const y = targetDate.getFullYear()
    const m = String(targetDate.getMonth() + 1).padStart(2, '0')
    const d = String(targetDate.getDate()).padStart(2, '0')
    return `${y}-${m}-${d}`
  } else {
    start.setDate(start.getDate() + durationValue - 1)
    const y = start.getFullYear()
    const m = String(start.getMonth() + 1).padStart(2, '0')
    const d = String(start.getDate()).padStart(2, '0')
    return `${y}-${m}-${d}`
  }
}

function getNextRenewalStartDate(previousEndDateStr: string): string {
  const todayStr = new Date().toISOString().slice(0, 10)
  if (previousEndDateStr >= todayStr) {
    const parts = previousEndDateStr.split('-').map(Number)
    const nextDate = new Date(parts[0], parts[1] - 1, parts[2] + 1)
    const y = nextDate.getFullYear()
    const m = String(nextDate.getMonth() + 1).padStart(2, '0')
    const d = String(nextDate.getDate()).padStart(2, '0')
    return `${y}-${m}-${d}`
  }
  return todayStr
}

function MemberAvatar({
  name,
  photoUrl,
  size = 40,
}: {
  name: string
  photoUrl?: string | null
  size?: number
}) {
  const initials =
    name
      .split(' ')
      .filter(Boolean)
      .slice(0, 2)
      .map((s) => s[0])
      .join('')
      .toUpperCase() || 'M'

  if (photoUrl) {
    return (
      <PrivateImage
        src={photoUrl}
        alt={name}
        className="member-avatar-img"
        style={{ width: size, height: size }}
      />
    )
  }

  return (
    <span
      className="member-avatar-fallback"
      style={{ width: size, height: size, fontSize: Math.max(10, Math.floor(size * 0.38)) }}
      aria-hidden="true"
    >
      {initials}
    </span>
  )
}

function MemberEditor({
  gymId,
  member,
  onClose,
  onSaved,
}: {
  gymId: number
  member: Member | null
  onClose: () => void
  onSaved: (saved: Member) => void
}) {
  const [fullName, setFullName] = useState(member?.full_name || '')
  const [phone, setPhone] = useState(member?.phone || '')
  const [email, setEmail] = useState(member?.email || '')
  const [gender, setGender] = useState<Gender | ''>(member?.gender || '')
  const [dateOfBirth, setDateOfBirth] = useState(member?.date_of_birth || '')
  const [joiningDate, setJoiningDate] = useState(
    member?.joining_date || new Date().toISOString().slice(0, 10)
  )
  const [memberCode, setMemberCode] = useState(member?.member_code || '')
  const [emergencyName, setEmergencyName] = useState(member?.emergency_contact_name || '')
  const [emergencyPhone, setEmergencyPhone] = useState(member?.emergency_contact_phone || '')
  const [address, setAddress] = useState(member?.address || '')
  const [notes, setNotes] = useState(member?.notes || '')
  const [status, setStatus] = useState<MemberStatus>(member?.status || 'active')

  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    setError('')

    if (!fullName.trim()) {
      setError('Please enter the member’s full name.')
      return
    }
    if (!phone.trim() || phone.trim().length < 7) {
      setError('Please enter a valid phone number (at least 7 digits).')
      return
    }

    setBusy(true)
    try {
      const payload: MemberCreate = {
        full_name: fullName.trim(),
        phone: phone.trim(),
        email: email.trim() || null,
        gender: (gender as Gender) || null,
        date_of_birth: dateOfBirth || null,
        joining_date: joiningDate || null,
        emergency_contact_name: emergencyName.trim() || null,
        emergency_contact_phone: emergencyPhone.trim() || null,
        address: address.trim() || null,
        notes: notes.trim() || null,
        member_code: memberCode.trim() || null,
        status,
      }

      const res = await api.request<Member>(
        `/gyms/${gymId}/members${member ? `/${member.id}` : ''}`,
        {
          method: member ? 'PATCH' : 'POST',
          body: JSON.stringify(payload),
        }
      )
      onSaved(res)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog
      title={member ? `Edit ${member.full_name}` : 'Register new member'}
      className="dialog-wide"
      onClose={() => !busy && onClose()}
    >
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          <p className="dialog-subtitle">
            {member
              ? 'Update personal details, contact information, and membership status.'
              : 'Add a new member to the gym directory. An account is not required for registration.'}
          </p>
          {error && <Alert>{error}</Alert>}

          <fieldset disabled={busy} className="member-form-body">
            {/* Section 1: Member Identity */}
            <div className="form-section-card">
              <span className="form-section-title">Identity & Contact</span>
              <div className="form-grid">
                <Field
                  label="Full name"
                  required
                  maxLength={100}
                  placeholder="e.g. Rahul Sharma"
                  value={fullName}
                  onChange={(e) => setFullName(e.target.value)}
                />
                <Field
                  label="Phone number"
                  required
                  maxLength={20}
                  placeholder="e.g. +91 9876543210"
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                />
              </div>
              <div className="form-grid">
                <Field
                  label="Email address · optional"
                  type="email"
                  maxLength={254}
                  placeholder="e.g. member@example.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                />
                <div className="field">
                  <label htmlFor="member-gender">Gender · optional</label>
                  <select
                    id="member-gender"
                    value={gender}
                    onChange={(e) => setGender(e.target.value as Gender | '')}
                  >
                    <option value="">Not specified</option>
                    <option value="male">Male</option>
                    <option value="female">Female</option>
                    <option value="other">Other</option>
                  </select>
                </div>
              </div>
            </div>

            {/* Section 2: Membership & Timeline */}
            <div className="form-section-card">
              <span className="form-section-title">Membership & Timing</span>
              <div className="form-grid">
                <Field
                  label="Joining date"
                  type="date"
                  required
                  value={joiningDate}
                  onChange={(e) => setJoiningDate(e.target.value)}
                />
                <Field
                  label="Date of birth · optional"
                  type="date"
                  value={dateOfBirth}
                  onChange={(e) => setDateOfBirth(e.target.value)}
                />
              </div>
              <div className="form-grid">
                <Field
                  label="Member ID · optional"
                  maxLength={32}
                  placeholder="Auto-generated if empty (e.g. MEM-0001)"
                  value={memberCode}
                  onChange={(e) => setMemberCode(e.target.value)}
                />
                <div className="field">
                  <label htmlFor="member-status">Membership status</label>
                  <select
                    id="member-status"
                    value={status}
                    onChange={(e) => setStatus(e.target.value as MemberStatus)}
                  >
                    <option value="active">Active</option>
                    <option value="inactive">Inactive</option>
                    <option value="blocked">Blocked</option>
                  </select>
                </div>
              </div>
            </div>

            {/* Section 3: Emergency & Medical */}
            <div className="form-section-card">
              <span className="form-section-title">Emergency & Additional</span>
              <div className="form-grid">
                <Field
                  label="Emergency contact person"
                  maxLength={100}
                  placeholder="e.g. Sunita Sharma (Mother)"
                  value={emergencyName}
                  onChange={(e) => setEmergencyName(e.target.value)}
                />
                <Field
                  label="Emergency contact phone"
                  maxLength={20}
                  placeholder="e.g. +91 9876500000"
                  value={emergencyPhone}
                  onChange={(e) => setEmergencyPhone(e.target.value)}
                />
              </div>
              <div className="form-grid">
                <div className="field">
                  <label htmlFor="member-address">Address · optional</label>
                  <textarea
                    id="member-address"
                    rows={2}
                    maxLength={1000}
                    placeholder="Home address or locality"
                    value={address}
                    onChange={(e) => setAddress(e.target.value)}
                  />
                </div>
                <div className="field">
                  <label htmlFor="member-notes">Fitness / Medical notes · optional</label>
                  <textarea
                    id="member-notes"
                    rows={2}
                    maxLength={2000}
                    placeholder="Goals, health history, or preferences"
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                  />
                </div>
              </div>
            </div>
          </fieldset>
        </div>

        <div className="dialog-actions">
          <button
            type="button"
            className="button secondary"
            disabled={busy}
            onClick={onClose}
          >
            Cancel
          </button>
          <button className="button primary" disabled={busy}>
            {busy && <LoaderCircle size={16} className="spin" />}
            {busy ? 'Saving…' : member ? 'Save changes' : 'Register member'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function AssignMembershipModal({
  gymId,
  member,
  onClose,
  onSuccess,
}: {
  gymId: number
  member: Member
  onClose: () => void
  onSuccess: (created: MemberMembership) => void
}) {
  const [plans, setPlans] = useState<MembershipPlan[]>([])
  const [loadingPlans, setLoadingPlans] = useState(true)
  const [selectedPlanId, setSelectedPlanId] = useState<number | ''>('')
  const [startDate, setStartDate] = useState(new Date().toISOString().slice(0, 10))
  const [endDate, setEndDate] = useState('')
  const [agreedPrice, setAgreedPrice] = useState('')
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    api
      .request<PlanList>(`/gyms/${gymId}/plans?is_active=true&limit=100`)
      .then((data) => {
        if (!alive) return
        setPlans(data.items)
        if (data.items.length > 0) {
          const first = data.items[0]
          setSelectedPlanId(first.id)
          setAgreedPrice(first.price)
          setEndDate(calculateEndDate(startDate, first.duration_unit, first.duration_value))
        }
      })
      .catch((err) => {
        if (alive) setError(errorMessage(err))
      })
      .finally(() => {
        if (alive) setLoadingPlans(false)
      })
    return () => {
      alive = false
    }
  }, [gymId])

  function handlePlanChange(planId: number) {
    setSelectedPlanId(planId)
    const plan = plans.find((p) => p.id === planId)
    if (plan) {
      setAgreedPrice(plan.price)
      setEndDate(calculateEndDate(startDate, plan.duration_unit, plan.duration_value))
    }
  }

  function handleStartDateChange(newStart: string) {
    setStartDate(newStart)
    const plan = plans.find((p) => p.id === selectedPlanId)
    if (plan) {
      setEndDate(calculateEndDate(newStart, plan.duration_unit, plan.duration_value))
    }
  }

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!selectedPlanId) return
    setBusy(true)
    setError('')
    try {
      const created = await api.request<MemberMembership>(`/gyms/${gymId}/memberships/assign`, {
        method: 'POST',
        body: JSON.stringify({
          member_id: member.id,
          plan_id: Number(selectedPlanId),
          agreed_price: agreedPrice ? Number(agreedPrice) : undefined,
          start_date: startDate || undefined,
          end_date: endDate || undefined,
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

  const selectedPlan = plans.find((p) => p.id === selectedPlanId)

  return (
    <Dialog title={`Assign Plan · ${member.full_name}`} className="dialog-wide" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}
          <p className="dialog-subtitle">
            Assign a membership plan to <strong>{member.full_name}</strong> ({member.member_code}).
          </p>

          {loadingPlans ? (
            <div className="loading-state">
              <LoaderCircle size={16} className="spin" /> Loading available plans…
            </div>
          ) : plans.length === 0 ? (
            <div className="empty-state">
              <p>No active membership plans found in this gym.</p>
              <Link to="/plans" className="button primary small" onClick={onClose}>
                Create a plan first
              </Link>
            </div>
          ) : (
            <>
              <div className="form-section-card">
                <span className="form-section-title">Select Membership Plan</span>
                <div className="field">
                  <label htmlFor="assign-plan">Membership Plan</label>
                  <select
                    id="assign-plan"
                    value={selectedPlanId}
                    onChange={(e) => handlePlanChange(Number(e.target.value))}
                  >
                    {plans.map((p) => (
                      <option key={p.id} value={p.id}>
                        {p.name} · ₹{p.price} ({p.duration_value} {p.duration_unit})
                      </option>
                    ))}
                  </select>
                </div>

                {selectedPlan && (
                  <div className="plan-select-summary">
                    <span>
                      Standard Plan Duration: <strong>{selectedPlan.duration_value} {selectedPlan.duration_unit}</strong>
                    </span>
                    <span>
                      Catalog Price: <strong>₹{selectedPlan.price}</strong>
                    </span>
                  </div>
                )}
              </div>

              <div className="form-section-card">
                <span className="form-section-title">Validity & Agreed Pricing</span>
                <div className="form-grid">
                  <Field
                    label="Start Date"
                    type="date"
                    required
                    value={startDate}
                    onChange={(e) => handleStartDateChange(e.target.value)}
                  />
                  <Field
                    label="End Date (Auto-calculated)"
                    type="date"
                    required
                    value={endDate}
                    onChange={(e) => setEndDate(e.target.value)}
                  />
                </div>
                <div className="form-grid">
                  <Field
                    label="Agreed Price (₹)"
                    type="number"
                    step="0.01"
                    min="0"
                    placeholder="Enter agreed price"
                    value={agreedPrice}
                    onChange={(e) => setAgreedPrice(e.target.value)}
                  />
                  <div className="field">
                    <label htmlFor="assign-notes">Notes / Special terms · optional</label>
                    <textarea
                      id="assign-notes"
                      rows={1}
                      placeholder="Special discount reason, referral, etc."
                      value={notes}
                      onChange={(e) => setNotes(e.target.value)}
                    />
                  </div>
                </div>
              </div>
            </>
          )}
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button className="button primary" disabled={busy || loadingPlans || plans.length === 0}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Assigning…' : 'Confirm Assignment'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

export function RenewMembershipModal({
  gymId,
  member,
  previousMembership,
  onClose,
  onSuccess,
}: {
  gymId: number
  member: Member
  previousMembership: MemberMembership
  onClose: () => void
  onSuccess: (renewed: MemberMembership) => void
}) {
  const [plans, setPlans] = useState<MembershipPlan[]>([])
  const [loadingPlans, setLoadingPlans] = useState(true)
  const [selectedPlanId, setSelectedPlanId] = useState<number | ''>(previousMembership.plan_id || '')
  const defaultNextStart = getNextRenewalStartDate(previousMembership.end_date)
  const [startDate, setStartDate] = useState(defaultNextStart)
  const [endDate, setEndDate] = useState('')
  const [agreedPrice, setAgreedPrice] = useState(previousMembership.agreed_price)
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    api
      .request<PlanList>(`/gyms/${gymId}/plans?is_active=true&limit=100`)
      .then((data) => {
        if (!alive) return
        setPlans(data.items)
        const match = data.items.find((p) => p.id === previousMembership.plan_id) || data.items[0]
        if (match) {
          setSelectedPlanId(match.id)
          setAgreedPrice(match.price)
          setEndDate(calculateEndDate(startDate, match.duration_unit, match.duration_value))
        }
      })
      .catch((err) => {
        if (alive) setError(errorMessage(err))
      })
      .finally(() => {
        if (alive) setLoadingPlans(false)
      })
    return () => {
      alive = false
    }
  }, [gymId, previousMembership.plan_id])

  function handlePlanChange(planId: number) {
    setSelectedPlanId(planId)
    const plan = plans.find((p) => p.id === planId)
    if (plan) {
      setAgreedPrice(plan.price)
      setEndDate(calculateEndDate(startDate, plan.duration_unit, plan.duration_value))
    }
  }

  function handleStartDateChange(newStart: string) {
    setStartDate(newStart)
    const plan = plans.find((p) => p.id === selectedPlanId)
    if (plan) {
      setEndDate(calculateEndDate(newStart, plan.duration_unit, plan.duration_value))
    }
  }

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!selectedPlanId) return
    setBusy(true)
    setError('')
    try {
      const renewed = await api.request<MemberMembership>(
        `/gyms/${gymId}/memberships/${previousMembership.id}/renew`,
        {
          method: 'POST',
          body: JSON.stringify({
            plan_id: Number(selectedPlanId),
            agreed_price: agreedPrice ? Number(agreedPrice) : undefined,
            start_date: startDate || undefined,
            end_date: endDate || undefined,
            notes: notes.trim() || undefined,
          }),
        }
      )
      onSuccess(renewed)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title={`1-Click Renewal · ${member.full_name}`} className="dialog-wide" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}

          <div className="action-confirm-notice">
            <strong>Seamless Renewal:</strong> Previous plan (<em>{previousMembership.plan_name_snapshot}</em>) ends on <strong>{previousMembership.end_date}</strong>. The renewal begins continuously on <strong>{startDate}</strong>.
          </div>

          <div className="form-section-card">
            <span className="form-section-title">Select Plan for Renewal</span>
            <div className="field">
              <label htmlFor="renew-plan">Membership Plan</label>
              <select
                id="renew-plan"
                value={selectedPlanId}
                onChange={(e) => handlePlanChange(Number(e.target.value))}
              >
                {plans.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} · ₹{p.price} ({p.duration_value} {p.duration_unit})
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="form-section-card">
            <span className="form-section-title">Continuous Validity & Price</span>
            <div className="form-grid">
              <Field
                label="New Start Date"
                type="date"
                required
                value={startDate}
                onChange={(e) => handleStartDateChange(e.target.value)}
              />
              <Field
                label="New End Date"
                type="date"
                required
                value={endDate}
                onChange={(e) => setEndDate(e.target.value)}
              />
            </div>
            <div className="form-grid">
              <Field
                label="Agreed Price (₹)"
                type="number"
                step="0.01"
                min="0"
                placeholder="Enter renewal price"
                value={agreedPrice}
                onChange={(e) => setAgreedPrice(e.target.value)}
              />
              <div className="field">
                <label htmlFor="renew-notes">Renewal Notes · optional</label>
                <textarea
                  id="renew-notes"
                  rows={1}
                  placeholder="e.g. Loyalty renewal discount applied"
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                />
              </div>
            </div>
          </div>
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button className="button primary" disabled={busy || loadingPlans}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Renewing…' : 'Confirm Renewal'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function FreezeMembershipModal({
  gymId,
  membership,
  onClose,
  onSuccess,
}: {
  gymId: number
  membership: MemberMembership
  onClose: () => void
  onSuccess: (frozen: MemberMembership) => void
}) {
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError('')
    try {
      const frozen = await api.request<MemberMembership>(
        `/gyms/${gymId}/memberships/${membership.id}/freeze`,
        {
          method: 'POST',
          body: JSON.stringify({ reason: reason.trim() || undefined }),
        }
      )
      onSuccess(frozen)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title="Freeze Membership" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}
          <div className="action-confirm-notice">
            Freezing membership for <strong>{membership.plan_name_snapshot}</strong> pauses the validity countdown. When unfrozen later, the expiry end date (currently <strong>{membership.end_date}</strong>) will be extended automatically by the days it remained frozen.
          </div>
          <div className="field">
            <label htmlFor="freeze-reason">Reason for freezing · optional</label>
            <input
              id="freeze-reason"
              type="text"
              maxLength={255}
              placeholder="e.g. Vacation, Medical recovery, Out of station"
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
          </div>
        </div>
        <div className="dialog-actions">
          <button type="button" className="button secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button className="button primary" disabled={busy}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Freezing…' : 'Freeze Membership'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function CancelMembershipModal({
  gymId,
  membership,
  onClose,
  onSuccess,
}: {
  gymId: number
  membership: MemberMembership
  onClose: () => void
  onSuccess: (cancelled: MemberMembership) => void
}) {
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError('')
    try {
      const cancelled = await api.request<MemberMembership>(
        `/gyms/${gymId}/memberships/${membership.id}/cancel`,
        {
          method: 'POST',
          body: JSON.stringify({ reason: reason.trim() || undefined }),
        }
      )
      onSuccess(cancelled)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title="Cancel Membership" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}
          <div className="action-danger-notice">
            <AlertTriangle size={15} style={{ display: 'inline', marginRight: 6 }} />
            Are you sure you want to cancel the membership for <strong>{membership.plan_name_snapshot}</strong>? This action immediately stops membership benefits.
          </div>
          <div className="field">
            <label htmlFor="cancel-reason">Reason for cancellation · optional</label>
            <input
              id="cancel-reason"
              type="text"
              maxLength={255}
              placeholder="e.g. Relocated to another city, Discontinued fitness routine"
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
          </div>
        </div>
        <div className="dialog-actions">
          <button type="button" className="button secondary" disabled={busy} onClick={onClose}>
            Keep Membership
          </button>
          <button className="button secondary" style={{ color: '#f87171', borderColor: 'rgba(248,113,113,0.3)' }} disabled={busy}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Cancelling…' : 'Confirm Cancellation'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function MemberDetailsModal({
  gymId,
  member,
  canManage,
  onClose,
  onEdit,
  onRefresh,
}: {
  gymId: number
  member: Member
  canManage: boolean
  onClose: () => void
  onEdit: () => void
  onRefresh: (updated: Member) => void
}) {
  const [current, setCurrent] = useState<Member>(member)
  const [photoBusy, setPhotoBusy] = useState(false)
  const [statusBusy, setStatusBusy] = useState(false)
  const [linkBusy, setLinkBusy] = useState(false)
  const [linkEmail, setLinkEmail] = useState('')
  const [showLinkForm, setShowLinkForm] = useState(false)
  const [message, setMessage] = useState<{ text: string; success?: boolean } | null>(null)

  const [memberships, setMemberships] = useState<MemberMembership[]>([])
  const [loadingMemberships, setLoadingMemberships] = useState(true)
  const [assignModal, setAssignModal] = useState(false)
  const [renewModal, setRenewModal] = useState<MemberMembership | null>(null)
  const [freezeModal, setFreezeModal] = useState<MemberMembership | null>(null)
  const [cancelModal, setCancelModal] = useState<MemberMembership | null>(null)
  const [unfreezeBusy, setUnfreezeBusy] = useState(false)

  const [payments, setPayments] = useState<Payment[]>([])
  const [loadingPayments, setLoadingPayments] = useState(true)
  const [recordPaymentModal, setRecordPaymentModal] = useState(false)
  const [viewReceiptId, setViewReceiptId] = useState<number | null>(null)
  const [paymentRevision, setPaymentRevision] = useState(0)

  const [attendanceStats, setAttendanceStats] = useState<MemberAttendanceStats | null>(null)
  const [loadingAttendance, setLoadingAttendance] = useState(true)
  const [passModalOpen, setPassModalOpen] = useState(false)

  const [trainers, setTrainers] = useState<StaffMember[]>([])
  const [loadingTrainers, setLoadingTrainers] = useState(false)
  const [assigningTrainer, setAssigningTrainer] = useState(false)
  const [showTrainerSelect, setShowTrainerSelect] = useState(false)
  const [selectedTrainerId, setSelectedTrainerId] = useState<number | null>(current.assigned_trainer_id ?? null)

  const fileInputRef = useRef<HTMLInputElement>(null)

  useEffect(() => {
    let alive = true
    if (canManage) {
      setLoadingTrainers(true)
      api
        .request<StaffList>(`/gyms/${gymId}/staff?role=trainer&is_active=true`)
        .then((res) => {
          if (alive && Array.isArray(res?.items)) setTrainers(res.items)
        })
        .catch(() => {})
        .finally(() => {
          if (alive) setLoadingTrainers(false)
        })
    }
    return () => {
      alive = false
    }
  }, [gymId, canManage])

  async function handleAssignTrainer(trainerId: number | null) {
    setAssigningTrainer(true)
    setMessage(null)
    try {
      const updated = await api.request<Member>(`/gyms/${gymId}/members/${current.id}/assign-trainer`, {
        method: 'POST',
        body: JSON.stringify({ trainer_user_id: trainerId }),
      })
      setCurrent(updated)
      onRefresh(updated)
      setShowTrainerSelect(false)
      setMessage({
        text: trainerId
          ? `Assigned personal trainer ${updated.assigned_trainer_name || 'Coach'} successfully.`
          : 'Personal trainer unassigned.',
        success: true,
      })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setAssigningTrainer(false)
    }
  }

  useEffect(() => {
    let alive = true
    setLoadingMemberships(true)
    api
      .request<MembershipList>(`/gyms/${gymId}/memberships?member_id=${current.id}&limit=50`)
      .then((data) => {
        if (alive && Array.isArray(data?.items)) setMemberships(data.items)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingMemberships(false)
      })
    return () => {
      alive = false
    }
  }, [gymId, current.id])

  useEffect(() => {
    let alive = true
    setLoadingPayments(true)
    api
      .request<PaymentList>(`/gyms/${gymId}/payments?member_id=${current.id}&limit=20`)
      .then((data) => {
        if (alive && Array.isArray(data?.items)) setPayments(data.items)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingPayments(false)
      })
    return () => {
      alive = false
    }
  }, [gymId, current.id, paymentRevision])

  useEffect(() => {
    let alive = true
    setLoadingAttendance(true)
    api
      .request<MemberAttendanceStats>(`/gyms/${gymId}/attendance/members/${current.id}/stats`)
      .then((data) => {
        if (alive && data && typeof data.visits_this_month === 'number') {
          setAttendanceStats(data)
        }
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingAttendance(false)
      })
    return () => {
      alive = false
    }
  }, [gymId, current.id])

  async function handleUnfreeze(m: MemberMembership) {
    setUnfreezeBusy(true)
    setMessage(null)
    try {
      const unfrozen = await api.request<MemberMembership>(
        `/gyms/${gymId}/memberships/${m.id}/unfreeze`,
        { method: 'POST' }
      )
      setMemberships((prev) => prev.map((item) => (item.id === unfrozen.id ? unfrozen : item)))
      setMessage({ text: 'Membership unfrozen successfully. Validity extended.', success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setUnfreezeBusy(false)
    }
  }

  const currentMembership =
    memberships.find((m) => ['active', 'upcoming', 'frozen'].includes(m.status)) ||
    memberships[0] ||
    null
  const historyMemberships = memberships.filter((m) => m.id !== currentMembership?.id)

  async function handlePhotoUpload(e: ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0]
    if (!file) return
    if (file.size > 5 * 1024 * 1024) {
      setMessage({ text: 'Photo size must not exceed 5 MB.' })
      return
    }

    setPhotoBusy(true)
    setMessage(null)
    const formData = new FormData()
    formData.append('file', file)

    try {
      const updated = await api.request<Member>(
        `/gyms/${gymId}/members/${current.id}/photo`,
        {
          method: 'POST',
          body: formData,
        }
      )
      setCurrent(updated)
      onRefresh(updated)
      setMessage({ text: 'Profile photo updated successfully.', success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setPhotoBusy(false)
      if (fileInputRef.current) fileInputRef.current.value = ''
    }
  }

  async function handlePhotoDelete() {
    setPhotoBusy(true)
    setMessage(null)
    try {
      const updated = await api.request<Member>(
        `/gyms/${gymId}/members/${current.id}/photo`,
        { method: 'DELETE' }
      )
      setCurrent(updated)
      onRefresh(updated)
      setMessage({ text: 'Photo removed.', success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setPhotoBusy(false)
    }
  }

  async function handleStatusChange(nextStatus: MemberStatus) {
    setStatusBusy(true)
    setMessage(null)
    try {
      const updated = await api.request<Member>(
        `/gyms/${gymId}/members/${current.id}`,
        {
          method: 'PATCH',
          body: JSON.stringify({ status: nextStatus }),
        }
      )
      setCurrent(updated)
      onRefresh(updated)
      setMessage({ text: `Member marked as ${nextStatus}.`, success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setStatusBusy(false)
    }
  }

  async function handleLinkAccount(e: FormEvent) {
    e.preventDefault()
    if (!linkEmail.trim()) return
    setLinkBusy(true)
    setMessage(null)
    try {
      const updated = await api.request<Member>(
        `/gyms/${gymId}/members/${current.id}/link-account`,
        {
          method: 'POST',
          body: JSON.stringify({ email: linkEmail.trim() }),
        }
      )
      setCurrent(updated)
      onRefresh(updated)
      setShowLinkForm(false)
      setLinkEmail('')
      setMessage({ text: 'Member linked to user account successfully.', success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setLinkBusy(false)
    }
  }

  async function handleUnlinkAccount() {
    setLinkBusy(true)
    setMessage(null)
    try {
      const updated = await api.request<Member>(
        `/gyms/${gymId}/members/${current.id}/link-account`,
        { method: 'DELETE' }
      )
      setCurrent(updated)
      onRefresh(updated)
      setMessage({ text: 'Member unlinked from login account.', success: true })
    } catch (err) {
      setMessage({ text: errorMessage(err) })
    } finally {
      setLinkBusy(false)
    }
  }

  return (
    <>
      <Dialog
        title={current.full_name}
        className="dialog-wide member-details-dialog"
        onClose={onClose}
    >
      <div className="dialog-scrollable">
        {message && <Alert success={message.success}>{message.text}</Alert>}

        {/* Hero Card */}
        <div className="member-hero-banner">
          <div className="member-avatar-container">
            <MemberAvatar name={current.full_name} photoUrl={current.photo_url} size={74} />
            {canManage && (
              <div className="member-avatar-pill-actions">
                <input
                  type="file"
                  ref={fileInputRef}
                  style={{ display: 'none' }}
                  accept="image/jpeg,image/png,image/webp"
                  onChange={handlePhotoUpload}
                />
                <button
                  type="button"
                  className="avatar-btn"
                  title="Upload photograph"
                  disabled={photoBusy}
                  onClick={() => fileInputRef.current?.click()}
                >
                  {photoBusy ? <LoaderCircle size={13} className="spin" /> : <Camera size={13} />}
                  <span>{current.photo_url ? 'Change' : 'Photo'}</span>
                </button>
                {current.photo_url && (
                  <button
                    type="button"
                    className="avatar-btn avatar-btn-danger"
                    title="Remove photograph"
                    disabled={photoBusy}
                    onClick={handlePhotoDelete}
                  >
                    <Trash2 size={13} />
                  </button>
                )}
              </div>
            )}
          </div>

          <div className="member-hero-meta">
            <div className="member-badge-group">
              <span className="member-code-tag">{current.member_code}</span>
              <Status value={current.status} />
              {current.user_id ? (
                <span className="tag-linked" title={`Linked to user #${current.user_id}`}>
                  <UserCheck size={13} /> App linked (#{current.user_id})
                </span>
              ) : (
                <span className="tag-walkin">Walk-in member</span>
              )}
            </div>
            <div className="member-hero-contacts">
              <span className="contact-item">
                <Phone size={13} /> {current.phone}
              </span>
              {current.email && <span className="contact-item">· {current.email}</span>}
            </div>
          </div>
        </div>

        {/* Active Membership Section */}
        <div className="membership-section-container">
          <div className="membership-section-top">
            <span className="membership-section-title">
              <ShieldCheck size={14} /> Membership Status
            </span>
            {canManage && !currentMembership && (
              <button
                type="button"
                className="button primary small"
                onClick={() => setAssignModal(true)}
              >
                <Plus size={13} /> Assign Plan
              </button>
            )}
          </div>

          {loadingMemberships ? (
            <div className="loading-state" style={{ minHeight: 80 }}>
              <LoaderCircle size={14} className="spin" /> Checking membership validity…
            </div>
          ) : currentMembership ? (
            <div
              className={`membership-card-${
                currentMembership.status === 'frozen'
                  ? 'frozen'
                  : currentMembership.status === 'expired' || currentMembership.status === 'cancelled'
                  ? 'expired'
                  : 'active'
              }`}
            >
              <div className="membership-header-row">
                <div className="membership-title-wrap">
                  <span className="membership-plan-name">{currentMembership.plan_name_snapshot}</span>
                </div>
                <div className="membership-status-badges">
                  {currentMembership.status === 'active' && (
                    <span
                      className={`days-counter-pill ${
                        currentMembership.is_expiring_soon ? 'days-warn' : 'days-good'
                      }`}
                    >
                      <Clock size={12} />
                      {currentMembership.is_expiring_soon
                        ? `Expiring in ${currentMembership.days_remaining}d`
                        : `${currentMembership.days_remaining} Days Remaining`}
                    </span>
                  )}
                  {currentMembership.status === 'frozen' && (
                    <span className="days-counter-pill days-frozen">
                      <Snowflake size={12} /> Frozen
                    </span>
                  )}
                  {currentMembership.status === 'upcoming' && (
                    <span className="days-counter-pill days-good">
                      <Calendar size={12} /> Starts {currentMembership.start_date}
                    </span>
                  )}
                  {currentMembership.status === 'expired' && (
                    <span className="days-counter-pill days-expired">
                      <Clock size={12} /> Expired
                    </span>
                  )}
                  {currentMembership.status === 'cancelled' && (
                    <span className="days-counter-pill days-expired">
                      <Ban size={12} /> Cancelled
                    </span>
                  )}
                </div>
              </div>

              <div className="membership-grid-cols">
                <div className="membership-col-item">
                  <span className="membership-col-label">Validity Period</span>
                  <span className="membership-col-value">
                    {currentMembership.start_date} → {currentMembership.end_date}
                  </span>
                </div>
                <div className="membership-col-item">
                  <span className="membership-col-label">Agreed Fee</span>
                  <span className="membership-col-value">
                    ₹{Number(currentMembership.agreed_price).toLocaleString('en-IN')}
                  </span>
                </div>
                <div className="membership-col-item">
                  <span className="membership-col-label">Status</span>
                  <span className="membership-col-value" style={{ textTransform: 'capitalize' }}>
                    {currentMembership.status}
                  </span>
                </div>
              </div>

              {currentMembership.status === 'frozen' && (
                <div className="membership-reason-note frozen-note">
                  <Snowflake size={14} />
                  <span>
                    Frozen since {currentMembership.frozen_at}
                    {currentMembership.freeze_reason ? `: "${currentMembership.freeze_reason}"` : ''}
                  </span>
                </div>
              )}

              {currentMembership.status === 'cancelled' && currentMembership.cancellation_reason && (
                <div className="membership-reason-note cancelled-note">
                  <Ban size={14} />
                  <span>Cancellation reason: "{currentMembership.cancellation_reason}"</span>
                </div>
              )}

              {canManage && (
                <div className="membership-actions-row">
                  {currentMembership.status === 'frozen' ? (
                    <button
                      type="button"
                      className="button primary small"
                      disabled={unfreezeBusy}
                      onClick={() => handleUnfreeze(currentMembership)}
                    >
                      {unfreezeBusy && <LoaderCircle size={13} className="spin" />}
                      <Power size={13} /> Unfreeze & Extend
                    </button>
                  ) : (
                    <>
                      <button
                        type="button"
                        className="button primary small"
                        onClick={() => setRenewModal(currentMembership)}
                      >
                        <RotateCcw size={13} /> 1-Click Renew
                      </button>

                      {currentMembership.status === 'active' && (
                        <button
                          type="button"
                          className="button secondary small"
                          onClick={() => setFreezeModal(currentMembership)}
                        >
                          <Snowflake size={13} /> Freeze
                        </button>
                      )}

                      {['active', 'upcoming', 'frozen'].includes(currentMembership.status) && (
                        <button
                          type="button"
                          className="button secondary small"
                          onClick={() => setCancelModal(currentMembership)}
                        >
                          <Ban size={13} /> Cancel
                        </button>
                      )}
                    </>
                  )}
                </div>
              )}
            </div>
          ) : (
            <div className="membership-empty-box">
              <CreditCard size={26} style={{ color: 'var(--gold-light)' }} />
              <p>No membership plan currently assigned to this member.</p>
              {canManage && (
                <button
                  type="button"
                  className="button primary small"
                  onClick={() => setAssignModal(true)}
                >
                  <Plus size={13} /> Assign Membership Plan
                </button>
              )}
            </div>
          )}

          {/* Past Membership History */}
          {historyMemberships.length > 0 && (
            <div style={{ marginTop: 14 }}>
              <span className="card-micro-label">Membership History ({historyMemberships.length})</span>
              <table className="membership-history-table">
                <thead>
                  <tr>
                    <th>Plan</th>
                    <th>Validity</th>
                    <th>Agreed Fee</th>
                    <th>Status</th>
                  </tr>
                </thead>
                <tbody>
                  {historyMemberships.map((h) => (
                    <tr key={h.id}>
                      <td><strong>{h.plan_name_snapshot}</strong></td>
                      <td>{h.start_date} to {h.end_date}</td>
                      <td>₹{Number(h.agreed_price).toLocaleString('en-IN')}</td>
                      <td style={{ textTransform: 'capitalize' }}>{h.status}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Assigned Personal Trainer Section */}
        <div className="membership-section-container">
          <div className="membership-section-top">
            <span className="membership-section-title">
              <Dumbbell size={14} /> Personal Trainer
            </span>
            {canManage && (
              <button
                type="button"
                className="button secondary small"
                onClick={() => setShowTrainerSelect(!showTrainerSelect)}
              >
                <UserCheck size={13} /> {current.assigned_trainer_id ? 'Change Trainer' : 'Assign Trainer'}
              </button>
            )}
          </div>

          {showTrainerSelect ? (
            <div style={{ background: 'rgba(0,0,0,0.2)', padding: '0.85rem', borderRadius: 8, marginTop: 8 }}>
              <div style={{ display: 'flex', gap: '0.5rem', alignItems: 'center' }}>
                <select
                  style={{
                    flex: 1,
                    height: 38,
                    borderRadius: 6,
                    background: '#1c201c',
                    color: '#f0ede4',
                    border: '1px solid #3c4239',
                    padding: '0 0.75rem',
                    colorScheme: 'dark',
                  }}
                  value={selectedTrainerId ?? ''}
                  onChange={(e) => setSelectedTrainerId(e.target.value ? Number(e.target.value) : null)}
                  disabled={loadingTrainers || assigningTrainer}
                >
                  <option value="" style={{ background: '#1c201c', color: '#94a3b8' }}>
                    No trainer assigned (Floor training)
                  </option>
                  {trainers.map((t) => (
                    <option key={t.user_id} value={t.user_id} style={{ background: '#1c201c', color: '#f0ede4' }}>
                      {t.full_name} ({t.assigned_trainees_count} active trainees)
                    </option>
                  ))}
                </select>
                <button
                  type="button"
                  className="button primary small"
                  disabled={assigningTrainer}
                  onClick={() => handleAssignTrainer(selectedTrainerId)}
                >
                  {assigningTrainer ? <LoaderCircle size={13} className="spin" /> : <Check size={13} />}
                  <span>Save</span>
                </button>
                <button
                  type="button"
                  className="button secondary small"
                  onClick={() => setShowTrainerSelect(false)}
                >
                  Cancel
                </button>
              </div>
            </div>
          ) : (
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '0.5rem 0' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '0.65rem' }}>
                <div
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: '50%',
                    background: current.assigned_trainer_name ? 'rgba(129, 140, 248, 0.15)' : 'rgba(255, 255, 255, 0.05)',
                    color: current.assigned_trainer_name ? '#818cf8' : '#94a3b8',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    fontWeight: 700,
                    fontSize: '0.8rem',
                  }}
                >
                  {current.assigned_trainer_name ? current.assigned_trainer_name[0] : '—'}
                </div>
                <div>
                  <strong style={{ color: current.assigned_trainer_name ? '#f8fafc' : '#94a3b8', display: 'block', fontSize: '0.9rem' }}>
                    {current.assigned_trainer_name || 'No Dedicated Personal Trainer'}
                  </strong>
                  <span style={{ fontSize: '0.76rem', color: '#64748b' }}>
                    {current.assigned_trainer_name ? 'Assigned certified coach' : 'General gym floor training'}
                  </span>
                </div>
              </div>
              {canManage && current.assigned_trainer_id && (
                <button
                  type="button"
                  className="button secondary small"
                  style={{ color: '#ef4444', borderColor: 'rgba(239, 68, 68, 0.3)' }}
                  onClick={() => handleAssignTrainer(null)}
                  disabled={assigningTrainer}
                  title="Unassign personal trainer"
                >
                  <UserMinus size={13} />
                  <span>Unassign</span>
                </button>
              )}
            </div>
          )}
        </div>

        {/* Payments & Official Receipts Section */}
        <div className="membership-section-container">
          <div className="membership-section-top">
            <span className="membership-section-title">
              <Receipt size={14} /> Fee Payments & Invoices ({payments.length})
            </span>
            {canManage && (
              <button
                type="button"
                className="button secondary small"
                onClick={() => setRecordPaymentModal(true)}
              >
                <Plus size={13} /> Record Payment
              </button>
            )}
          </div>

          {loadingPayments ? (
            <div className="loading-state" style={{ minHeight: 70 }}>
              <LoaderCircle size={14} className="spin" /> Checking receipts…
            </div>
          ) : payments.length > 0 ? (
            <table className="membership-history-table">
              <thead>
                <tr>
                  <th>Receipt #</th>
                  <th>Date</th>
                  <th>Plan / Purpose</th>
                  <th>Mode</th>
                  <th style={{ textAlign: 'right' }}>Paid (₹)</th>
                  <th style={{ textAlign: 'right' }}>Due (₹)</th>
                  <th>Status</th>
                  <th style={{ textAlign: 'right' }}>Receipt</th>
                </tr>
              </thead>
              <tbody>
                {payments.map((p) => (
                  <tr key={p.id}>
                    <td>
                      <span className="member-code-tag">{p.receipt_number}</span>
                    </td>
                    <td>{p.payment_date}</td>
                    <td>{p.plan_name || 'Gym Fee'}</td>
                    <td>
                      <span style={{ textTransform: 'uppercase', fontSize: 10, fontWeight: 600, color: 'var(--gold-light)' }}>
                        {p.payment_method}
                      </span>
                    </td>
                    <td style={{ textAlign: 'right', fontWeight: 600, color: '#86efac' }}>
                      ₹{Number(p.amount_paid).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                    </td>
                    <td style={{ textAlign: 'right', color: Number(p.balance_due) > 0 ? '#fbbf24' : 'var(--muted)' }}>
                      ₹{Number(p.balance_due).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                    </td>
                    <td>
                      <span
                        className={`status ${p.payment_status === 'paid' ? 'status-active' : 'status-inactive'}`}
                        style={{ fontSize: 9, padding: '3px 7px', borderColor: p.payment_status === 'partial' ? '#fbbf2444' : undefined, color: p.payment_status === 'partial' ? '#fbbf24' : undefined }}
                      >
                        <span />
                        {p.payment_status}
                      </span>
                    </td>
                    <td style={{ textAlign: 'right' }}>
                      <button
                        type="button"
                        className="button secondary small"
                        style={{ padding: '3px 7px', minHeight: 26, fontSize: 10 }}
                        onClick={() => setViewReceiptId(p.id)}
                      >
                        <Receipt size={12} /> Receipt
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          ) : (
            <div className="membership-empty-box" style={{ padding: '16px 20px' }}>
              <Receipt size={22} style={{ color: 'var(--gold-light)' }} />
              <p style={{ fontSize: 11 }}>No payment receipts recorded yet for this member.</p>
              {canManage && (
                <button
                  type="button"
                  className="button primary small"
                  onClick={() => setRecordPaymentModal(true)}
                >
                  <Plus size={13} /> Record Fee Payment
                </button>
              )}
            </div>
          )}
        </div>

        {/* Workout Attendance & Consistency Section */}
        <div className="membership-section-container">
          <div className="membership-section-top">
            <span className="membership-section-title">
              <Clock size={14} /> Workout Attendance & Consistency
            </span>
            <button
              type="button"
              className="button secondary small"
              onClick={() => setPassModalOpen(true)}
            >
              <QrCode size={13} /> Digital ID Pass
            </button>
          </div>

          {loadingAttendance ? (
            <div className="loading-state" style={{ minHeight: 70 }}>
              <LoaderCircle size={14} className="spin" /> Checking workout attendance…
            </div>
          ) : attendanceStats ? (
            <>
              <div className="membership-grid-cols" style={{ marginBottom: 12 }}>
                <div className="membership-col-item">
                  <span className="membership-col-label">Visits This Month</span>
                  <span className="membership-col-value" style={{ color: '#86efac', fontWeight: 700 }}>
                    {attendanceStats.visits_this_month} sessions
                  </span>
                </div>
                <div className="membership-col-item">
                  <span className="membership-col-label">Current Streak</span>
                  <span className="membership-col-value" style={{ color: 'var(--gold-light)', display: 'flex', alignItems: 'center', gap: 4 }}>
                    <Flame size={14} style={{ color: '#f59e0b' }} /> {attendanceStats.current_streak_days}-day streak
                  </span>
                </div>
                <div className="membership-col-item">
                  <span className="membership-col-label">Avg Session Time</span>
                  <span className="membership-col-value" style={{ color: '#7dd3fc' }}>
                    {attendanceStats.avg_duration_minutes} mins
                  </span>
                </div>
                <div className="membership-col-item">
                  <span className="membership-col-label">Lifetime Visits</span>
                  <span className="membership-col-value">
                    {attendanceStats.total_visits_lifetime} visits
                  </span>
                </div>
              </div>

              {Array.isArray(attendanceStats.recent_history) && attendanceStats.recent_history.length > 0 && (
                <div style={{ marginTop: 10 }}>
                  <span className="card-micro-label">Recent Workout Sessions</span>
                  <table className="membership-history-table">
                    <thead>
                      <tr>
                        <th>Date & Time</th>
                        <th>Duration</th>
                        <th>Punch Source</th>
                        <th>Status</th>
                      </tr>
                    </thead>
                    <tbody>
                      {attendanceStats.recent_history.slice(0, 5).map((rec) => (
                        <tr key={rec.id}>
                          <td>
                            {new Date(rec.check_in_time).toLocaleDateString()} ·{' '}
                            {new Date(rec.check_in_time).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                          </td>
                          <td style={{ fontWeight: 600 }}>
                            {rec.duration_minutes ? (
                              <span style={{ color: '#86efac' }}>{rec.duration_minutes}m</span>
                            ) : (
                              <span style={{ color: 'var(--gold-light)' }}>Active inside</span>
                            )}
                          </td>
                          <td>
                            <span style={{ textTransform: 'capitalize', fontSize: 10, color: 'var(--muted)' }}>
                              {rec.punch_source.replace('_', ' ')}
                            </span>
                          </td>
                          <td>
                            <span
                              className={`status ${rec.status === 'inside' ? 'status-active' : 'status-inactive'}`}
                              style={{ fontSize: 9, padding: '2px 6px' }}
                            >
                              <span />
                              {rec.status}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </>
          ) : (
            <div className="membership-empty-box" style={{ padding: '16px 20px' }}>
              <Clock size={22} style={{ color: 'var(--gold-light)' }} />
              <p style={{ fontSize: 11 }}>No workout attendance recorded yet.</p>
            </div>
          )}
        </div>

        {/* 2-Column Info Cards */}
        <div className="member-card-grid">
          <div className="member-info-card">
            <span className="card-micro-label">Identity & Timeline</span>
            <div className="card-key-val">
              <span>Joining date</span>
              <strong>{current.joining_date}</strong>
            </div>
            <div className="card-key-val">
              <span>Date of birth</span>
              <strong>{current.date_of_birth || 'Not recorded'}</strong>
            </div>
            <div className="card-key-val">
              <span>Gender</span>
              <strong>{current.gender ? current.gender.toUpperCase() : 'Not specified'}</strong>
            </div>
          </div>

          <div className="member-info-card">
            <span className="card-micro-label">Emergency Contact</span>
            <div className="card-key-val">
              <span>Contact person</span>
              <strong>{current.emergency_contact_name || 'Not provided'}</strong>
            </div>
            <div className="card-key-val">
              <span>Emergency phone</span>
              <strong>{current.emergency_contact_phone || '—'}</strong>
            </div>
            <div className="card-key-val">
              <span>Account access</span>
              <strong>
                {current.user_id ? (
                  <span className="account-linked-label">
                    <UserCheck size={13} /> Linked User #{current.user_id}
                  </span>
                ) : (
                  <span className="account-unlinked-label">
                    <UserMinus size={13} /> Walk-in (No online login)
                  </span>
                )}
              </strong>
            </div>
          </div>
        </div>

        {/* Address and Notes Side by Side */}
        <div className="member-card-grid">
          <div className="member-info-card">
            <span className="card-micro-label">Residential Address</span>
            <p className="card-text-body">{current.address || 'No address provided.'}</p>
          </div>
          <div className="member-info-card">
            <span className="card-micro-label">Fitness & Medical notes</span>
            <p className="card-text-body">{current.notes || 'Focus on strength training'}</p>
          </div>
        </div>

        {/* Account Linking & Quick Status */}
        {canManage && (
          <div className="member-management-panel">
            <div className="management-block">
              <span className="card-micro-label">App & Online Access</span>
              {current.user_id ? (
                <div className="account-row-flex">
                  <p className="subtle">Member is connected to web/mobile account #{current.user_id}.</p>
                  <button
                    type="button"
                    className="button secondary small"
                    disabled={linkBusy}
                    onClick={handleUnlinkAccount}
                  >
                    <Unlink size={13} /> Unlink account
                  </button>
                </div>
              ) : showLinkForm ? (
                <form onSubmit={handleLinkAccount} className="account-link-inline-form">
                  <input
                    type="email"
                    required
                    placeholder="User account email"
                    value={linkEmail}
                    onChange={(e) => setLinkEmail(e.target.value)}
                    disabled={linkBusy}
                  />
                  <button className="button primary small" disabled={linkBusy}>
                    {linkBusy ? '...' : 'Link'}
                  </button>
                  <button
                    type="button"
                    className="button secondary small"
                    disabled={linkBusy}
                    onClick={() => setShowLinkForm(false)}
                  >
                    Cancel
                  </button>
                </form>
              ) : (
                <div className="account-row-flex">
                  <p className="subtle">Member was registered without an online account.</p>
                  <button
                    type="button"
                    className="button secondary small"
                    onClick={() => setShowLinkForm(true)}
                  >
                    <LinkIcon size={13} /> Link to user account
                  </button>
                </div>
              )}
            </div>

            <div className="management-block status-change-block">
              <span className="card-micro-label">Quick status actions:</span>
              <div className="status-action-pills">
                {current.status !== 'active' && (
                  <button
                    type="button"
                    className="status-chip chip-active"
                    disabled={statusBusy}
                    onClick={() => handleStatusChange('active')}
                  >
                    <UserCheck size={13} /> Set Active
                  </button>
                )}
                {current.status !== 'inactive' && (
                  <button
                    type="button"
                    className="status-chip chip-inactive"
                    disabled={statusBusy}
                    onClick={() => handleStatusChange('inactive')}
                  >
                    <Power size={13} /> Deactivate
                  </button>
                )}
                {current.status !== 'blocked' && (
                  <button
                    type="button"
                    className="status-chip chip-blocked"
                    disabled={statusBusy}
                    onClick={() => handleStatusChange('blocked')}
                  >
                    <UserX size={13} /> Block
                  </button>
                )}
              </div>
            </div>
          </div>
        )}
      </div>

      <div className="dialog-actions">
        {canManage && (
          <button
            type="button"
            className="button primary"
            onClick={() => {
              onClose()
              onEdit()
            }}
          >
            <Pencil size={15} /> Edit profile
          </button>
        )}
        <button type="button" className="button secondary" onClick={onClose}>
          Close
        </button>
      </div>
    </Dialog>

    {assignModal && (
      <AssignMembershipModal
        gymId={gymId}
        member={current}
        onClose={() => setAssignModal(false)}
        onSuccess={(created) => {
          setMemberships((prev) => [created, ...prev])
          setMessage({ text: `Plan "${created.plan_name_snapshot}" assigned successfully.`, success: true })
        }}
      />
    )}

    {renewModal && (
      <RenewMembershipModal
        gymId={gymId}
        member={current}
        previousMembership={renewModal}
        onClose={() => setRenewModal(null)}
        onSuccess={(renewed) => {
          setMemberships((prev) => [renewed, ...prev])
          setMessage({ text: `Membership renewed successfully as "${renewed.plan_name_snapshot}".`, success: true })
        }}
      />
    )}

    {freezeModal && (
      <FreezeMembershipModal
        gymId={gymId}
        membership={freezeModal}
        onClose={() => setFreezeModal(null)}
        onSuccess={(frozen) => {
          setMemberships((prev) => prev.map((item) => (item.id === frozen.id ? frozen : item)))
          setMessage({ text: 'Membership frozen. Validity countdown is paused.', success: true })
        }}
      />
    )}

    {cancelModal && (
      <CancelMembershipModal
        gymId={gymId}
        membership={cancelModal}
        onClose={() => setCancelModal(null)}
        onSuccess={(cancelled) => {
          setMemberships((prev) => prev.map((item) => (item.id === cancelled.id ? cancelled : item)))
          setMessage({ text: 'Membership cancelled.', success: true })
        }}
      />
    )}

    {recordPaymentModal && (
      <RecordPaymentModal
        gymId={gymId}
        prefilledMemberId={current.id}
        prefilledMembershipId={currentMembership?.id}
        onClose={() => setRecordPaymentModal(false)}
        onSuccess={(created) => {
          setPaymentRevision((v) => v + 1)
          setMessage({ text: `Payment of ₹${created.amount_paid} recorded. Receipt #${created.receipt_number} generated!`, success: true })
          setViewReceiptId(created.id)
        }}
      />
    )}

    {viewReceiptId && (
      <ReceiptModal
        gymId={gymId}
        paymentId={viewReceiptId}
        onClose={() => setViewReceiptId(null)}
      />
    )}

    {passModalOpen && (
      <DigitalPassModal
        gymId={gymId}
        memberId={current.id}
        onClose={() => setPassModalOpen(false)}
      />
    )}
  </>
  )
}

function GymMembers({ membership }: { membership: Membership }) {
  const { gym, role } = membership
  const canManage = role === 'owner' || role === 'staff'

  const [result, setResult] = useState<MemberList | null>(null)
  const [draftQuery, setDraftQuery] = useState('')
  const [query, setQuery] = useState('')
  const [status, setStatus] = useState<string>('all')
  const [page, setPage] = useState(0)
  const [revision, setRevision] = useState(0)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  const [editor, setEditor] = useState<{ member: Member | null } | null>(null)
  const [inspecting, setInspecting] = useState<Member | null>(null)

  useEffect(() => {
    let alive = true
    setLoading(true)
    setError('')

    const params = new URLSearchParams({
      offset: String(page * PAGE_SIZE),
      limit: String(PAGE_SIZE),
      q: query,
    })
    if (status === 'expiring_soon') {
      params.set('expiring_in_days', '7')
    } else if (status !== 'all') {
      params.set('status', status)
    }

    api
      .request<MemberList>(`/gyms/${gym.id}/members?${params}`)
      .then((data) => {
        if (!alive) return
        if (page > 0 && data.items.length === 0) {
          setPage((p) => p - 1)
          return
        }
        setResult(data)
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
  }, [gym.id, query, status, page, revision])

  const stats = result?.stats || { total: 0, active: 0, inactive: 0, blocked: 0 }

  return (
    <>
      <PageTitle
        eyebrow="MEMBER MANAGEMENT"
        title="Every member, every story."
        description={`${gym.name} · Directory of registered athletes, personal details and access status.`}
        action={
          canManage && (
            <button
              className="button primary"
              onClick={() => {
                setSuccess('')
                setEditor({ member: null })
              }}
            >
              <Plus size={17} /> Register member
            </button>
          )
        }
      />

      <div className="stat-grid member-stat-grid" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))' }}>
        <div className="stat-card">
          <div className="stat-top">
            <span>TOTAL MEMBERS</span>
            <Users size={18} />
          </div>
          <strong>{stats.total}</strong>
          <span className="stat-caption">Registered in directory</span>
        </div>
        <div className="stat-card">
          <div className="stat-top">
            <span>ACTIVE MEMBERS</span>
            <UserCheck size={18} />
          </div>
          <strong className="stat-active-num">{stats.active}</strong>
          <span className="stat-caption">Eligible for check-in</span>
        </div>
        <div
          className="stat-card"
          style={{ cursor: 'pointer', borderColor: status === 'expiring_soon' ? '#fbbf24' : undefined }}
          onClick={() => {
            setPage(0)
            setStatus(status === 'expiring_soon' ? 'all' : 'expiring_soon')
          }}
          title="Click to filter members expiring in 7 days"
        >
          <div className="stat-top">
            <span>EXPIRING (7 DAYS)</span>
            <Clock size={18} style={{ color: '#fbbf24' }} />
          </div>
          <strong className="stat-expiring-num">{stats.expiring_soon ?? 0}</strong>
          <span className="stat-caption">
            {status === 'expiring_soon' ? 'Filter applied · Click to reset' : 'Due for renewal follow-up'}
          </span>
        </div>
        <div className="stat-card">
          <div className="stat-top">
            <span>INACTIVE</span>
            <UserMinus size={18} />
          </div>
          <strong>{stats.inactive}</strong>
          <span className="stat-caption">Paused or left gym</span>
        </div>
        <div className="stat-card">
          <div className="stat-top">
            <span>BLOCKED</span>
            <UserX size={18} />
          </div>
          <strong className="stat-blocked-num">{stats.blocked}</strong>
          <span className="stat-caption">Restricted from entry</span>
        </div>
      </div>

      {!canManage && (
        <p className="notice-inline">
          <LockKeyhole size={16} /> You can search and view member profiles with trainer access.
        </p>
      )}

      {success && <Alert success>{success}</Alert>}

      <div className="list-toolbar plan-toolbar">
        <h2>
          Member Directory
          {result && !loading && !error && (
            <span className="count-pill">{result.total}</span>
          )}
        </h2>

        <div className="plan-filters">
          <form
            className="search-field"
            onSubmit={(e) => {
              e.preventDefault()
              setPage(0)
              setQuery(draftQuery.trim())
            }}
          >
            <Search size={17} />
            <input
              aria-label="Search members"
              value={draftQuery}
              maxLength={100}
              onChange={(e) => setDraftQuery(e.target.value)}
              placeholder="Find by name, phone, code…"
            />
            <button type="submit" className="icon-button" aria-label="Submit search">
              <ArrowRight size={16} />
            </button>
          </form>

          <select
            aria-label="Filter members by status"
            value={status}
            onChange={(e) => {
              setPage(0)
              setStatus(e.target.value)
            }}
          >
            <option value="all">All statuses</option>
            <option value="active">Active only</option>
            <option value="expiring_soon">Expiring in 7 days</option>
            <option value="inactive">Inactive only</option>
            <option value="blocked">Blocked only</option>
          </select>
        </div>
      </div>

      {loading ? (
        <Spinner label="Loading member directory…" />
      ) : error ? (
        <>
          <Alert>{error}</Alert>
          <button className="button secondary" onClick={() => setRevision((v) => v + 1)}>
            Try again
          </button>
        </>
      ) : !result?.items.length ? (
        <section className="panel">
          <EmptyState
            title={
              query || status !== 'all'
                ? 'No matching members found.'
                : 'Your member directory is empty.'
            }
            action={
              query || status !== 'all' ? (
                <button
                  className="button secondary"
                  onClick={() => {
                    setDraftQuery('')
                    setQuery('')
                    setStatus('all')
                    setPage(0)
                  }}
                >
                  Clear search & filters
                </button>
              ) : canManage ? (
                <button
                  className="button primary"
                  onClick={() => setEditor({ member: null })}
                >
                  <Plus size={16} /> Register your first member
                </button>
              ) : undefined
            }
          >
            {query || status !== 'all'
              ? 'Try adjusting your search keywords or status filter.'
              : 'Register your gym members with their personal details, phone number, and photo.'}
          </EmptyState>
        </section>
      ) : (
        <>
          <section className="panel members-table-panel">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Member</th>
                  <th>ID Code</th>
                  <th>Phone</th>
                  <th>Joined</th>
                  <th>Account</th>
                  <th>Status</th>
                  <th className="table-actions-col">Actions</th>
                </tr>
              </thead>
              <tbody>
                {result.items.map((m) => (
                  <tr
                    key={m.id}
                    className="member-row"
                    onClick={() => setInspecting(m)}
                    role="button"
                    tabIndex={0}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') setInspecting(m)
                    }}
                  >
                    <td>
                      <div className="member-name-cell">
                        <MemberAvatar name={m.full_name} photoUrl={m.photo_url} size={36} />
                        <div>
                          <strong className="member-cell-name">{m.full_name}</strong>
                          {m.email && <small className="member-cell-email">{m.email}</small>}
                        </div>
                      </div>
                    </td>
                    <td>
                      <span className="member-code-tag">{m.member_code}</span>
                    </td>
                    <td>{m.phone}</td>
                    <td>{m.joining_date}</td>
                    <td>
                      {m.user_id ? (
                        <span className="tag-linked" title={`Linked to user #${m.user_id}`}>
                          <UserCheck size={13} /> App account
                        </span>
                      ) : (
                        <span className="tag-walkin" title="No app login account linked">
                          Walk-in
                        </span>
                      )}
                    </td>
                    <td>
                      <Status value={m.status} />
                    </td>
                    <td
                      className="table-actions-col"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <button
                        type="button"
                        className="button secondary small"
                        onClick={() => setInspecting(m)}
                        aria-label={`View details for ${m.full_name}`}
                      >
                        <Eye size={13} /> View
                      </button>
                      {canManage && (
                        <button
                          type="button"
                          className="icon-button"
                          onClick={() => {
                            setSuccess('')
                            setEditor({ member: m })
                          }}
                          aria-label={`Edit ${m.full_name}`}
                        >
                          <Pencil size={14} />
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </section>

          <div className="table-footer plan-pagination">
            <span>
              Showing {page * PAGE_SIZE + 1}–{page * PAGE_SIZE + result.items.length} of{' '}
              {result.total} members
            </span>
            <div>
              <button
                className="icon-button"
                aria-label="Previous members page"
                disabled={page === 0}
                onClick={() => setPage((p) => p - 1)}
              >
                <ArrowLeft size={17} />
              </button>
              <button
                className="icon-button"
                aria-label="Next members page"
                disabled={(page + 1) * PAGE_SIZE >= result.total}
                onClick={() => setPage((p) => p + 1)}
              >
                <ArrowRight size={17} />
              </button>
            </div>
          </div>
        </>
      )}

      {editor && (
        <MemberEditor
          gymId={gym.id}
          member={editor.member}
          onClose={() => setEditor(null)}
          onSaved={(saved) => {
            setSuccess(
              editor.member
                ? `${saved.full_name} updated successfully.`
                : `${saved.full_name} registered successfully with ID ${saved.member_code}.`
            )
            setEditor(null)
            setRevision((v) => v + 1)
          }}
        />
      )}

      {inspecting && (
        <MemberDetailsModal
          gymId={gym.id}
          member={inspecting}
          canManage={canManage}
          onClose={() => setInspecting(null)}
          onEdit={() => setEditor({ member: inspecting })}
          onRefresh={(updated) => {
            setInspecting(updated)
            setRevision((v) => v + 1)
          }}
        />
      )}
    </>
  )
}

export default function Members() {
  const { selected, loading, error, reload } = useClubs()
  if (loading) return <Spinner label="Loading workspace…" />
  if (error) {
    return (
      <>
        <Alert>{error}</Alert>
        <button className="button secondary" onClick={() => void reload()}>
          Try again
        </button>
      </>
    )
  }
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
          Member directories are managed per gym. No gym is currently selected for this account.
        </EmptyState>
      </section>
    )
  }
  if (selected.gym.status !== 'active') {
    return (
      <section className="panel access-notice">
        <LockKeyhole size={30} />
        <h2>This gym is {selected.gym.status}.</h2>
        <p className="muted">Member operations are unavailable while gym access is restricted.</p>
        <Link to="/clubs" className="button secondary">
          Switch club
        </Link>
      </section>
    )
  }

  return <GymMembers key={`${selected.gym.id}:${selected.role}`} membership={selected} />
}

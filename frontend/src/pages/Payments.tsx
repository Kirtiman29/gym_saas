import { usePaymentRequest } from '../lib/paymentRequest'
import { businessDate } from '../lib/time'
import {
  AlertCircle,
  AlertTriangle,
  ArrowRight,
  Calendar,
  Check,
  CheckCircle2,
  Clock,
  CreditCard,
  DollarSign,
  Eye,
  FileText,
  Filter,
  IndianRupee,
  LoaderCircle,
  LockKeyhole,
  Pencil,
  Phone,
  Plus,
  Printer,
  Receipt,
  Search,
  ShieldCheck,
  Sparkles,
  UserCheck,
  Users,
  Wallet,
  X,
} from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner, Status } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type {
  DueItem,
  DueList,
  FinancialSummary,
  Member,
  MemberList,
  MemberMembership,
  Membership,
  MembershipList,
  Payment,
  PaymentCollectDue,
  PaymentCreate,
  PaymentList,
  PaymentMethod,
  PaymentStatus,
  ReceiptDetail,
} from '../lib/types'

const PAGE_SIZE = 15

export function ReceiptModal({
  gymId,
  paymentId,
  onClose,
}: {
  gymId: number
  paymentId: number
  onClose: () => void
}) {
  const [detail, setDetail] = useState<ReceiptDetail | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let alive = true
    setLoading(true)
    api
      .request<ReceiptDetail>(`/gyms/${gymId}/payments/${paymentId}/receipt`)
      .then((data) => {
        if (alive) setDetail(data)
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
  }, [gymId, paymentId])

  function handlePrint() {
    window.print()
  }

  return (
    <Dialog title="Official Receipt" className="dialog-wide receipt-dialog" onClose={onClose}>
      <div className="dialog-scrollable">
        {loading ? (
          <div className="loading-state" style={{ minHeight: 250 }}>
            <LoaderCircle size={20} className="spin" /> Loading official receipt…
          </div>
        ) : error ? (
          <Alert>{error}</Alert>
        ) : detail ? (
          <div className="receipt-paper" id="printable-receipt">
            {/* Receipt Header */}
            <div className="receipt-header">
              <div className="receipt-brand-box">
                <div className="receipt-monogram">A</div>
                <div>
                  <span className="receipt-club-name">{detail.gym.name}</span>
                  <p className="receipt-club-address">{detail.gym.address || 'Club Facility'}</p>
                  <p className="receipt-club-contact">
                    {detail.gym.phone && <span>Tel: {detail.gym.phone}</span>}
                    {detail.gym.email && <span> · {detail.gym.email}</span>}
                  </p>
                </div>
              </div>
              <div className="receipt-title-box">
                <span className="receipt-badge">FEE RECEIPT</span>
                <strong className="receipt-no">{detail.payment.receipt_number}</strong>
                <span className="receipt-date">Date: {detail.payment.payment_date}</span>
              </div>
            </div>

            <div className="receipt-divider" />

            {/* Member & Plan Info Grid */}
            <div className="receipt-meta-grid">
              <div className="receipt-meta-col">
                <span className="receipt-col-title">BILLED TO MEMBER</span>
                <strong className="receipt-member-name">{detail.member.full_name}</strong>
                <span className="receipt-meta-line">Member ID: <strong>{detail.member.member_code}</strong></span>
                <span className="receipt-meta-line">Phone: {detail.member.phone}</span>
                {detail.member.email && <span className="receipt-meta-line">Email: {detail.member.email}</span>}
              </div>

              <div className="receipt-meta-col">
                <span className="receipt-col-title">MEMBERSHIP & VALIDITY</span>
                <strong className="receipt-plan-name">{detail.membership_plan_name || 'Gym Services / Miscellaneous'}</strong>
                {detail.validity_period && (
                  <span className="receipt-meta-line">
                    Validity: <strong>{detail.validity_period}</strong>
                  </span>
                )}
                <span className="receipt-meta-line">
                  Payment Mode: <strong style={{ textTransform: 'uppercase' }}>{detail.payment.payment_method}</strong>
                </span>
                {detail.payment.transaction_reference && (
                  <span className="receipt-meta-line">Ref / UTR: {detail.payment.transaction_reference}</span>
                )}
              </div>
            </div>

            {/* Receipt Statement Table */}
            <table className="receipt-table">
              <thead>
                <tr>
                  <th>Description</th>
                  <th style={{ textAlign: 'right' }}>Agreed Fee</th>
                  <th style={{ textAlign: 'right' }}>Amount Paid</th>
                  <th style={{ textAlign: 'right' }}>Balance Due</th>
                </tr>
              </thead>
              <tbody>
                <tr>
                  <td>
                    <strong>{detail.membership_plan_name || 'Gym Fee Settlement'}</strong>
                    {detail.payment.notes && <small style={{ display: 'block', color: 'var(--muted)' }}>{detail.payment.notes}</small>}
                  </td>
                  <td style={{ textAlign: 'right' }}>₹{Number(detail.payment.total_amount).toLocaleString('en-IN', { minimumFractionDigits: 2 })}</td>
                  <td style={{ textAlign: 'right', fontWeight: 700, color: '#86efac' }}>
                    ₹{Number(detail.payment.amount_paid).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                  </td>
                  <td style={{ textAlign: 'right', color: Number(detail.payment.balance_due) > 0 ? '#fbbf24' : 'var(--muted)' }}>
                    ₹{Number(detail.payment.balance_due).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                  </td>
                </tr>
              </tbody>
            </table>

            {/* Totals Summary */}
            <div className="receipt-totals-section">
              <div className="receipt-payment-status-pill">
                Status: <strong style={{ textTransform: 'uppercase' }}>{detail.payment.payment_status}</strong>
              </div>
              <div className="receipt-totals-card">
                <div className="receipt-total-row">
                  <span>Total Agreed Fee</span>
                  <strong>₹{Number(detail.payment.total_amount).toLocaleString('en-IN', { minimumFractionDigits: 2 })}</strong>
                </div>
                <div className="receipt-total-row highlight-paid">
                  <span>Total Amount Paid</span>
                  <strong>₹{Number(detail.payment.amount_paid).toLocaleString('en-IN', { minimumFractionDigits: 2 })}</strong>
                </div>
                <div className="receipt-total-row">
                  <span>Outstanding Balance</span>
                  <strong style={{ color: Number(detail.payment.balance_due) > 0 ? '#fbbf24' : 'inherit' }}>
                    ₹{Number(detail.payment.balance_due).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                  </strong>
                </div>
              </div>
            </div>

            {/* Footer Notice */}
            <div className="receipt-footer">
              <p>
                Authorized Signature / Cashier: <strong>{detail.collector_name || 'Gym Management'}</strong>
              </p>
              <small>Thank you for choosing {detail.gym.name}. Official digital receipt powered by Aurum Club.</small>
            </div>
          </div>
        ) : null}
      </div>

      <div className="dialog-actions">
        {detail && (
          <button type="button" className="button primary" onClick={handlePrint}>
            <Printer size={15} /> Print / Save PDF
          </button>
        )}
        <button type="button" className="button secondary" onClick={onClose}>
          Close
        </button>
      </div>
    </Dialog>
  )
}

export function RecordPaymentModal({
  gymId,
  prefilledMemberId,
  prefilledMembershipId,
  onClose,
  onSuccess,
}: {
  gymId: number
  prefilledMemberId?: number | null
  prefilledMembershipId?: number | null
  onClose: () => void
  onSuccess: (created: Payment) => void
}) {
  const paymentRequest = usePaymentRequest()
  const [members, setMembers] = useState<Member[]>([])
  const [loadingMembers, setLoadingMembers] = useState(true)
  const [selectedMemberId, setSelectedMemberId] = useState<number | ''>(prefilledMemberId || '')

  const [memberships, setMemberships] = useState<MemberMembership[]>([])
  const [loadingMemberships, setLoadingMemberships] = useState(false)
  const [selectedMembershipId, setSelectedMembershipId] = useState<number | ''>(prefilledMembershipId || '')

  const [amountPaid, setAmountPaid] = useState('')
  const [totalAmount, setTotalAmount] = useState('')
  const [paymentMethod, setPaymentMethod] = useState<PaymentMethod>('cash')
  const [reference, setReference] = useState('')
  const [customReceipt, setCustomReceipt] = useState('')
  const [paymentDate, setPaymentDate] = useState(businessDate())
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  // Load gym members
  useEffect(() => {
    let alive = true
    api
      .request<MemberList>(`/gyms/${gymId}/members?limit=100`)
      .then((data) => {
        if (!alive) return
        setMembers(data.items)
        if (!selectedMemberId && data.items.length > 0) {
          setSelectedMemberId(data.items[0].id)
        }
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
  }, [gymId, selectedMemberId])

  // Load member's active/upcoming memberships when selectedMemberId changes
  useEffect(() => {
    if (!selectedMemberId) {
      setMemberships([])
      return
    }
    let alive = true
    setLoadingMemberships(true)
    api
      .request<MembershipList>(`/gyms/${gymId}/memberships?member_id=${selectedMemberId}&limit=50`)
      .then((data) => {
        if (!alive) return
        setMemberships(data.items)
        if (prefilledMembershipId) {
          const match = data.items.find((m) => m.id === prefilledMembershipId)
          if (match) {
            setSelectedMembershipId(match.id)
            setAmountPaid(match.agreed_price)
            setTotalAmount(match.agreed_price)
          }
        } else if (data.items.length > 0) {
          const first = data.items[0]
          setSelectedMembershipId(first.id)
          setAmountPaid(first.agreed_price)
          setTotalAmount(first.agreed_price)
        }
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingMemberships(false)
      })
    return () => {
      alive = false
    }
  }, [gymId, selectedMemberId, prefilledMembershipId])

  function handleMembershipChange(mId: number | '') {
    setSelectedMembershipId(mId)
    if (mId) {
      const match = memberships.find((m) => m.id === mId)
      if (match) {
        setAmountPaid(match.agreed_price)
        setTotalAmount(match.agreed_price)
      }
    }
  }

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!selectedMemberId || !amountPaid) return
    setBusy(true)
    setError('')
    try {
      const created = await api.request<Payment>(`/gyms/${gymId}/payments`, paymentRequest({
          member_id: Number(selectedMemberId),
          membership_id: selectedMembershipId ? Number(selectedMembershipId) : undefined,
          amount_paid: Number(amountPaid),
          total_amount: totalAmount ? Number(totalAmount) : undefined,
          payment_method: paymentMethod,
          transaction_reference: reference.trim() || undefined,
          notes: notes.trim() || undefined,
          receipt_number: customReceipt.trim() || undefined,
          payment_date: paymentDate || undefined,
        }))
      onSuccess(created)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  const selectedMembership = memberships.find((m) => m.id === selectedMembershipId)

  return (
    <Dialog title="Record Fee Payment" className="dialog-wide" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}
          <p className="dialog-subtitle">
            Generate an official fee receipt, record transaction modes, and settle member dues.
          </p>

          <div className="form-section-card">
            <span className="form-section-title">Member & Linked Membership</span>
            <div className="form-grid">
              <div className="field">
                <label htmlFor="payment-member">Select Member</label>
                <select
                  id="payment-member"
                  value={selectedMemberId}
                  disabled={Boolean(prefilledMemberId) || loadingMembers}
                  onChange={(e) => setSelectedMemberId(Number(e.target.value))}
                >
                  {members.map((m) => (
                    <option key={m.id} value={m.id}>
                      {m.full_name} ({m.member_code})
                    </option>
                  ))}
                </select>
              </div>

              <div className="field">
                <label htmlFor="payment-membership">Linked Membership (Optional)</label>
                <select
                  id="payment-membership"
                  value={selectedMembershipId}
                  disabled={loadingMemberships}
                  onChange={(e) => handleMembershipChange(e.target.value ? Number(e.target.value) : '')}
                >
                  <option value="">Ad-hoc / Miscellaneous Fee</option>
                  {memberships.map((m) => (
                    <option key={m.id} value={m.id}>
                      {m.plan_name_snapshot} · ₹{m.agreed_price} ({m.start_date} to {m.end_date})
                    </option>
                  ))}
                </select>
              </div>
            </div>

            {selectedMembership && (
              <div className="plan-select-summary">
                <span>
                  Membership: <strong>{selectedMembership.plan_name_snapshot}</strong> ({selectedMembership.start_date} to {selectedMembership.end_date})
                </span>
                <span>
                  Agreed Fee: <strong>₹{selectedMembership.agreed_price}</strong>
                </span>
              </div>
            )}
          </div>

          <div className="form-section-card">
            <span className="form-section-title">Payment Settlement Details</span>
            <div className="form-grid">
              <Field
                label="Amount Paid Now (₹)"
                type="number"
                step="0.01"
                min="0"
                required
                placeholder="Enter amount collected"
                value={amountPaid}
                onChange={(e) => setAmountPaid(e.target.value)}
              />
              <Field
                label="Total Plan / Fee Amount (₹)"
                type="number"
                step="0.01"
                min="0"
                placeholder="Total agreed cost"
                value={totalAmount}
                onChange={(e) => setTotalAmount(e.target.value)}
              />
            </div>

            {totalAmount && amountPaid && Number(totalAmount) > Number(amountPaid) && (
              <div className="action-confirm-notice" style={{ marginBottom: 14 }}>
                <strong>Partial Payment:</strong> Remaining balance due of{' '}
                <strong>₹{(Number(totalAmount) - Number(amountPaid)).toFixed(2)}</strong> will be tracked under Outstanding Dues.
              </div>
            )}

            <div className="form-grid">
              <div className="field">
                <label htmlFor="payment-method">Payment Mode</label>
                <select
                  id="payment-method"
                  value={paymentMethod}
                  onChange={(e) => setPaymentMethod(e.target.value as PaymentMethod)}
                >
                  <option value="cash">Cash</option>
                  <option value="upi">UPI / QR Code (GPay, PhonePe, Paytm)</option>
                  <option value="card">Card (Debit / Credit)</option>
                  <option value="bank_transfer">Bank Transfer / Net Banking</option>
                  <option value="cheque">Cheque</option>
                  <option value="other">Other</option>
                </select>
              </div>

              <Field
                label="Transaction Ref / UTR / Auth Code · optional"
                placeholder="e.g. UPI Ref / UTR No"
                value={reference}
                onChange={(e) => setReference(e.target.value)}
              />
            </div>

            <div className="form-grid">
              <Field
                label="Payment Date"
                type="date"
                required
                value={paymentDate}
                onChange={(e) => setPaymentDate(e.target.value)}
              />
              <Field
                label="Custom Receipt No · optional"
                placeholder="Auto-generated (REC-0001) if empty"
                value={customReceipt}
                onChange={(e) => setCustomReceipt(e.target.value)}
              />
            </div>

            <div className="field">
              <label htmlFor="payment-notes">Notes / Remarks · optional</label>
              <textarea
                id="payment-notes"
                rows={1}
                placeholder="e.g. Advance paid, Festival discount"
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
          <button className="button primary" disabled={busy || !selectedMemberId || !amountPaid}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Processing…' : 'Record Payment & Generate Receipt'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function CollectDueModal({
  gymId,
  dueItem,
  onClose,
  onSuccess,
}: {
  gymId: number
  dueItem: DueItem
  onClose: () => void
  onSuccess: (created: Payment) => void
}) {
  const paymentRequest = usePaymentRequest()
  const [amount, setAmount] = useState(dueItem.balance_due)
  const [paymentMethod, setPaymentMethod] = useState<PaymentMethod>('cash')
  const [reference, setReference] = useState('')
  const [notes, setNotes] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (!amount || Number(amount) <= 0) return
    setBusy(true)
    setError('')
    try {
      const created = await api.request<Payment>(`/gyms/${gymId}/payments/collect-due`, paymentRequest({
          membership_id: dueItem.membership_id,
          amount_paid: Number(amount),
          payment_method: paymentMethod,
          transaction_reference: reference.trim() || undefined,
          notes: notes.trim() || undefined,
        }))
      onSuccess(created)
      onClose()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog title={`Collect Due · ${dueItem.member_name}`} className="dialog-wide" onClose={onClose}>
      <form onSubmit={handleSubmit} className="dialog-form-container">
        <div className="dialog-scrollable">
          {error && <Alert>{error}</Alert>}

          <div className="action-confirm-notice">
            Collecting outstanding balance for <strong>{dueItem.member_name}</strong> ({dueItem.member_code}) on plan <em>{dueItem.plan_name}</em>.
          </div>

          <div className="form-section-card">
            <span className="form-section-title">Due Settlement Summary</span>
            <div className="plan-select-summary">
              <span>Agreed Total Fee: <strong>₹{dueItem.agreed_price}</strong></span>
              <span>Paid So Far: <strong>₹{dueItem.total_paid}</strong></span>
              <span>Remaining Due: <strong style={{ color: '#fbbf24' }}>₹{dueItem.balance_due}</strong></span>
            </div>

            <div className="form-grid">
              <Field
                label="Amount Collecting Now (₹)"
                type="number"
                step="0.01"
                min="0.01"
                max={dueItem.balance_due}
                required
                value={amount}
                onChange={(e) => setAmount(e.target.value)}
              />
              <div className="field">
                <label htmlFor="collect-method">Payment Mode</label>
                <select
                  id="collect-method"
                  value={paymentMethod}
                  onChange={(e) => setPaymentMethod(e.target.value as PaymentMethod)}
                >
                  <option value="cash">Cash</option>
                  <option value="upi">UPI (GPay, PhonePe, Paytm)</option>
                  <option value="card">Card (Debit / Credit)</option>
                  <option value="bank_transfer">Bank Transfer</option>
                  <option value="cheque">Cheque</option>
                  <option value="other">Other</option>
                </select>
              </div>
            </div>

            <div className="form-grid">
              <Field
                label="Transaction Ref / UTR · optional"
                placeholder="e.g. UPI Reference / UTR Number"
                value={reference}
                onChange={(e) => setReference(e.target.value)}
              />
              <Field
                label="Settlement Remarks · optional"
                placeholder="e.g. Remaining balance cleared"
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
          <button className="button primary" disabled={busy || !amount}>
            {busy && <LoaderCircle size={15} className="spin" />}
            {busy ? 'Settling…' : 'Confirm Collection & Generate Receipt'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

function GymPayments({ membership }: { membership: Membership }) {
  const { gym, role } = membership
  const canManage = role === 'owner' || role === 'staff'

  const [tab, setTab] = useState<'transactions' | 'dues'>('transactions')
  const [summary, setSummary] = useState<FinancialSummary | null>(null)

  // Transactions list state
  const [result, setResult] = useState<PaymentList | null>(null)
  const [query, setQuery] = useState('')
  const [draftQuery, setDraftQuery] = useState('')
  const [methodFilter, setMethodFilter] = useState<string>('all')
  const [statusFilter, setStatusFilter] = useState<string>('all')
  const [page, setPage] = useState(0)
  const [revision, setRevision] = useState(0)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  // Dues list state
  const [duesList, setDuesList] = useState<DueList | null>(null)
  const [loadingDues, setLoadingDues] = useState(false)

  // Modals
  const [recordModal, setRecordModal] = useState(false)
  const [collectDueItem, setCollectDueItem] = useState<DueItem | null>(null)
  const [viewReceiptId, setViewReceiptId] = useState<number | null>(null)

  // Load Financial Summary
  useEffect(() => {
    let alive = true
    api
      .request<FinancialSummary>(`/gyms/${gym.id}/payments/analytics/summary`)
      .then((data) => {
        if (alive) setSummary(data)
      })
      .catch(() => {})
    return () => {
      alive = false
    }
  }, [gym.id, revision])

  // Load Transactions
  useEffect(() => {
    let alive = true
    setLoading(true)
    setError('')

    const params = new URLSearchParams({
      offset: String(page * PAGE_SIZE),
      limit: String(PAGE_SIZE),
      q: query,
    })
    if (methodFilter !== 'all') params.set('payment_method', methodFilter)
    if (statusFilter !== 'all') params.set('payment_status', statusFilter)

    api
      .request<PaymentList>(`/gyms/${gym.id}/payments?${params}`)
      .then((data) => {
        if (!alive) return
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
  }, [gym.id, query, methodFilter, statusFilter, page, revision])

  // Load Dues List
  useEffect(() => {
    let alive = true
    setLoadingDues(true)
    api
      .request<DueList>(`/gyms/${gym.id}/payments/dues/list`)
      .then((data) => {
        if (alive) setDuesList(data)
      })
      .catch(() => {})
      .finally(() => {
        if (alive) setLoadingDues(false)
      })
    return () => {
      alive = false
    }
  }, [gym.id, revision])

  return (
    <>
      <PageTitle
        eyebrow="FINANCIAL MANAGEMENT"
        title="Fees, Collections & Receipts."
        description={`${gym.name} · Track fee collections, outstanding member dues, and generate official branded receipts.`}
        action={
          canManage && (
            <button
              className="button primary"
              onClick={() => {
                setSuccess('')
                setRecordModal(true)
              }}
            >
              <Plus size={17} /> Record payment
            </button>
          )
        }
      />

      {/* Top 4 Financial Metric Cards */}
      <div className="stat-grid member-stat-grid" style={{ gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))' }}>
        <div className="stat-card">
          <div className="stat-top">
            <span>TODAY'S COLLECTION</span>
            <Calendar size={18} style={{ color: '#86efac' }} />
          </div>
          <strong className="stat-active-num">
            ₹{summary ? Number(summary.today_collection).toLocaleString('en-IN', { minimumFractionDigits: 2 }) : '0.00'}
          </strong>
          <span className="stat-caption">Collected today across all modes</span>
        </div>

        <div className="stat-card">
          <div className="stat-top">
            <span>THIS MONTH'S REVENUE</span>
            <Wallet size={18} style={{ color: 'var(--gold-light)' }} />
          </div>
          <strong style={{ color: 'var(--gold-light)' }}>
            ₹{summary ? Number(summary.this_month_collection).toLocaleString('en-IN', { minimumFractionDigits: 2 }) : '0.00'}
          </strong>
          <span className="stat-caption">Total month-to-date fees</span>
        </div>

        <div
          className="stat-card"
          style={{ cursor: 'pointer', borderColor: tab === 'dues' ? '#fbbf24' : undefined }}
          onClick={() => setTab('dues')}
          title="Click to switch to Pending Dues Tracker"
        >
          <div className="stat-top">
            <span>OUTSTANDING DUES</span>
            <Clock size={18} style={{ color: '#fbbf24' }} />
          </div>
          <strong className="stat-expiring-num">
            ₹{summary ? Number(summary.total_outstanding_dues).toLocaleString('en-IN', { minimumFractionDigits: 2 }) : '0.00'}
          </strong>
          <span className="stat-caption">
            {tab === 'dues' ? 'Viewing Dues Tracker' : 'Pending fee balance from members'}
          </span>
        </div>

        <div className="stat-card">
          <div className="stat-top">
            <span>ALL-TIME COLLECTED</span>
            <ShieldCheck size={18} />
          </div>
          <strong>
            ₹{summary ? Number(summary.total_collected).toLocaleString('en-IN', { minimumFractionDigits: 2 }) : '0.00'}
          </strong>
          <span className="stat-caption">Lifetime gym collections</span>
        </div>
      </div>

      {!canManage && (
        <p className="notice-inline">
          <LockKeyhole size={16} /> You have read-only view access to receipts with trainer permissions.
        </p>
      )}

      {success && <Alert success>{success}</Alert>}

      {/* Tabs Switcher: Transactions vs Dues Tracker */}
      <div className="payment-tab-nav">
        <button
          type="button"
          className={`payment-tab-btn ${tab === 'transactions' ? 'active' : ''}`}
          onClick={() => setTab('transactions')}
        >
          <Receipt size={16} /> All Transactions & Receipts
          {result && <span className="count-pill" style={{ marginLeft: 6 }}>{result.total}</span>}
        </button>
        <button
          type="button"
          className={`payment-tab-btn ${tab === 'dues' ? 'active' : ''}`}
          onClick={() => setTab('dues')}
        >
          <AlertCircle size={16} /> Outstanding Dues Tracker
          {duesList && duesList.total_members_count > 0 && (
            <span className="days-counter-pill days-warn" style={{ marginLeft: 6 }}>
              {duesList.total_members_count}
            </span>
          )}
        </button>
      </div>

      {tab === 'transactions' ? (
        <>
          {/* Transactions Toolbar & Filters */}
          <div className="list-toolbar plan-toolbar">
            <h2>Transactions</h2>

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
                  aria-label="Search payments"
                  value={draftQuery}
                  maxLength={100}
                  onChange={(e) => setDraftQuery(e.target.value)}
                  placeholder="Receipt #, member, ref…"
                />
                <button type="submit" className="icon-button" aria-label="Submit search">
                  <ArrowRight size={16} />
                </button>
              </form>

              <select
                aria-label="Filter by payment method"
                value={methodFilter}
                onChange={(e) => {
                  setPage(0)
                  setMethodFilter(e.target.value)
                }}
              >
                <option value="all">All payment modes</option>
                <option value="cash">Cash</option>
                <option value="upi">UPI</option>
                <option value="card">Card</option>
                <option value="bank_transfer">Bank Transfer</option>
                <option value="cheque">Cheque</option>
              </select>

              <select
                aria-label="Filter by payment status"
                value={statusFilter}
                onChange={(e) => {
                  setPage(0)
                  setStatusFilter(e.target.value)
                }}
              >
                <option value="all">All statuses</option>
                <option value="paid">Paid (Full)</option>
                <option value="partial">Partial</option>
              </select>
            </div>
          </div>

          {loading ? (
            <Spinner label="Loading fee payment records…" />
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
                  query || methodFilter !== 'all' || statusFilter !== 'all'
                    ? 'No matching payments found.'
                    : 'No payments recorded yet.'
                }
                action={
                  canManage ? (
                    <button className="button primary" onClick={() => setRecordModal(true)}>
                      <Plus size={16} /> Record first fee payment
                    </button>
                  ) : undefined
                }
              >
                {query || methodFilter !== 'all' || statusFilter !== 'all'
                  ? 'Try clearing your search terms or filters.'
                  : 'Record payments for membership plans and generate official digital receipts.'}
              </EmptyState>
            </section>
          ) : (
            <section className="panel members-table-panel">
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Receipt No</th>
                    <th>Member</th>
                    <th>Plan / Purpose</th>
                    <th>Date</th>
                    <th>Mode</th>
                    <th style={{ textAlign: 'right' }}>Paid (₹)</th>
                    <th style={{ textAlign: 'right' }}>Balance Due (₹)</th>
                    <th>Status</th>
                    <th className="table-actions-col">Receipt</th>
                  </tr>
                </thead>
                <tbody>
                  {result.items.map((p) => (
                    <tr key={p.id}>
                      <td>
                        <span className="member-code-tag">{p.receipt_number}</span>
                      </td>
                      <td>
                        <strong>{p.member_name || 'Member'}</strong>
                        {p.member_code && <small style={{ display: 'block', color: 'var(--muted)' }}>{p.member_code}</small>}
                      </td>
                      <td>{p.plan_name || 'Ad-hoc Fee'}</td>
                      <td>{p.payment_date}</td>
                      <td>
                        <span style={{ textTransform: 'uppercase', fontSize: 10, fontWeight: 600, color: 'var(--gold-light)' }}>
                          {p.payment_method}
                        </span>
                        {p.transaction_reference && (
                          <small style={{ display: 'block', color: 'var(--muted)' }}>{p.transaction_reference}</small>
                        )}
                      </td>
                      <td style={{ textAlign: 'right', fontWeight: 700, color: '#86efac' }}>
                        ₹{Number(p.amount_paid).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                      </td>
                      <td style={{ textAlign: 'right', color: Number(p.balance_due) > 0 ? '#fbbf24' : 'var(--muted)' }}>
                        ₹{Number(p.balance_due).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                      </td>
                      <td>
                        <span
                          className={`status ${
                            p.payment_status === 'paid' ? 'status-active' : 'status-inactive'
                          }`}
                          style={{ borderColor: p.payment_status === 'partial' ? '#fbbf2444' : undefined, color: p.payment_status === 'partial' ? '#fbbf24' : undefined }}
                        >
                          <span />
                          {p.payment_status}
                        </span>
                      </td>
                      <td className="table-actions-col">
                        <button
                          type="button"
                          className="button secondary small"
                          title="View Official Receipt"
                          onClick={() => setViewReceiptId(p.id)}
                        >
                          <Receipt size={13} /> Receipt
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>

              {result.total > PAGE_SIZE && (
                <div className="table-footer">
                  <span>
                    Showing {result.offset + 1}–{Math.min(result.offset + PAGE_SIZE, result.total)} of {result.total} records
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
                      disabled={(page + 1) * PAGE_SIZE >= result.total}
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
      ) : (
        /* Tab 2: Outstanding Dues Tracker */
        <section className="panel members-table-panel">
          <div style={{ padding: '16px 20px', borderBottom: '1px solid #30372d', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <div>
              <strong style={{ fontSize: 16 }}>Pending Balance Dues</strong>
              <p className="subtle" style={{ margin: '2px 0 0' }}>
                All members with an unpaid balance on their active or upcoming memberships.
              </p>
            </div>
            {duesList && (
              <span className="days-counter-pill days-warn" style={{ fontSize: 12 }}>
                Total Pending: ₹{Number(duesList.total_dues_amount).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
              </span>
            )}
          </div>

          {loadingDues ? (
            <Spinner label="Checking membership balance dues…" />
          ) : !duesList?.items.length ? (
            <EmptyState title="All clear! No pending dues.">
              Every active membership has been fully settled. Great job!
            </EmptyState>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Member</th>
                  <th>ID Code</th>
                  <th>Phone</th>
                  <th>Membership Plan</th>
                  <th style={{ textAlign: 'right' }}>Agreed Total</th>
                  <th style={{ textAlign: 'right' }}>Paid So Far</th>
                  <th style={{ textAlign: 'right' }}>Balance Due</th>
                  <th className="table-actions-col">Action</th>
                </tr>
              </thead>
              <tbody>
                {duesList.items.map((d) => (
                  <tr key={d.membership_id}>
                    <td>
                      <strong>{d.member_name}</strong>
                    </td>
                    <td>
                      <span className="member-code-tag">{d.member_code}</span>
                    </td>
                    <td>{d.phone}</td>
                    <td>
                      {d.plan_name}
                      <small style={{ display: 'block', color: 'var(--muted)' }}>{d.validity_period}</small>
                    </td>
                    <td style={{ textAlign: 'right' }}>₹{Number(d.agreed_price).toLocaleString('en-IN', { minimumFractionDigits: 2 })}</td>
                    <td style={{ textAlign: 'right', color: '#86efac' }}>
                      ₹{Number(d.total_paid).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                    </td>
                    <td style={{ textAlign: 'right', fontWeight: 700, color: '#fbbf24' }}>
                      ₹{Number(d.balance_due).toLocaleString('en-IN', { minimumFractionDigits: 2 })}
                    </td>
                    <td className="table-actions-col">
                      {canManage && (
                        <button
                          type="button"
                          className="button primary small"
                          onClick={() => setCollectDueItem(d)}
                        >
                          <IndianRupee size={13} /> Collect Due
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </section>
      )}

      {/* Record Payment Modal */}
      {recordModal && (
        <RecordPaymentModal
          gymId={gym.id}
          onClose={() => setRecordModal(false)}
          onSuccess={(created) => {
            setRevision((v) => v + 1)
            setSuccess(`Payment of ₹${created.amount_paid} recorded successfully. Receipt #${created.receipt_number} generated!`)
            setViewReceiptId(created.id)
          }}
        />
      )}

      {/* Collect Due Modal */}
      {collectDueItem && (
        <CollectDueModal
          gymId={gym.id}
          dueItem={collectDueItem}
          onClose={() => setCollectDueItem(null)}
          onSuccess={(created) => {
            setRevision((v) => v + 1)
            setSuccess(`Due of ₹${created.amount_paid} collected for ${created.member_name}. Receipt #${created.receipt_number} generated!`)
            setViewReceiptId(created.id)
          }}
        />
      )}

      {/* View Official Printable Receipt Modal */}
      {viewReceiptId && (
        <ReceiptModal
          gymId={gym.id}
          paymentId={viewReceiptId}
          onClose={() => setViewReceiptId(null)}
        />
      )}
    </>
  )
}

export default function Payments() {
  const { selected, loading } = useClubs()
  if (loading) return <Spinner label="Loading gym workspace…" />
  if (!selected) {
    return (
      <div className="empty-state">
        <h2>No club selected</h2>
        <p>Please select a club from the switcher to view payments & fees.</p>
        <Link to="/clubs" className="button primary">
          Go to My Clubs
        </Link>
      </div>
    )
  }
  return <GymPayments key={`${selected.gym.id}:${selected.role}`} membership={selected} />
}

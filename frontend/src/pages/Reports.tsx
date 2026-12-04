import {
  AlertTriangle,
  ArrowDownToLine,
  BarChart3,
  Calendar,
  CheckCircle2,
  Clock,
  CreditCard,
  Download,
  IndianRupee,
  Layers,
  MessageCircle,
  Phone,
  RefreshCw,
  TrendingUp,
  UserCheck,
  UserMinus,
  Users,
} from 'lucide-react'
import { useCallback, useEffect, useState } from 'react'
import { Link } from 'react-router'
import { Alert, PageTitle, Spinner } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, downloadReportCsv, errorMessage } from '../lib/api'
import type {
  AttendanceReport,
  DuesReport,
  FinancialReport,
  MembershipsReport,
} from '../lib/types'

type ReportTab = 'financial' | 'memberships' | 'attendance' | 'dues'
type DatePreset = 'this_month' | 'last_7_days' | 'last_month' | 'this_year' | 'custom'

function formatCurrency(val: string | number): string {
  const num = typeof val === 'string' ? parseFloat(val) : val
  if (isNaN(num)) return '₹0.00'
  return new Intl.NumberFormat('en-IN', {
    style: 'currency',
    currency: 'INR',
    maximumFractionDigits: 2,
  }).format(num)
}

function formatDate(dateStr: string): string {
  try {
    return new Date(dateStr).toLocaleDateString('en-IN', {
      day: 'numeric',
      month: 'short',
      year: 'numeric',
    })
  } catch {
    return dateStr
  }
}

function getPresetDates(preset: DatePreset): { start: string; end: string } {
  const now = new Date()
  const todayStr = now.toISOString().slice(0, 10)

  if (preset === 'last_7_days') {
    const d = new Date()
    d.setDate(d.getDate() - 6)
    return { start: d.toISOString().slice(0, 10), end: todayStr }
  }
  if (preset === 'last_month') {
    const start = new Date(now.getFullYear(), now.getMonth() - 1, 1)
    const end = new Date(now.getFullYear(), now.getMonth(), 0)
    return {
      start: start.toISOString().slice(0, 10),
      end: end.toISOString().slice(0, 10),
    }
  }
  if (preset === 'this_year') {
    const start = new Date(now.getFullYear(), 0, 1)
    return {
      start: start.toISOString().slice(0, 10),
      end: todayStr,
    }
  }
  // Default: this_month
  const start = new Date(now.getFullYear(), now.getMonth(), 1)
  return {
    start: start.toISOString().slice(0, 10),
    end: todayStr,
  }
}

export default function Reports() {
  const { selected, loading } = useClubs()
  if (loading) return <Spinner label="Loading reports workspace…" />
  if (!selected) {
    return (
      <div className="empty-card">
        <p className="muted">Please select a club to view reports and analytics.</p>
        <Link to="/clubs" className="button secondary" style={{ marginTop: '0.75rem' }}>
          View my clubs
        </Link>
      </div>
    )
  }
  return <ReportsContent key={`${selected.gym.id}:${selected.role}`} membership={selected} />
}

function ReportsContent({ membership }: { membership: import('../lib/types').Membership }) {
  const gym = membership.gym
  const canAccess = membership.role === 'owner' || membership.role === 'staff'

  const [activeTab, setActiveTab] = useState<ReportTab>('financial')
  const [datePreset, setDatePreset] = useState<DatePreset>('this_month')
  const [startDate, setStartDate] = useState<string>(() => getPresetDates('this_month').start)
  const [endDate, setEndDate] = useState<string>(() => getPresetDates('this_month').end)

  // Report state
  const [financialData, setFinancialData] = useState<FinancialReport | null>(null)
  const [membershipsData, setMembershipsData] = useState<MembershipsReport | null>(null)
  const [attendanceData, setAttendanceData] = useState<AttendanceReport | null>(null)
  const [duesData, setDuesData] = useState<DuesReport | null>(null)

  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [exporting, setExporting] = useState(false)
  const [error, setError] = useState('')
  const [notification, setNotification] = useState<string | null>(null)

  const fetchReports = useCallback(
    async (isManual = false) => {
      if (!gym) return
      if (isManual) setRefreshing(true)
      else setLoading(true)
      setError('')

      const query = `start_date=${startDate}&end_date=${endDate}`

      try {
        if (activeTab === 'financial') {
          const res = await api.request<FinancialReport>(`/gyms/${gym.id}/reports/financial?${query}`)
          setFinancialData(res)
        } else if (activeTab === 'memberships') {
          const res = await api.request<MembershipsReport>(`/gyms/${gym.id}/reports/memberships?${query}`)
          setMembershipsData(res)
        } else if (activeTab === 'attendance') {
          const res = await api.request<AttendanceReport>(`/gyms/${gym.id}/reports/attendance?${query}`)
          setAttendanceData(res)
        } else if (activeTab === 'dues') {
          const res = await api.request<DuesReport>(`/gyms/${gym.id}/reports/dues`)
          setDuesData(res)
        }
      } catch (err) {
        setError(errorMessage(err))
      } finally {
        setLoading(false)
        setRefreshing(false)
      }
    },
    [gym, activeTab, startDate, endDate]
  )

  useEffect(() => {
    fetchReports()
  }, [fetchReports])

  const handlePresetChange = (preset: DatePreset) => {
    setDatePreset(preset)
    if (preset !== 'custom') {
      const { start, end } = getPresetDates(preset)
      setStartDate(start)
      setEndDate(end)
    }
  }

  const handleExportCsv = async () => {
    if (!gym) return
    setExporting(true)
    try {
      await downloadReportCsv(gym.id, activeTab, startDate, endDate)
      setNotification(`Downloaded ${activeTab.toUpperCase()} report CSV successfully.`)
      setTimeout(() => setNotification(null), 4000)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setExporting(false)
    }
  }

  if (!gym) {
    return (
      <div className="empty-card">
        <p className="muted">Please select a club to view reports and analytics.</p>
      </div>
    )
  }

  if (!canAccess) {
    return (
      <div className="empty-card">
        <h3>Access Restricted</h3>
        <p className="muted">Reports and analytics are reserved for club management and owners.</p>
      </div>
    )
  }

  return (
    <div className="reports-page">
      <style>{`
        .reports-page {
          scrollbar-width: none !important;
        }
        .reports-page *::-webkit-scrollbar {
          display: none !important;
        }
        .report-controls-bar {
          display: flex;
          flex-wrap: wrap;
          align-items: center;
          justify-content: space-between;
          gap: 1rem;
          background: rgba(23, 26, 24, 0.7);
          border: 1px solid rgba(255, 255, 255, 0.07);
          border-radius: 12px;
          padding: 0.85rem 1.15rem;
          margin-bottom: 1.5rem;
          backdrop-filter: blur(12px);
        }
        .date-preset-group {
          display: flex;
          align-items: center;
          gap: 0.35rem;
          background: rgba(0, 0, 0, 0.25);
          padding: 4px;
          border-radius: 8px;
          border: 1px solid rgba(255, 255, 255, 0.05);
        }
        .date-preset-btn {
          border: none;
          background: transparent;
          color: #94a3b8;
          font-size: 0.82rem;
          font-weight: 500;
          padding: 6px 12px;
          border-radius: 6px;
          cursor: pointer;
          transition: all 0.15s ease;
        }
        .date-preset-btn:hover {
          color: #f8fafc;
          background: rgba(255, 255, 255, 0.04);
        }
        .date-preset-btn.active {
          color: #d4af37;
          background: rgba(212, 175, 55, 0.12);
          font-weight: 600;
        }
        .custom-date-inputs {
          display: flex;
          align-items: center;
          gap: 0.5rem;
          color: #94a3b8;
          font-size: 0.82rem;
        }
        .custom-date-inputs input[type="date"] {
          background: #1c201c;
          border: 1px solid #3c4239;
          color: #f0ede4;
          padding: 5px 10px;
          border-radius: 6px;
          font-size: 0.82rem;
          color-scheme: dark;
        }
        .report-nav-tabs {
          display: flex;
          gap: 0.5rem;
          border-bottom: 1px solid rgba(255, 255, 255, 0.08);
          margin-bottom: 1.5rem;
          overflow-x: auto;
          scrollbar-width: none;
        }
        .report-tab-btn {
          display: flex;
          align-items: center;
          gap: 0.5rem;
          padding: 0.75rem 1.25rem;
          background: transparent;
          border: none;
          border-bottom: 2px solid transparent;
          color: #94a3b8;
          font-size: 0.9rem;
          font-weight: 500;
          cursor: pointer;
          transition: all 0.15s ease;
          white-space: nowrap;
        }
        .report-tab-btn:hover {
          color: #f8fafc;
        }
        .report-tab-btn.active {
          color: #d4af37;
          border-bottom-color: #d4af37;
          font-weight: 600;
        }
        .report-kpi-grid {
          display: grid;
          grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
          gap: 1rem;
          margin-bottom: 1.5rem;
        }
        .report-kpi-card {
          background: rgba(32, 36, 33, 0.6);
          border: 1px solid rgba(255, 255, 255, 0.06);
          border-radius: 12px;
          padding: 1.25rem;
          display: flex;
          align-items: center;
          gap: 1rem;
          transition: transform 0.15s ease, border-color 0.15s ease;
        }
        .report-kpi-card:hover {
          border-color: rgba(212, 175, 55, 0.25);
          transform: translateY(-1px);
        }
        .report-kpi-icon {
          width: 46px;
          height: 46px;
          border-radius: 10px;
          display: flex;
          align-items: center;
          justify-content: center;
          flex-shrink: 0;
        }
        .report-kpi-info h4 {
          margin: 0;
          font-size: 0.78rem;
          text-transform: uppercase;
          color: #94a3b8;
          letter-spacing: 0.05em;
          font-weight: 600;
        }
        .report-kpi-info .val {
          margin: 4px 0 0 0;
          font-size: 1.45rem;
          font-weight: 700;
          color: #f8fafc;
        }
        .report-kpi-info .sub {
          margin: 2px 0 0 0;
          font-size: 0.76rem;
          color: #64748b;
        }
        .report-card-container {
          background: rgba(32, 36, 33, 0.6);
          border: 1px solid rgba(255, 255, 255, 0.06);
          border-radius: 12px;
          padding: 1.5rem;
          margin-bottom: 1.5rem;
        }
        .report-card-title {
          font-size: 0.95rem;
          font-weight: 600;
          color: #f8fafc;
          margin: 0 0 1rem 0;
          display: flex;
          align-items: center;
          gap: 0.5rem;
        }
        .report-table-wrapper {
          overflow-x: auto;
          scrollbar-width: none;
        }
        .report-table {
          width: 100%;
          border-collapse: collapse;
          font-size: 0.86rem;
          text-align: left;
        }
        .report-table th {
          padding: 0.75rem 0.9rem;
          background: rgba(0, 0, 0, 0.25);
          color: #94a3b8;
          font-size: 0.74rem;
          font-weight: 600;
          text-transform: uppercase;
          border-bottom: 1px solid rgba(255, 255, 255, 0.08);
        }
        .report-table td {
          padding: 0.75rem 0.9rem;
          border-bottom: 1px solid rgba(255, 255, 255, 0.04);
          color: #cbd5e1;
        }
        .report-table tr:hover td {
          background: rgba(255, 255, 255, 0.02);
        }
        .bar-chart-container {
          display: flex;
          align-items: flex-end;
          gap: 6px;
          height: 160px;
          padding-top: 20px;
          overflow-x: auto;
          scrollbar-width: none;
        }
        .bar-column {
          flex: 1;
          min-width: 28px;
          display: flex;
          flex-direction: column;
          align-items: center;
          height: 100%;
          justify-content: flex-end;
        }
        .bar-pill {
          width: 100%;
          max-width: 24px;
          border-radius: 4px 4px 0 0;
          background: linear-gradient(180deg, #d4af37 0%, rgba(212, 175, 55, 0.4) 100%);
          transition: height 0.3s ease;
          position: relative;
        }
        .bar-pill:hover {
          filter: brightness(1.2);
        }
        .bar-label {
          margin-top: 6px;
          font-size: 0.7rem;
          color: #94a3b8;
          white-space: nowrap;
        }
      `}</style>

      <PageTitle
        eyebrow="BUSINESS INTELLIGENCE & AUDIT"
        title="Reports & Analytics"
        description={`Audit financial health, membership retention, floor occupancy peak hours, and dues collections for ${gym.name}.`}
        action={
          <div style={{ display: 'flex', gap: '0.5rem', alignItems: 'center' }}>
            <button
              className="button secondary icon"
              onClick={() => fetchReports(true)}
              disabled={refreshing}
              title="Refresh Analytics"
              type="button"
            >
              <RefreshCw size={15} className={refreshing ? 'spin' : ''} />
            </button>
            <button
              className="button primary"
              onClick={handleExportCsv}
              disabled={exporting}
              title="Download clean CSV for spreadsheet/accounting"
              type="button"
            >
              {exporting ? <Spinner /> : <ArrowDownToLine size={16} />}
              <span>Export CSV</span>
            </button>
          </div>
        }
      />

      {error && (
        <div style={{ marginBottom: '1.25rem' }}>
          <Alert>{error}</Alert>
        </div>
      )}

      {notification && (
        <div style={{ marginBottom: '1.25rem' }}>
          <Alert success>{notification}</Alert>
        </div>
      )}

      {/* Date Range Selector Bar */}
      <div className="report-controls-bar">
        <div style={{ display: 'flex', alignItems: 'center', gap: '0.85rem', flexWrap: 'wrap' }}>
          <span style={{ fontSize: '0.82rem', color: '#94a3b8', display: 'flex', alignItems: 'center', gap: '0.35rem' }}>
            <Calendar size={14} />
            <span>Timeframe:</span>
          </span>
          <div className="date-preset-group">
            <button
              type="button"
              className={`date-preset-btn ${datePreset === 'this_month' ? 'active' : ''}`}
              onClick={() => handlePresetChange('this_month')}
            >
              This Month
            </button>
            <button
              type="button"
              className={`date-preset-btn ${datePreset === 'last_7_days' ? 'active' : ''}`}
              onClick={() => handlePresetChange('last_7_days')}
            >
              Last 7 Days
            </button>
            <button
              type="button"
              className={`date-preset-btn ${datePreset === 'last_month' ? 'active' : ''}`}
              onClick={() => handlePresetChange('last_month')}
            >
              Last Month
            </button>
            <button
              type="button"
              className={`date-preset-btn ${datePreset === 'this_year' ? 'active' : ''}`}
              onClick={() => handlePresetChange('this_year')}
            >
              This Year
            </button>
            <button
              type="button"
              className={`date-preset-btn ${datePreset === 'custom' ? 'active' : ''}`}
              onClick={() => handlePresetChange('custom')}
            >
              Custom
            </button>
          </div>
        </div>

        {datePreset === 'custom' && (
          <div className="custom-date-inputs">
            <span>From:</span>
            <input
              type="date"
              value={startDate}
              onChange={(e) => setStartDate(e.target.value)}
            />
            <span>To:</span>
            <input
              type="date"
              value={endDate}
              onChange={(e) => setEndDate(e.target.value)}
            />
          </div>
        )}
      </div>

      {/* Tabs Switcher */}
      <div className="report-nav-tabs">
        <button
          type="button"
          className={`report-tab-btn ${activeTab === 'financial' ? 'active' : ''}`}
          onClick={() => setActiveTab('financial')}
        >
          <IndianRupee size={16} />
          <span>Financial & Revenue</span>
        </button>
        <button
          type="button"
          className={`report-tab-btn ${activeTab === 'memberships' ? 'active' : ''}`}
          onClick={() => setActiveTab('memberships')}
        >
          <Users size={16} />
          <span>Memberships & Growth</span>
        </button>
        <button
          type="button"
          className={`report-tab-btn ${activeTab === 'attendance' ? 'active' : ''}`}
          onClick={() => setActiveTab('attendance')}
        >
          <Clock size={16} />
          <span>Attendance & Peak Hours</span>
        </button>
        <button
          type="button"
          className={`report-tab-btn ${activeTab === 'dues' ? 'active' : ''}`}
          onClick={() => setActiveTab('dues')}
        >
          <AlertTriangle size={16} />
          <span>Outstanding Dues</span>
        </button>
      </div>

      {/* Content Rendering based on Active Tab */}
      {loading ? (
        <div style={{ textAlign: 'center', padding: '4rem 2rem' }}>
          <Spinner />
          <p className="muted" style={{ marginTop: '0.75rem', fontSize: '0.88rem' }}>
            Compiling analytical reports…
          </p>
        </div>
      ) : activeTab === 'financial' && financialData ? (
        <div>
          {/* Top 4 KPI Cards */}
          <div className="report-kpi-grid">
            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(52, 211, 153, 0.12)', color: '#34d399' }}
              >
                <TrendingUp size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Total Fees Collected</h4>
                <div className="val">{formatCurrency(financialData.total_collected)}</div>
                <div className="sub">{financialData.total_transactions} Transactions in range</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(212, 175, 55, 0.12)', color: '#d4af37' }}
              >
                <CreditCard size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Avg Transaction Value</h4>
                <div className="val">{formatCurrency(financialData.average_transaction_value)}</div>
                <div className="sub">Per receipt average</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(245, 158, 11, 0.12)', color: '#f59e0b' }}
              >
                <AlertTriangle size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Total Uncollected Dues</h4>
                <div className="val" style={{ color: '#f59e0b' }}>
                  {formatCurrency(financialData.total_outstanding_dues)}
                </div>
                <div className="sub">{financialData.defaulters_count} Members with dues</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(129, 140, 248, 0.12)', color: '#818cf8' }}
              >
                <BarChart3 size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Transactions Count</h4>
                <div className="val">{financialData.total_transactions}</div>
                <div className="sub">Receipts generated</div>
              </div>
            </div>
          </div>

          {/* Payment Method Split & Daily Revenue */}
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: '1.25rem', marginBottom: '1.5rem' }}>
            {/* Payment Method Breakdown */}
            <div className="report-card-container">
              <h3 className="report-card-title">
                <CreditCard size={18} style={{ color: '#d4af37' }} />
                <span>Payment Method Split</span>
              </h3>

              <div style={{ display: 'flex', flexDirection: 'column', gap: '0.85rem' }}>
                {financialData.by_payment_method.map((m) => (
                  <div key={m.method}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.84rem', marginBottom: '4px' }}>
                      <span style={{ color: '#f8fafc', fontWeight: 500 }}>{m.label}</span>
                      <span style={{ color: '#94a3b8' }}>
                        {formatCurrency(m.amount)} ({m.percentage}%)
                      </span>
                    </div>
                    <div style={{ height: '6px', background: 'rgba(255, 255, 255, 0.06)', borderRadius: '3px', overflow: 'hidden' }}>
                      <div
                        style={{
                          height: '100%',
                          width: `${Math.min(100, m.percentage)}%`,
                          background: m.method === 'upi' ? '#818cf8' : m.method === 'cash' ? '#34d399' : '#d4af37',
                          borderRadius: '3px',
                        }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* Daily Collections Visual Trend */}
            <div className="report-card-container">
              <h3 className="report-card-title">
                <TrendingUp size={18} style={{ color: '#34d399' }} />
                <span>Daily Collection Trend</span>
              </h3>

              {financialData.daily_collections.length === 0 ? (
                <p className="muted" style={{ fontSize: '0.84rem', margin: '2rem 0', textAlign: 'center' }}>
                  No payment collections recorded in this date range.
                </p>
              ) : (
                <div>
                  <div className="bar-chart-container">
                    {financialData.daily_collections.map((d) => {
                      const maxVal = Math.max(...financialData.daily_collections.map((x) => parseFloat(x.amount)), 1)
                      const pct = Math.max(10, Math.round((parseFloat(d.amount) / maxVal) * 100))
                      return (
                        <div key={d.date} className="bar-column" title={`${formatDate(d.date)}: ${formatCurrency(d.amount)} (${d.count} txs)`}>
                          <div className="bar-pill" style={{ height: `${pct}%` }} />
                          <span className="bar-label">{d.date.slice(8)}</span>
                        </div>
                      )
                    })}
                  </div>
                  <div style={{ textAlign: 'center', marginTop: '0.5rem', fontSize: '0.74rem', color: '#64748b' }}>
                    Days of selected timeframe (Hover for collection amounts)
                  </div>
                </div>
              )}
            </div>
          </div>

          {/* Recent Transactions in Timeframe */}
          <div className="report-card-container">
            <h3 className="report-card-title">
              <Layers size={18} style={{ color: '#d4af37' }} />
              <span>Payments Ledger ({financialData.recent_transactions.length} Records)</span>
            </h3>

            {financialData.recent_transactions.length === 0 ? (
              <p className="muted" style={{ fontSize: '0.84rem', margin: '1rem 0' }}>
                No transactions recorded in the selected period.
              </p>
            ) : (
              <div className="report-table-wrapper">
                <table className="report-table">
                  <thead>
                    <tr>
                      <th>RECEIPT #</th>
                      <th>DATE</th>
                      <th>MEMBER</th>
                      <th>AMOUNT PAID</th>
                      <th>BALANCE DUE</th>
                      <th>METHOD</th>
                      <th>STATUS</th>
                    </tr>
                  </thead>
                  <tbody>
                    {financialData.recent_transactions.map((tx) => (
                      <tr key={tx.id}>
                        <td>
                          <span style={{ color: '#d4af37', fontWeight: 600, fontFamily: 'monospace' }}>
                            {tx.receipt_number}
                          </span>
                        </td>
                        <td>{formatDate(tx.payment_date)}</td>
                        <td>
                          <strong style={{ color: '#f8fafc', display: 'block' }}>{tx.member_name}</strong>
                          <span style={{ fontSize: '0.76rem', color: '#94a3b8' }}>{tx.member_code}</span>
                        </td>
                        <td style={{ color: '#34d399', fontWeight: 600 }}>{formatCurrency(tx.amount_paid)}</td>
                        <td>
                          {parseFloat(tx.balance_due) > 0 ? (
                            <span style={{ color: '#f59e0b', fontWeight: 600 }}>{formatCurrency(tx.balance_due)}</span>
                          ) : (
                            <span style={{ color: '#64748b' }}>Cleared</span>
                          )}
                        </td>
                        <td>
                          <span style={{ textTransform: 'uppercase', fontSize: '0.74rem', color: '#cbd5e1' }}>
                            {tx.payment_method}
                          </span>
                        </td>
                        <td>
                          <span
                            style={{
                              display: 'inline-block',
                              padding: '2px 8px',
                              borderRadius: '4px',
                              fontSize: '0.72rem',
                              fontWeight: 600,
                              textTransform: 'uppercase',
                              background: tx.payment_status === 'paid' ? 'rgba(52, 211, 153, 0.15)' : 'rgba(245, 158, 11, 0.15)',
                              color: tx.payment_status === 'paid' ? '#34d399' : '#f59e0b',
                            }}
                          >
                            {tx.payment_status}
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      ) : activeTab === 'memberships' && membershipsData ? (
        <div>
          {/* Top 4 KPI Cards */}
          <div className="report-kpi-grid">
            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(52, 211, 153, 0.12)', color: '#34d399' }}
              >
                <UserCheck size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Active Memberships</h4>
                <div className="val">{membershipsData.active_members}</div>
                <div className="sub">Out of {membershipsData.total_members} total roster</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(129, 140, 248, 0.12)', color: '#818cf8' }}
              >
                <Users size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>New Registrations</h4>
                <div className="val">{membershipsData.new_registrations}</div>
                <div className="sub">Joined in selected timeframe</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(245, 158, 11, 0.12)', color: '#f59e0b' }}
              >
                <Clock size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Expiring In 7 Days</h4>
                <div className="val" style={{ color: '#f59e0b' }}>
                  {membershipsData.expiring_in_7_days}
                </div>
                <div className="sub">Requires immediate renewal</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(239, 68, 68, 0.12)', color: '#ef4444' }}
              >
                <UserMinus size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Expired Memberships</h4>
                <div className="val" style={{ color: '#ef4444' }}>
                  {membershipsData.expired_count}
                </div>
                <div className="sub">Churned / Pending renewal</div>
              </div>
            </div>
          </div>

          {/* Plan Distribution Breakdown */}
          <div className="report-card-container">
            <h3 className="report-card-title">
              <Layers size={18} style={{ color: '#d4af37' }} />
              <span>Membership Plans Popularity & Revenue</span>
            </h3>

            {membershipsData.plan_distribution.length === 0 ? (
              <p className="muted" style={{ fontSize: '0.84rem' }}>No plans assigned yet.</p>
            ) : (
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: '1rem' }}>
                {membershipsData.plan_distribution.map((p) => (
                  <div
                    key={p.plan_name}
                    style={{
                      background: 'rgba(0, 0, 0, 0.25)',
                      padding: '1rem',
                      borderRadius: '8px',
                      border: '1px solid rgba(255, 255, 255, 0.05)',
                    }}
                  >
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '6px' }}>
                      <strong style={{ color: '#f8fafc', fontSize: '0.92rem' }}>{p.plan_name}</strong>
                      <span style={{ color: '#34d399', fontWeight: 600, fontSize: '0.82rem' }}>
                        {p.active_count} Active
                      </span>
                    </div>
                    <div style={{ fontSize: '0.8rem', color: '#94a3b8', display: 'flex', justifyContent: 'space-between' }}>
                      <span>Total Enrolled: {p.total_assigned}</span>
                      <span style={{ color: '#d4af37' }}>{formatCurrency(p.revenue_generated)}</span>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* Retention Radar: Expiring Members */}
          <div className="report-card-container">
            <h3 className="report-card-title">
              <Clock size={18} style={{ color: '#f59e0b' }} />
              <span>Upcoming Expirations Radar ({membershipsData.expiring_members.length} Members)</span>
            </h3>

            {membershipsData.expiring_members.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '1.5rem', color: '#94a3b8' }}>
                <CheckCircle2 size={24} style={{ color: '#34d399', marginBottom: '0.35rem' }} />
                <p style={{ margin: 0, fontSize: '0.88rem' }}>No memberships expiring soon in this period.</p>
              </div>
            ) : (
              <div className="report-table-wrapper">
                <table className="report-table">
                  <thead>
                    <tr>
                      <th>MEMBER</th>
                      <th>PLAN</th>
                      <th>EXPIRY DATE</th>
                      <th>DAYS LEFT</th>
                      <th style={{ textAlign: 'right' }}>RENEWAL ACTION</th>
                    </tr>
                  </thead>
                  <tbody>
                    {membershipsData.expiring_members.map((em) => (
                      <tr key={em.member_id}>
                        <td>
                          <strong style={{ color: '#f8fafc', display: 'block' }}>{em.member_name}</strong>
                          <span style={{ fontSize: '0.76rem', color: '#94a3b8' }}>
                            {em.member_code} · {em.phone}
                          </span>
                        </td>
                        <td style={{ color: '#d4af37', fontWeight: 500 }}>{em.plan_name}</td>
                        <td>{formatDate(em.end_date)}</td>
                        <td>
                          <span
                            style={{
                              display: 'inline-block',
                              padding: '2px 8px',
                              borderRadius: '4px',
                              fontSize: '0.74rem',
                              fontWeight: 600,
                              background: em.days_remaining <= 3 ? 'rgba(239, 68, 68, 0.15)' : 'rgba(245, 158, 11, 0.15)',
                              color: em.days_remaining <= 3 ? '#f87171' : '#f59e0b',
                            }}
                          >
                            {em.days_remaining === 0 ? 'Expires Today' : `${em.days_remaining} Days Left`}
                          </span>
                        </td>
                        <td style={{ textAlign: 'right' }}>
                          <div style={{ display: 'flex', gap: '0.4rem', justifyContent: 'flex-end' }}>
                            <a
                              href={`https://wa.me/${em.phone.replace(/[^0-9]/g, '')}?text=${encodeURIComponent(`Hi ${em.member_name}, your membership at ${gym.name} is expiring on ${em.end_date}. Please renew to continue your training smoothly!`)}`}
                              target="_blank"
                              rel="noreferrer"
                              className="button secondary small"
                              style={{ color: '#34d399', borderColor: 'rgba(52, 211, 153, 0.3)' }}
                              title="Send WhatsApp renewal reminder"
                            >
                              <MessageCircle size={13} />
                              <span>WhatsApp</span>
                            </a>
                            <a
                              href={`tel:${em.phone}`}
                              className="button secondary small"
                              title="Call member"
                            >
                              <Phone size={13} />
                              <span>Call</span>
                            </a>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      ) : activeTab === 'attendance' && attendanceData ? (
        <div>
          {/* Top 4 KPI Cards */}
          <div className="report-kpi-grid">
            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(52, 211, 153, 0.12)', color: '#34d399' }}
              >
                <UserCheck size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Total Check-ins</h4>
                <div className="val">{attendanceData.total_checkins}</div>
                <div className="sub">Visits in selected period</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(129, 140, 248, 0.12)', color: '#818cf8' }}
              >
                <Users size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Unique Members</h4>
                <div className="val">{attendanceData.unique_members_attended}</div>
                <div className="sub">Attended at least once</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(212, 175, 55, 0.12)', color: '#d4af37' }}
              >
                <Clock size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Avg Workout Time</h4>
                <div className="val">{attendanceData.average_duration_minutes}m</div>
                <div className="sub">Minutes per session</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(245, 158, 11, 0.12)', color: '#f59e0b' }}
              >
                <TrendingUp size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Daily Avg Footfall</h4>
                <div className="val">{attendanceData.average_daily_footfall}</div>
                <div className="sub">Check-ins per day</div>
              </div>
            </div>
          </div>

          {/* Peak Hours Heatmap / Bar Chart */}
          <div className="report-card-container">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1rem', flexWrap: 'wrap', gap: '0.5rem' }}>
              <h3 className="report-card-title" style={{ margin: 0 }}>
                <Clock size={18} style={{ color: '#d4af37' }} />
                <span>Peak Hours Distribution (Floor Rush)</span>
              </h3>
              <span style={{ fontSize: '0.82rem', color: '#34d399', fontWeight: 600 }}>
                Busiest Hour: {attendanceData.busiest_hour}
              </span>
            </div>

            <div className="bar-chart-container" style={{ height: '170px' }}>
              {attendanceData.hourly_distribution.map((h) => {
                const maxCount = Math.max(...attendanceData.hourly_distribution.map((x) => x.checkin_count), 1)
                const pct = Math.max(8, Math.round((h.checkin_count / maxCount) * 100))
                const isPeak = h.checkin_count === maxCount && maxCount > 0
                return (
                  <div key={h.hour} className="bar-column" title={`${h.label}: ${h.checkin_count} check-ins (${h.percentage}%)`}>
                    <div
                      className="bar-pill"
                      style={{
                        height: `${pct}%`,
                        background: isPeak ? 'linear-gradient(180deg, #34d399 0%, #059669 100%)' : undefined,
                      }}
                    />
                    <span className="bar-label">{h.label.slice(0, 5)}</span>
                  </div>
                )
              })}
            </div>
            <div style={{ textAlign: 'center', marginTop: '0.5rem', fontSize: '0.74rem', color: '#64748b' }}>
              Hours of the day (05:00 AM to 11:00 PM). Hover to inspect check-in volume.
            </div>
          </div>

          {/* Daily Attendance Volume */}
          <div className="report-card-container">
            <h3 className="report-card-title">
              <Calendar size={18} style={{ color: '#818cf8' }} />
              <span>Daily Attendance Log ({attendanceData.daily_attendance.length} Active Days)</span>
            </h3>

            {attendanceData.daily_attendance.length === 0 ? (
              <p className="muted" style={{ fontSize: '0.84rem' }}>No attendance punches recorded in this range.</p>
            ) : (
              <div className="report-table-wrapper">
                <table className="report-table">
                  <thead>
                    <tr>
                      <th>DATE</th>
                      <th>TOTAL CHECK-INS</th>
                      <th>UNIQUE MEMBERS</th>
                      <th>STATUS</th>
                    </tr>
                  </thead>
                  <tbody>
                    {attendanceData.daily_attendance.map((d) => (
                      <tr key={d.date}>
                        <td>
                          <strong style={{ color: '#f8fafc' }}>{formatDate(d.date)}</strong>
                        </td>
                        <td style={{ color: '#34d399', fontWeight: 600 }}>{d.checkins} Visits</td>
                        <td>{d.unique_members} Members</td>
                        <td>
                          <span style={{ color: '#94a3b8', fontSize: '0.78rem' }}>Logged</span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      ) : activeTab === 'dues' && duesData ? (
        <div>
          {/* Top 2 KPI Cards */}
          <div className="report-kpi-grid">
            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(239, 68, 68, 0.12)', color: '#ef4444' }}
              >
                <AlertTriangle size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Total Outstanding Dues</h4>
                <div className="val" style={{ color: '#ef4444' }}>
                  {formatCurrency(duesData.total_dues_amount)}
                </div>
                <div className="sub">Uncollected membership fees</div>
              </div>
            </div>

            <div className="report-kpi-card">
              <div
                className="report-kpi-icon"
                style={{ background: 'rgba(245, 158, 11, 0.12)', color: '#f59e0b' }}
              >
                <Users size={22} />
              </div>
              <div className="report-kpi-info">
                <h4>Defaulters Count</h4>
                <div className="val" style={{ color: '#f59e0b' }}>
                  {duesData.defaulters_count} Members
                </div>
                <div className="sub">Accounts with pending balances</div>
              </div>
            </div>
          </div>

          {/* Dues Ledger Table */}
          <div className="report-card-container">
            <h3 className="report-card-title">
              <AlertTriangle size={18} style={{ color: '#ef4444' }} />
              <span>Outstanding Dues Roster ({duesData.items.length} Records)</span>
            </h3>

            {duesData.items.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '2rem', color: '#94a3b8' }}>
                <CheckCircle2 size={26} style={{ color: '#34d399', marginBottom: '0.4rem' }} />
                <p style={{ margin: 0, fontSize: '0.92rem', color: '#f8fafc', fontWeight: 600 }}>
                  Zero Outstanding Dues!
                </p>
                <p style={{ margin: '4px 0 0 0', fontSize: '0.82rem' }}>
                  All active member fees are 100% collected and up to date.
                </p>
              </div>
            ) : (
              <div className="report-table-wrapper">
                <table className="report-table">
                  <thead>
                    <tr>
                      <th>MEMBER</th>
                      <th>MEMBERSHIP PLAN</th>
                      <th>AGREED PRICE</th>
                      <th>AMOUNT PAID</th>
                      <th>BALANCE DUE</th>
                      <th>LAST PAYMENT</th>
                      <th style={{ textAlign: 'right' }}>RECOVERY ACTION</th>
                    </tr>
                  </thead>
                  <tbody>
                    {duesData.items.map((item) => (
                      <tr key={`${item.member_id}-${item.membership_id}`}>
                        <td>
                          <strong style={{ color: '#f8fafc', display: 'block' }}>{item.member_name}</strong>
                          <span style={{ fontSize: '0.76rem', color: '#94a3b8' }}>
                            {item.member_code} · {item.phone}
                          </span>
                        </td>
                        <td style={{ color: '#d4af37', fontWeight: 500 }}>{item.plan_name}</td>
                        <td>{formatCurrency(item.total_amount)}</td>
                        <td style={{ color: '#34d399' }}>{formatCurrency(item.amount_paid)}</td>
                        <td>
                          <span style={{ color: '#ef4444', fontWeight: 700, fontSize: '0.92rem' }}>
                            {formatCurrency(item.balance_due)}
                          </span>
                        </td>
                        <td>{item.last_payment_date ? formatDate(item.last_payment_date) : 'No payment yet'}</td>
                        <td style={{ textAlign: 'right' }}>
                          <div style={{ display: 'flex', gap: '0.4rem', justifyContent: 'flex-end' }}>
                            <a
                              href={`https://wa.me/${item.phone.replace(/[^0-9]/g, '')}?text=${encodeURIComponent(`Dear ${item.member_name}, a balance due of ${formatCurrency(item.balance_due)} is pending for your ${item.plan_name} at ${gym.name}. Please clear your dues at the club desk.`)}`}
                              target="_blank"
                              rel="noreferrer"
                              className="button secondary small"
                              style={{ color: '#34d399', borderColor: 'rgba(52, 211, 153, 0.3)' }}
                              title="Send WhatsApp payment reminder"
                            >
                              <MessageCircle size={13} />
                              <span>WhatsApp</span>
                            </a>
                            <Link
                              to="/payments"
                              className="button primary small"
                              title="Collect payment now in Payments & Fees"
                            >
                              <span>Collect</span>
                            </Link>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </div>
      ) : null}
    </div>
  )
}

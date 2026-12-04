import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import Reports from '../pages/Reports'
import * as AuthContextModule from '../context/AuthContext'
import * as Clubs from '../context/ClubContext'
import * as Api from '../lib/api'
import type {
  AttendanceReport,
  DuesReport,
  FinancialReport,
  Membership,
  MembershipsReport,
  User,
} from '../lib/types'

const mockUser: User = {
  id: 1,
  full_name: 'Rajesh Singhania',
  email: 'owner@aurumgold.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const ownerMembership: Membership = {
  gym: {
    id: 1,
    name: 'Aurum Gold Delhi',
    address: '100 Luxury Boulevard',
    phone: '9876543210',
    email: 'info@aurumgold.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const memberMembership: Membership = {
  ...ownerMembership,
  role: 'member',
}

const sampleFinancialReport: FinancialReport = {
  start_date: '2026-10-01',
  end_date: '2026-10-27',
  total_collected: '125000.00',
  total_transactions: 15,
  total_outstanding_dues: '18000.00',
  defaulters_count: 2,
  average_transaction_value: '8333.33',
  by_payment_method: [
    { method: 'upi', label: 'UPI / QR', amount: '80000.00', count: 10, percentage: 64.0 },
    { method: 'cash', label: 'Cash', amount: '30000.00', count: 3, percentage: 24.0 },
    { method: 'card', label: 'Debit/Credit Card', amount: '15000.00', count: 2, percentage: 12.0 },
  ],
  daily_collections: [
    { date: '2026-10-15', amount: '50000.00', count: 5 },
    { date: '2026-10-20', amount: '75000.00', count: 10 },
  ],
  recent_transactions: [
    {
      id: 1,
      receipt_number: 'REC-001',
      payment_date: '2026-10-20',
      member_name: 'Ananya Roy',
      member_code: 'MEM-001',
      amount_paid: '25000.00',
      total_amount: '25000.00',
      balance_due: '0.00',
      payment_method: 'upi',
      payment_status: 'paid',
    },
  ],
}

const sampleMembershipsReport: MembershipsReport = {
  start_date: '2026-10-01',
  end_date: '2026-10-27',
  total_members: 45,
  new_registrations: 8,
  active_members: 40,
  inactive_members: 5,
  expiring_in_7_days: 3,
  expiring_in_30_days: 7,
  expired_count: 5,
  plan_distribution: [
    { plan_name: 'Platinum Annual', active_count: 25, total_assigned: 30, revenue_generated: '900000.00' },
    { plan_name: 'Gold Quarterly', active_count: 15, total_assigned: 15, revenue_generated: '225000.00' },
  ],
  expiring_members: [
    {
      member_id: 101,
      member_name: 'Karan Mehra',
      member_code: 'MEM-002',
      phone: '+919811122233',
      plan_name: 'Platinum Annual',
      end_date: '2026-10-31',
      days_remaining: 4,
      status: 'expiring_soon',
    },
  ],
}

const sampleAttendanceReport: AttendanceReport = {
  start_date: '2026-10-01',
  end_date: '2026-10-27',
  total_checkins: 320,
  unique_members_attended: 38,
  average_daily_footfall: 11.9,
  average_duration_minutes: 68.5,
  busiest_hour: '07:00 AM (45 check-ins)',
  busiest_day: 'Oct 20, 2026 (28 check-ins)',
  hourly_distribution: [
    { hour: 7, label: '07:00 AM', checkin_count: 45, percentage: 14.1 },
    { hour: 19, label: '07:00 PM', checkin_count: 40, percentage: 12.5 },
  ],
  daily_attendance: [
    { date: '2026-10-20', checkins: 28, unique_members: 26 },
  ],
}

const sampleDuesReport: DuesReport = {
  total_dues_amount: '18000.00',
  defaulters_count: 2,
  items: [
    {
      member_id: 201,
      member_name: 'Vikram Batra',
      member_code: 'MEM-003',
      phone: '+919811133344',
      membership_id: 50,
      plan_name: 'Gold Quarterly',
      total_amount: '20000.00',
      amount_paid: '10000.00',
      balance_due: '10000.00',
      last_payment_date: '2026-10-10',
    },
  ],
}

describe('Reports & Analytics Suite (Part 4)', () => {
  beforeEach(() => {
    vi.restoreAllMocks()
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: mockUser,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      register: vi.fn(),
      logout: vi.fn(),
    } as any)
    vi.spyOn(Clubs, 'useClubs').mockReturnValue({
      selected: ownerMembership,
      clubs: [ownerMembership],
      loading: false,
      error: null,
      selectClub: vi.fn(),
      refreshClubs: vi.fn(),
    } as any)

    vi.spyOn(Api.api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/reports/financial')) {
        return sampleFinancialReport
      }
      if (path.includes('/reports/memberships')) {
        return sampleMembershipsReport
      }
      if (path.includes('/reports/attendance')) {
        return sampleAttendanceReport
      }
      if (path.includes('/reports/dues')) {
        return sampleDuesReport
      }
      return {}
    })
  })

  it('renders top 4 financial metric cards and payment methods', async () => {
    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Total Fees Collected')).toBeDefined()
    })

    // Check financial numbers
    expect(screen.getByText('₹1,25,000.00')).toBeDefined()
    expect(screen.getByText('Avg Transaction Value')).toBeDefined()
    expect(screen.getByText('Total Uncollected Dues')).toBeDefined()
    expect(screen.getByText('UPI / QR')).toBeDefined()
    expect(screen.getByText('Ananya Roy')).toBeDefined()
  })

  it('switches to Memberships & Growth tab and displays retention metrics', async () => {
    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Financial & Revenue')).toBeDefined()
    })

    fireEvent.click(screen.getByText('Memberships & Growth'))

    await waitFor(() => {
      expect(screen.getByText('Active Memberships')).toBeDefined()
      expect(screen.getByText('New Registrations')).toBeDefined()
    })

    expect(screen.getAllByText('Platinum Annual').length).toBeGreaterThanOrEqual(1)
    expect(screen.getByText('Karan Mehra')).toBeDefined()
    expect(screen.getByText('WhatsApp')).toBeDefined()
  })

  it('switches to Attendance & Peak Hours tab and displays rush hours', async () => {
    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Financial & Revenue')).toBeDefined()
    })

    fireEvent.click(screen.getByText('Attendance & Peak Hours'))

    await waitFor(() => {
      expect(screen.getByText('Total Check-ins')).toBeDefined()
      expect(screen.getByText('320')).toBeDefined()
    })

    expect(screen.getByText('Unique Members')).toBeDefined()
    expect(screen.getByText('Avg Workout Time')).toBeDefined()
    expect(screen.getByText(/07:00 AM/)).toBeDefined()
  })

  it('switches to Outstanding Dues tab and shows defaulters roster', async () => {
    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Financial & Revenue')).toBeDefined()
    })

    fireEvent.click(screen.getByText('Outstanding Dues'))

    await waitFor(() => {
      expect(screen.getByText('Vikram Batra')).toBeDefined()
    })

    expect(screen.getByText('Gold Quarterly')).toBeDefined()
    expect(screen.getAllByText('₹10,000.00').length).toBeGreaterThanOrEqual(1)
    expect(screen.getByText('Collect')).toBeDefined()
  })

  it('triggers CSV export download when export button is clicked', async () => {
    const exportSpy = vi.spyOn(Api, 'downloadReportCsv').mockResolvedValue()

    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Export CSV')).toBeDefined()
    })

    fireEvent.click(screen.getByText('Export CSV'))

    await waitFor(() => {
      expect(exportSpy).toHaveBeenCalledWith(
        1,
        'financial',
        expect.any(String),
        expect.any(String)
      )
    })
  })

  it('restricts access for members who are not staff or owner', async () => {
    vi.spyOn(Clubs, 'useClubs').mockReturnValue({
      selected: memberMembership,
      clubs: [memberMembership],
      loading: false,
      error: null,
      selectClub: vi.fn(),
      refreshClubs: vi.fn(),
    } as any)

    render(
      <MemoryRouter>
        <Reports />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Access Restricted')).toBeDefined()
    })
  })
})

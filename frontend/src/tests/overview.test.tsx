import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Overview from '../pages/Overview'
import { api } from '../lib/api'
import * as AuthContextModule from '../context/AuthContext'
import * as ClubContextModule from '../context/ClubContext'
import type { DashboardOverview, Membership, User } from '../lib/types'

const mockUser: User = {
  id: 1,
  full_name: 'John Doe',
  email: 'john@example.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const ownerMembership: Membership = {
  gym: {
    id: 5,
    name: 'Aurum Club',
    address: '123 Park Avenue, Mumbai',
    phone: '9998887770',
    email: 'aurum@club.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const trainerMembership: Membership = {
  ...ownerMembership,
  role: 'trainer',
}

const sampleDashboardData: DashboardOverview = {
  gym_id: 5,
  gym_name: 'Aurum Club',
  kpis: {
    today_checkins: 42,
    currently_on_floor: 18,
    crowd_level: 'moderate',
    today_collection: '14500.00',
    this_month_collection: '125000.00',
    total_active_members: 128,
    total_members: 140,
    expiring_soon_count: 3,
    total_dues_amount: '6500.00',
    absentee_count: 4,
  },
  live_floor: [
    {
      attendance_id: 1,
      member_id: 101,
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      member_photo_url: null,
      check_in_time: '2026-10-27T08:30:00',
      minutes_inside: 45,
      plan_name: 'Quarterly Platinum',
    },
    {
      attendance_id: 2,
      member_id: 102,
      member_name: 'Aman Verma',
      member_code: 'MEM-0002',
      member_photo_url: null,
      check_in_time: '2026-10-27T08:50:00',
      minutes_inside: 25,
      plan_name: 'Quarterly Platinum',
    },
  ],
  expiring_soon: [
    {
      membership_id: 501,
      member_id: 101,
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      phone: '+91 9876543210',
      plan_name: 'Quarterly Platinum',
      end_date: '2026-10-30',
      days_remaining: 3,
    },
  ],
  pending_dues: [
    {
      membership_id: 502,
      member_id: 102,
      member_name: 'Rohit Verma',
      member_code: 'MEM-0002',
      phone: '+91 9876501111',
      plan_name: 'Quarterly Platinum',
      agreed_price: '5000.00',
      total_paid: '2500.00',
      balance_due: '2500.00',
    },
  ],
  absentees: [
    {
      member_id: 104,
      member_name: 'Kavita Singh',
      member_code: 'MEM-0004',
      phone: '+91 9876599999',
      last_visit_date: '2026-10-15',
      days_since_last_visit: 12,
    },
  ],
  recent_activity: [
    {
      id: 'pay-1',
      activity_type: 'payment',
      timestamp: '2026-10-27T10:30:00',
      title: 'Fee Collected: ₹5000.00',
      description: 'Received from Pooja Sharma via UPI',
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      amount: '5000.00',
    },
    {
      id: 'att-1',
      activity_type: 'check_in',
      timestamp: '2026-10-27T08:30:00',
      title: 'Punched IN: Pooja Sharma',
      description: 'Desk manual entry',
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      amount: null,
    },
    {
      id: 'mem-1',
      activity_type: 'member_joined',
      timestamp: '2026-10-27T08:00:00',
      title: 'New Member Joined: Aman Verma',
      description: 'Enrolled as MEM-0002',
      member_name: 'Aman Verma',
      member_code: 'MEM-0002',
      amount: null,
    },
  ],
}

function setupContext(membership: Membership = ownerMembership) {
  vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
    user: mockUser,
    loading: false,
    error: '',
    reload: vi.fn(),
    login: vi.fn(),
    logout: vi.fn(),
  })
  vi.spyOn(ClubContextModule, 'useClubs').mockReturnValue({
    clubs: [membership],
    selected: membership,
    loading: false,
    error: '',
    select: vi.fn(),
    reload: vi.fn(),
  })
}

beforeEach(() => {
  vi.restoreAllMocks()
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  HTMLDialogElement.prototype.close = function () {
    this.removeAttribute('open')
  }
})

afterEach(() => {
  cleanup()
})

describe('Executive Command Center Overview Suite (Part 6)', () => {
  it('renders top 4 live pulse KPI cards and gym overview', async () => {
    setupContext(ownerMembership)
    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('EXECUTIVE COMMAND CENTER')).toBeDefined()
    })

    // Check KPIs
    expect(screen.getByText('18')).toBeDefined()
    expect(screen.getByText('(moderate crowd)')).toBeDefined()
    expect(screen.getByText('₹14,500')).toBeDefined()
    expect(screen.getByText('128')).toBeDefined()
    expect(screen.getByText('/ 140 total')).toBeDefined()
    expect(screen.getByText('42')).toBeDefined()
  })

  it('performs Kiosk quick punch from Home and renders flash banner', async () => {
    setupContext(ownerMembership)
    vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: any) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      if (path.includes('/attendance/quick-toggle') && options?.method === 'POST') {
        return {
          id: 99,
          gym_id: 5,
          member_id: 101,
          member_name: 'Pooja Sharma',
          member_code: 'MEM-0001',
          status: 'inside',
          duration_minutes: null,
          punch_source: 'desk_manual',
        }
      }
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByPlaceholderText(/Type MEM-0001 or phone number…/i)).toBeDefined()
    })

    const input = screen.getByPlaceholderText(/Type MEM-0001 or phone number…/i)
    fireEvent.change(input, { target: { value: 'MEM-0001' } })

    const punchBtn = screen.getByRole('button', { name: /Quick Punch/i })
    fireEvent.click(punchBtn)

    await waitFor(() => {
      expect(screen.getByText(/Welcome, Pooja Sharma! Punched IN successfully./i)).toBeDefined()
    })
  })

  it('switches between Urgent Action Radar tabs (Expiring Soon, Pending Dues, Absentee Alert)', async () => {
    setupContext(ownerMembership)
    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText(/Urgent Action Radar/i)).toBeDefined()
    })

    // Tab 1: Expiring Soon
    expect(screen.getByText('3d left (2026-10-30)')).toBeDefined()
    expect(screen.getByRole('button', { name: /Renew/i })).toBeDefined()

    // Switch to Tab 2: Pending Fee Dues
    const duesTab = screen.getByRole('button', { name: /Pending Fee Dues/i })
    fireEvent.click(duesTab)

    await waitFor(() => {
      expect(screen.getByText('₹2,500 Due')).toBeDefined()
    })
    expect(screen.getByRole('button', { name: /Collect/i })).toBeDefined()

    // Switch to Tab 3: Absentee Alert
    const absenteeTab = screen.getByRole('button', { name: /Absentee Alert/i })
    fireEvent.click(absenteeTab)

    await waitFor(() => {
      expect(screen.getByText('12 days absent')).toBeDefined()
    })
    expect(screen.getByText('Kavita Singh')).toBeDefined()
    expect(screen.getByRole('link', { name: /WhatsApp/i })).toBeDefined()
  })

  it('renders Live Floor Mini-Roster and allows 1-click Punch Out', async () => {
    setupContext(ownerMembership)
    const requestSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: any) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      if (path.includes('/punch-out') && options?.method === 'POST') {
        return { status: 'completed' }
      }
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Live Floor Roster')).toBeDefined()
    })

    expect(screen.getByText('45m')).toBeDefined()
    expect(screen.getByText('25m')).toBeDefined()

    const outButtons = screen.getAllByRole('button', { name: /Out/i })
    expect(outButtons.length).toBeGreaterThanOrEqual(1)

    fireEvent.click(outButtons[0])

    await waitFor(() => {
      expect(requestSpy).toHaveBeenCalledWith(
        expect.stringContaining('/punch-out'),
        expect.objectContaining({ method: 'POST' })
      )
    })
  })

  it('renders Live Activity Stream with payments, entries, and registrations', async () => {
    setupContext(ownerMembership)
    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Live Activity Stream')).toBeDefined()
    })

    expect(screen.getByText('Fee Collected: ₹5000.00')).toBeDefined()
    expect(screen.getByText('Punched IN: Pooja Sharma')).toBeDefined()
    expect(screen.getByText('New Member Joined: Aman Verma')).toBeDefined()
  })

  it('does not fetch executive totals for a trainer', async () => {
    setupContext(trainerMembership)
    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/dashboard/overview')) return sampleDashboardData
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    // Kiosk bar should be hidden for trainer
    expect(screen.queryByPlaceholderText(/Type MEM-0001 or phone number…/i)).toBeNull()

    // 1-Click Punch Out button should be hidden for trainer
    expect(screen.queryByRole('button', { name: /^Out$/i })).toBeNull()

    expect(screen.queryByText('EXECUTIVE COMMAND CENTER')).toBeNull()
    expect(api.request).not.toHaveBeenCalled()
  })
})

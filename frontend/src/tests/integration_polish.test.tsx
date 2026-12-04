import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import Shell from '../components/Shell'
import Clubs from '../pages/Clubs'
import Members from '../pages/Members'
import Plans from '../pages/Plans'
import Payments from '../pages/Payments'
import Attendance from '../pages/Attendance'
import * as AuthContextModule from '../context/AuthContext'
import * as ClubsContextModule from '../context/ClubContext'
import * as Api from '../lib/api'
import type { Membership, User } from '../lib/types'

const mockUser: User = {
  id: 1,
  full_name: 'Rajesh Singhania',
  email: 'owner@aurumgold.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const clubA: Membership = {
  gym: {
    id: 1,
    name: 'Aurum Gold Delhi',
    address: '100 Luxury Boulevard, Connaught Place',
    phone: '9876543210',
    email: 'delhi@aurumgold.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const clubB: Membership = {
  gym: {
    id: 2,
    name: 'Aurum Club Mumbai',
    address: '42 Marine Drive, Nariman Point',
    phone: '9876543222',
    email: 'mumbai@aurumgold.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

describe('Phase 3 Part 5: Integration, Gym Switching & Empty States Suite', () => {
  beforeEach(() => {
    vi.restoreAllMocks()
    HTMLDialogElement.prototype.showModal = function () {
      this.setAttribute('open', '')
    }
    HTMLDialogElement.prototype.close = function () {
      this.removeAttribute('open')
    }
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: mockUser,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      register: vi.fn(),
      logout: vi.fn(),
    } as any)
  })

  it('renders topbar quick gym switcher and switches active workspace on selection', async () => {
    const selectSpy = vi.fn()
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA, clubB],
      selected: clubA,
      loading: false,
      error: '',
      select: selectSpy,
      reload: vi.fn(),
    })

    render(
      <MemoryRouter initialEntries={['/members']}>
        <Shell />
      </MemoryRouter>
    )

    // Current club name in topbar
    expect(screen.getByText('Aurum Gold Delhi')).toBeDefined()

    // Open Quick Gym Switcher dropdown
    const switcherBtn = screen.getByTitle('Switch active club workspace')
    fireEvent.click(switcherBtn)

    await waitFor(() => {
      expect(screen.getByText('CLUBS WORKSPACE')).toBeDefined()
      expect(screen.getByText('Aurum Club Mumbai')).toBeDefined()
    })

    // Click on the second club
    fireEvent.click(screen.getByText('Aurum Club Mumbai'))

    expect(selectSpy).toHaveBeenCalledWith(2)
  })

  it('toggles mobile drawer navigation on hamburger button click', async () => {
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA],
      selected: clubA,
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    render(
      <MemoryRouter initialEntries={['/']}>
        <Shell />
      </MemoryRouter>
    )

    const menuBtn = screen.getByLabelText('Open navigation')
    fireEvent.click(menuBtn)

    await waitFor(() => {
      expect(screen.getByLabelText('Close menu')).toBeDefined()
    })

    // Close menu
    fireEvent.click(screen.getByLabelText('Close menu'))
  })

  it('renders elegant empty state in Members directory when gym has 0 members', async () => {
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA],
      selected: clubA,
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    vi.spyOn(Api.api, 'request').mockResolvedValue({
      total: 0,
      offset: 0,
      limit: 10,
      items: [],
      stats: { total: 0, active: 0, inactive: 0, blocked: 0 },
    })

    render(
      <MemoryRouter initialEntries={['/members']}>
        <Members />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Your member directory is empty.')).toBeDefined()
      expect(screen.getByText('Register your first member')).toBeDefined()
    })
  })

  it('renders elegant empty state in Plans catalogue when gym has 0 plans', async () => {
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA],
      selected: clubA,
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    vi.spyOn(Api.api, 'request').mockResolvedValue({
      total: 0,
      offset: 0,
      limit: 9,
      items: [],
    })

    render(
      <MemoryRouter initialEntries={['/plans']}>
        <Plans />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Your first plan starts here.')).toBeDefined()
      expect(screen.getByText('Create your first plan')).toBeDefined()
    })
  })

  it('renders elegant empty states in Payments and Dues when gym has 0 transactions', async () => {
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA],
      selected: clubA,
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    vi.spyOn(Api.api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/analytics/summary')) {
        return {
          total_collected: '0.00',
          collected_this_month: '0.00',
          total_outstanding_dues: '0.00',
          total_payments_count: 0,
        }
      }
      if (path.includes('/dues/list')) {
        return { items: [], total_dues_amount: '0.00', total_members_count: 0 }
      }
      return { total: 0, offset: 0, limit: 10, items: [] }
    })

    render(
      <MemoryRouter initialEntries={['/payments']}>
        <Payments />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('No payments recorded yet.')).toBeDefined()
      expect(screen.getByText('Record first fee payment')).toBeDefined()
    })

    // Switch to Outstanding Dues tracker tab
    fireEvent.click(screen.getByText(/Outstanding Dues Tracker/))

    await waitFor(() => {
      expect(screen.getByText('All clear! No pending dues.')).toBeDefined()
    })
  })

  it('renders graceful empty state in Attendance when floor is quiet', async () => {
    vi.spyOn(ClubsContextModule, 'useClubs').mockReturnValue({
      clubs: [clubA],
      selected: clubA,
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    vi.spyOn(Api.api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/live-floor')) {
        return {
          total_inside_count: 0,
          today_total_checkins: 0,
          unique_members_today: 0,
          average_floor_minutes: 0,
          currently_inside: [],
        }
      }
      if (path.includes('/analytics/summary')) {
        return {
          total_checkins_this_month: 0,
          average_daily_footfall: 0,
          peak_hour_window: 'None',
          members_with_zero_visits_7d: 0,
        }
      }
      return { total: 0, offset: 0, limit: 10, items: [] }
    })

    render(
      <MemoryRouter initialEntries={['/attendance']}>
        <Attendance />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Live Workout Roster')).toBeDefined()
      expect(screen.getByText('Gym floor is currently clear.')).toBeDefined()
    })
  })
})

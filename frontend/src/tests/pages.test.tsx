import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { SignIn, Register, VerifyEmail, PasswordRecovery } from '../pages/AuthPages'
import Profile from '../pages/Profile'
import Clubs from '../pages/Clubs'
import Admin from '../pages/Admin'
import Overview from '../pages/Overview'
import { api } from '../lib/api'
import * as AuthContextModule from '../context/AuthContext'
import * as ClubContextModule from '../context/ClubContext'
import type { Gym, Membership, User } from '../lib/types'

const mockUser: User = {
  id: 1,
  full_name: 'John Doe',
  email: 'john@example.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const mockGym: Gym = {
  id: 101,
  name: 'Gold Gym',
  address: '123 Main St',
  phone: '555-1234',
  email: 'contact@goldgym.com',
  logo_url: null,
  status: 'active',
}

const mockSuspendedGym: Gym = {
  id: 102,
  name: 'Suspended Gym',
  address: '456 Elm St',
  phone: '555-9876',
  email: 'info@suspended.com',
  logo_url: null,
  status: 'suspended',
}

const mockClubs: Membership[] = [
  { gym: mockGym, role: 'owner' },
  { gym: mockSuspendedGym, role: 'member' },
]

describe('Auth Pages', () => {
  beforeEach(() => {
    vi.restoreAllMocks()
  })

  it('renders SignIn form with email, password, and submit button', () => {
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: null,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      logout: vi.fn(),
    })

    render(
      <MemoryRouter>
        <SignIn />
      </MemoryRouter>
    )

    expect(screen.getByLabelText(/Email address/i)).toBeDefined()
    expect(screen.getByPlaceholderText('Enter your password')).toBeDefined()
    expect(screen.getByRole('button', { name: /Enter your workspace/i })).toBeDefined()
  })

  it('renders Register form with owner and gym fields', () => {
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: null,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      logout: vi.fn(),
    })

    render(
      <MemoryRouter>
        <Register />
      </MemoryRouter>
    )

    expect(screen.getByLabelText(/Owner full name/i)).toBeDefined()
    expect(screen.getByLabelText(/Owner email/i)).toBeDefined()
    expect(screen.getByPlaceholderText('At least 12 characters')).toBeDefined()
    expect(screen.getByPlaceholderText('Repeat your password')).toBeDefined()
    expect(screen.getByLabelText(/Gym \/ Club name/i)).toBeDefined()
    expect(screen.getByLabelText(/Gym contact phone/i)).toBeDefined()
    expect(screen.getByLabelText(/Gym contact email/i)).toBeDefined()
    expect(screen.getByLabelText(/Gym address/i)).toBeDefined()
    expect(screen.getByRole('button', { name: /Create my club/i })).toBeDefined()
  })

  it('renders VerifyEmail with token field and development note', () => {
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: null,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      logout: vi.fn(),
    })

    render(
      <MemoryRouter>
        <VerifyEmail />
      </MemoryRouter>
    )

    expect(screen.getByLabelText(/Verification token/i)).toBeDefined()
    expect(screen.getByRole('button', { name: /Verify my email/i })).toBeDefined()
    expect(screen.getByRole('button', { name: /Resend verification email/i })).toBeDefined()
    expect(screen.getByText(/Development Note:/i)).toBeDefined()
  })

  it('renders PasswordRecovery in forgot and reset modes', () => {
    // Forgot mode
    const { unmount } = render(
      <MemoryRouter>
        <PasswordRecovery reset={false} />
      </MemoryRouter>
    )
    expect(screen.getByLabelText(/Email address/i)).toBeDefined()
    expect(screen.getByRole('button', { name: /Send reset instructions/i })).toBeDefined()
    unmount()

    // Reset mode
    render(
      <MemoryRouter>
        <PasswordRecovery reset={true} />
      </MemoryRouter>
    )
    expect(screen.getByLabelText(/Reset token/i)).toBeDefined()
    expect(screen.getByLabelText(/New password/i)).toBeDefined()
    expect(screen.getByRole('button', { name: /Set new password/i })).toBeDefined()
  })
})

describe('Profile Page', () => {
  it('displays user details, verification status, and read-only notice', () => {
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: mockUser,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      logout: vi.fn(),
    })

    render(
      <MemoryRouter>
        <Profile />
      </MemoryRouter>
    )

    expect(screen.getAllByText('John Doe').length).toBeGreaterThan(0)
    expect(screen.getAllByText('john@example.com').length).toBeGreaterThan(0)
    expect(screen.getAllByText(/Verified/i).length).toBeGreaterThan(0)
    expect(screen.getByText(/Personal details are currently read-only/i)).toBeDefined()
    expect(screen.getByRole('button', { name: /^Sign out$/i })).toBeDefined()
    expect(screen.getByRole('button', { name: /Sign out all/i })).toBeDefined()
  })
})

describe('Clubs Page', () => {
  it('renders list of user clubs with roles and alerts for restricted clubs', () => {
    vi.spyOn(ClubContextModule, 'useClubs').mockReturnValue({
      clubs: mockClubs,
      selected: mockClubs[0],
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    render(
      <MemoryRouter>
        <Clubs />
      </MemoryRouter>
    )

    expect(screen.getByText('Gold Gym')).toBeDefined()
    expect(screen.getByText('Suspended Gym')).toBeDefined()
    expect(screen.getByText(/This club is suspended. Details are restricted./i)).toBeDefined()
  })
})

describe('Admin Page', () => {
  it('displays registered gyms table and status controls', async () => {
    vi.spyOn(api, 'request').mockImplementation(async (url) => url === '/admin/overview'
      ? {total: 2, active: 1, inactive: 0, suspended: 1} : [mockGym, mockSuspendedGym])
    vi.spyOn(ClubContextModule, 'useClubs').mockReturnValue({
      clubs: mockClubs,
      selected: mockClubs[0],
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })

    render(
      <MemoryRouter>
        <Admin />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Registered Gyms.')).toBeDefined()
      expect(screen.getByText('Gold Gym')).toBeDefined()
    })
  })
})

describe('Overview Page', () => {
  it('shows welcome greeting and executive command center KPIs', async () => {
    vi.spyOn(AuthContextModule, 'useAuth').mockReturnValue({
      user: mockUser,
      loading: false,
      error: '',
      reload: vi.fn(),
      login: vi.fn(),
      logout: vi.fn(),
    })
    vi.spyOn(ClubContextModule, 'useClubs').mockReturnValue({
      clubs: mockClubs,
      selected: mockClubs[0],
      loading: false,
      error: '',
      select: vi.fn(),
      reload: vi.fn(),
    })
    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/dashboard/overview')) {
        return {
          gym_id: 1,
          gym_name: 'Gold Gym',
          kpis: {
            today_checkins: 15,
            currently_on_floor: 6,
            crowd_level: 'moderate',
            today_collection: '8000.00',
            this_month_collection: '65000.00',
            total_active_members: 45,
            total_members: 50,
            expiring_soon_count: 2,
            total_dues_amount: '3500.00',
            absentee_count: 1,
          },
          live_floor: [],
          expiring_soon: [],
          pending_dues: [],
          absentees: [],
          recent_activity: [],
        }
      }
      return {}
    })

    render(
      <MemoryRouter>
        <Overview />
      </MemoryRouter>
    )

    expect(screen.getByText(/Welcome back, John/i)).toBeDefined()
    expect(screen.getByText(/LIVE ON FLOOR/i)).toBeDefined()
    expect(screen.getByText("TODAY'S COLLECTION")).toBeDefined()
    expect(screen.getByText('ACTIVE ATHLETES')).toBeDefined()
    expect(screen.getByText("TODAY'S CHECK-INS")).toBeDefined()
  })
})

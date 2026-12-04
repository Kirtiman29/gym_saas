import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Staff from '../pages/Staff'
import { api } from '../lib/api'
import * as AuthContextModule from '../context/AuthContext'
import * as Clubs from '../context/ClubContext'
import type {
  Membership,
  StaffList,
  StaffMember,
  TrainerTraineesList,
  User,
} from '../lib/types'

const mockUser: User = {
  id: 100,
  full_name: 'Rajesh Singhania',
  email: 'rajesh@aurumgold.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const ownerMembership: Membership = {
  gym: {
    id: 10,
    name: 'Aurum Gold Fitness',
    address: '77 Bandra West, Mumbai',
    phone: '9876543210',
    email: 'info@aurumgold.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const staffMembership: Membership = {
  ...ownerMembership,
  role: 'staff',
}

const sampleStaffList: StaffList = {
  summary: {
    total_staff: 3,
    active_trainers: 1,
    active_front_desk: 1,
    total_assigned_trainees: 2,
  },
  items: [
    {
      gym_user_id: 1,
      user_id: 100,
      full_name: 'Rajesh Singhania',
      email: 'rajesh@aurumgold.com',
      phone: '+919876500001',
      role: 'owner',
      is_active: true,
      assigned_trainees_count: 0,
      created_at: '2026-01-10T10:00:00',
    },
    {
      gym_user_id: 2,
      user_id: 101,
      full_name: 'Vikram Coach',
      email: 'vikram@aurumgold.com',
      phone: '+919876500002',
      role: 'trainer',
      is_active: true,
      assigned_trainees_count: 2,
      created_at: '2026-02-15T11:00:00',
    },
    {
      gym_user_id: 3,
      user_id: 102,
      full_name: 'Priya Sharma',
      email: 'priya@aurumgold.com',
      phone: '+919876500003',
      role: 'staff',
      is_active: true,
      assigned_trainees_count: 0,
      created_at: '2026-03-01T12:00:00',
    },
  ],
}

const sampleTrainees: TrainerTraineesList = {
  trainer_user_id: 101,
  trainer_name: 'Vikram Coach',
  trainees: [
    {
      member_id: 501,
      member_name: 'Ananya Roy',
      member_code: 'MEM-0010',
      phone: '+919811122233',
      status: 'active',
      plan_name: 'Yearly Elite',
      joining_date: '2026-01-15',
    },
    {
      member_id: 502,
      member_name: 'Karan Mehra',
      member_code: 'MEM-0011',
      phone: '+919811122244',
      status: 'active',
      plan_name: 'Quarterly Gold',
      joining_date: '2026-02-01',
    },
  ],
}

describe('Staff & Trainer Management Component', () => {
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
    vi.spyOn(Clubs, 'useClubs').mockReturnValue({
      selected: ownerMembership,
      clubs: [ownerMembership],
      loading: false,
      error: null,
      selectClub: vi.fn(),
      refreshClubs: vi.fn(),
    } as any)

    vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: RequestInit) => {
      if (path.includes('/staff') && (!options || options.method === 'GET' || !options.method)) {
        return sampleStaffList as any
      }
      if (path.includes('/trainers/101/trainees')) {
        return sampleTrainees as any
      }
      if (path.includes('/members?status=active')) {
        return {
          items: [
            { id: 601, full_name: 'Siddharth Rao', member_code: 'MEM-0012', phone: '+919876543219' },
          ],
          total: 1,
          offset: 0,
          limit: 100,
          stats: { total: 1, active: 1, inactive: 0, blocked: 0 },
        } as any
      }
      return {} as any
    })
  })

  afterEach(() => {
    cleanup()
  })

  it('renders team KPI summary cards accurately', async () => {
    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Total Staff Roster')).toBeDefined()
    })

    // Check KPI values from summary
    expect(screen.getByText('Active Trainers')).toBeDefined()
    expect(screen.getByText('Front Desk Staff')).toBeDefined()
    expect(screen.getByText('Assigned Trainees')).toBeDefined()

    // Values: 3 total, 1 active trainer, 1 front desk, 2 assigned trainees
    expect(screen.getByText('3')).toBeDefined()
    expect(screen.getByText('2')).toBeDefined()
  })

  it('renders staff directory table with all members and badges', async () => {
    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Rajesh Singhania')).toBeDefined()
    })

    expect(screen.getByText('Vikram Coach')).toBeDefined()
    expect(screen.getByText('Priya Sharma')).toBeDefined()

    // Check roles
    expect(screen.getByText('Club Owner')).toBeDefined()
    expect(screen.getByText('Front Desk')).toBeDefined()

    // Check trainees button for trainer
    expect(screen.getByText('2 Trainees')).toBeDefined()
  })

  it('filters staff list when searching by name', async () => {
    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Vikram Coach')).toBeDefined()
    })

    const searchInput = screen.getByPlaceholderText(/Search staff by name or email/i)
    fireEvent.change(searchInput, { target: { value: 'Priya' } })

    expect(screen.getByText('Priya Sharma')).toBeDefined()
    expect(screen.queryByText('Vikram Coach')).toBeNull()
  })

  it('filters staff by role pills', async () => {
    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Vikram Coach')).toBeDefined()
    })

    // Click "Trainers" filter
    const trainersPill = screen.getByText(/Trainers \(1\)/i)
    fireEvent.click(trainersPill)

    expect(screen.getByText('Vikram Coach')).toBeDefined()
    expect(screen.queryByText('Priya Sharma')).toBeNull()
    expect(screen.queryByText('Rajesh Singhania')).toBeNull()
  })

  it('opens Add Staff modal and submits successfully', async () => {
    const postSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: RequestInit) => {
      if (path.includes('/staff') && options?.method === 'POST') {
        return {
          gym_user_id: 4,
          user_id: 103,
          full_name: 'Anil Kapoor',
          email: 'anil@aurumgold.com',
          phone: '+919876543288',
          role: 'trainer',
          is_active: true,
          assigned_trainees_count: 0,
          created_at: '2026-03-10T12:00:00',
        } as any
      }
      return sampleStaffList as any
    })

    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Add Staff / Trainer')).toBeDefined()
    })

    fireEvent.click(screen.getByText('Add Staff / Trainer'))

    expect(screen.getByText('Add Staff or Trainer')).toBeDefined()

    // Fill form
    fireEvent.change(screen.getByPlaceholderText('e.g. Vikram Singhania'), {
      target: { value: 'Anil Kapoor' },
    })
    fireEvent.change(screen.getByPlaceholderText('e.g. vikram@aurumfitness.com'), {
      target: { value: 'anil@aurumgold.com' },
    })

    // Submit
    fireEvent.click(screen.getByText('Add Team Member'))

    await waitFor(() => {
      expect(postSpy).toHaveBeenCalledWith(
        expect.stringContaining('/staff'),
        expect.objectContaining({ method: 'POST' })
      )
    })
  })

  it('opens Manage Trainees modal for a trainer and displays assigned members', async () => {
    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Vikram Coach')).toBeDefined()
    })

    // Click 2 Trainees button
    fireEvent.click(screen.getByText('2 Trainees'))

    await waitFor(() => {
      expect(screen.getByText("Vikram Coach's Trainees")).toBeDefined()
    })

    expect(screen.getByText('Ananya Roy')).toBeDefined()
    expect(screen.getByText('Karan Mehra')).toBeDefined()
    expect(screen.getByText('Yearly Elite')).toBeDefined()
    expect(screen.getByText('Quarterly Gold')).toBeDefined()
  })

  it('allows unassigning a trainee from the trainer modal', async () => {
    const unassignSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: RequestInit) => {
      if (path.includes('/assign-trainer') && options?.method === 'POST') {
        return { success: true } as any
      }
      if (path.includes('/trainers/101/trainees')) {
        return sampleTrainees as any
      }
      return sampleStaffList as any
    })

    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Vikram Coach')).toBeDefined()
    })

    fireEvent.click(screen.getByText('2 Trainees'))

    await waitFor(() => {
      expect(screen.getByText('Ananya Roy')).toBeDefined()
    })

    const unassignButtons = screen.getAllByText('Unassign')
    fireEvent.click(unassignButtons[0])

    await waitFor(() => {
      expect(unassignSpy).toHaveBeenCalledWith(
        expect.stringContaining('/members/501/assign-trainer'),
        expect.objectContaining({
          method: 'POST',
          body: JSON.stringify({ trainer_user_id: null }),
        })
      )
    })
  })

  it('hides owner-only action buttons for non-owner staff view', async () => {
    vi.spyOn(Clubs, 'useClubs').mockReturnValue({
      selected: staffMembership,
      clubs: [staffMembership],
      loading: false,
      error: null,
      selectClub: vi.fn(),
      refreshClubs: vi.fn(),
    } as any)

    render(
      <MemoryRouter>
        <Staff />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Vikram Coach')).toBeDefined()
    })

    // "Add Staff / Trainer" button should NOT be rendered for staff role
    expect(screen.queryByText('Add Staff / Trainer')).toBeNull()
  })
})

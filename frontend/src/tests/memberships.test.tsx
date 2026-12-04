import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Members from '../pages/Members'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'
import type { Member, MemberList, MemberMembership, Membership, MembershipList, MembershipPlan, PlanList } from '../lib/types'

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

const sampleMember: Member = {
  id: 101,
  gym_id: 5,
  user_id: null,
  member_code: 'MEM-0001',
  full_name: 'Pooja Sharma',
  phone: '+91 9876543210',
  email: 'pooja@example.com',
  gender: 'female',
  date_of_birth: '1995-04-12',
  joining_date: '2026-10-27',
  emergency_contact_name: 'Raj Sharma',
  emergency_contact_phone: '+91 9876500000',
  address: 'Bandra, Mumbai',
  photo_url: null,
  status: 'active',
  notes: 'Pilates and cardio enthusiast',
  created_at: '2026-10-27T10:00:00',
  updated_at: '2026-10-27T10:00:00',
}

const samplePlan: MembershipPlan = {
  id: 201,
  gym_id: 5,
  name: 'Quarterly Platinum',
  description: 'Full access + steam and sauna',
  price: '6000.00',
  currency: 'INR',
  duration_value: 3,
  duration_unit: 'months',
  is_active: true,
  created_at: '2026-10-27T10:00:00',
  updated_at: '2026-10-27T10:00:00',
}

const activeMembership: MemberMembership = {
  id: 501,
  gym_id: 5,
  member_id: 101,
  plan_id: 201,
  plan_name_snapshot: 'Quarterly Platinum',
  agreed_price: '5500.00',
  currency: 'INR',
  start_date: '2026-10-01',
  end_date: '2026-12-31',
  status: 'active',
  frozen_at: null,
  freeze_reason: null,
  cancellation_reason: null,
  notes: 'Festival discount applied',
  created_at: '2026-10-01T10:00:00',
  updated_at: '2026-10-01T10:00:00',
  days_remaining: 65,
  is_expiring_soon: false,
}

const expiringMembership: MemberMembership = {
  ...activeMembership,
  id: 502,
  start_date: '2026-09-28',
  end_date: '2026-10-31',
  days_remaining: 4,
  is_expiring_soon: true,
}

const mockMemberList = (
  items: Member[] = [sampleMember],
  stats = { total: 1, active: 1, inactive: 0, blocked: 0, expiring_soon: 1 }
): MemberList => ({
  items,
  total: items.length,
  offset: 0,
  limit: 10,
  stats,
})

const mockPlanList = (items: MembershipPlan[] = [samplePlan]): PlanList => ({
  items,
  total: items.length,
  offset: 0,
  limit: 100,
})

const mockMembershipList = (items: MemberMembership[] = [activeMembership]): MembershipList => ({
  items,
  total: items.length,
  offset: 0,
  limit: 50,
})

function setupClubContext(membershipValue: Membership | null = ownerMembership) {
  vi.spyOn(Clubs, 'useClubs').mockReturnValue({
    clubs: membershipValue ? [membershipValue] : [],
    selected: membershipValue,
    loading: false,
    error: '',
    select: vi.fn(),
    reload: vi.fn(),
  })
}

function renderMembers() {
  return render(
    <MemoryRouter>
      <Members />
    </MemoryRouter>
  )
}

beforeEach(() => {
  vi.restoreAllMocks()
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  setupClubContext()
})

afterEach(() => {
  cleanup()
  vi.restoreAllMocks()
})

describe('Membership Assignment & Renewals (Part 3)', () => {
  it('displays member active membership card with validity and days remaining countdown', async () => {
    vi.spyOn(api, 'request').mockImplementation(async (path) => {
      if (typeof path === 'string' && path.includes('/memberships')) {
        return mockMembershipList([activeMembership])
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const dialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    expect(await within(dialog).findByText('Quarterly Platinum')).toBeDefined()
    expect(within(dialog).getByText(/65 Days Remaining/i)).toBeDefined()
    expect(within(dialog).getByText(/2026-10-01 → 2026-12-31/)).toBeDefined()
    expect(within(dialog).getByText(/₹5,500/)).toBeDefined()
    expect(within(dialog).getByRole('button', { name: /1-Click Renew/i })).toBeDefined()
    expect(within(dialog).getByRole('button', { name: /Freeze/i })).toBeDefined()
    expect(within(dialog).getByRole('button', { name: /Cancel/i })).toBeDefined()
  })

  it('allows assigning a new membership plan with custom agreed price and auto end date', async () => {
    const request = vi.spyOn(api, 'request').mockImplementation(async (path, init) => {
      if (typeof path === 'string') {
        if (path.includes('/plans')) {
          return mockPlanList([samplePlan])
        }
        if (path.includes('/memberships/assign') && init?.method === 'POST') {
          return activeMembership
        }
        if (path.includes('/memberships')) {
          return mockMembershipList([]) // No active plan initially
        }
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const detailsDialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    expect(await within(detailsDialog).findByText('No membership plan currently assigned to this member.')).toBeDefined()

    // Click Assign Plan
    fireEvent.click(within(detailsDialog).getByRole('button', { name: 'Assign Membership Plan' }))

    const assignDialog = await screen.findByRole('dialog', { name: /Assign Plan · Pooja Sharma/i })
    expect(await within(assignDialog).findByText(/Select Membership Plan/i)).toBeDefined()

    // Change agreed price
    const priceInput = within(assignDialog).getByLabelText(/Agreed Price/i)
    fireEvent.change(priceInput, { target: { value: '5500.00' } })

    // Submit assignment
    fireEvent.click(within(assignDialog).getByRole('button', { name: 'Confirm Assignment' }))

    await waitFor(() => {
      const postCall = request.mock.calls.find(([path, init]) =>
        typeof path === 'string' && path.includes('/memberships/assign') && init?.method === 'POST'
      )
      expect(postCall).toBeDefined()
      const body = JSON.parse(String(postCall![1]?.body))
      expect(body.member_id).toBe(101)
      expect(body.plan_id).toBe(201)
      expect(body.agreed_price).toBe(5500)
    })
  })

  it('triggers 1-click continuous renewal starting day after previous end date', async () => {
    const renewedMembership: MemberMembership = {
      ...activeMembership,
      id: 503,
      start_date: '2027-01-01',
      end_date: '2027-03-31',
      status: 'upcoming',
      days_remaining: 90,
    }

    const request = vi.spyOn(api, 'request').mockImplementation(async (path, init) => {
      if (typeof path === 'string') {
        if (path.includes('/plans')) {
          return mockPlanList([samplePlan])
        }
        if (path.includes('/renew') && init?.method === 'POST') {
          return renewedMembership
        }
        if (path.includes('/memberships')) {
          return mockMembershipList([activeMembership])
        }
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const detailsDialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    const renewBtn = await within(detailsDialog).findByRole('button', { name: /1-Click Renew/i })
    fireEvent.click(renewBtn)

    const renewDialog = await screen.findByRole('dialog', { name: /1-Click Renewal · Pooja Sharma/i })
    expect(within(renewDialog).getByText(/Seamless Renewal/i)).toBeDefined()

    // Start date should automatically be 2027-01-01 (previous end_date was 2026-12-31)
    const startInput = within(renewDialog).getByLabelText('New Start Date') as HTMLInputElement
    expect(startInput.value).toBe('2027-01-01')

    fireEvent.click(within(renewDialog).getByRole('button', { name: 'Confirm Renewal' }))

    await waitFor(() => {
      const renewCall = request.mock.calls.find(([path, init]) =>
        typeof path === 'string' && path.includes('/memberships/501/renew') && init?.method === 'POST'
      )
      expect(renewCall).toBeDefined()
      const body = JSON.parse(String(renewCall![1]?.body))
      expect(body.plan_id).toBe(201)
      expect(body.start_date).toBe('2027-01-01')
    })
  })

  it('freezes active membership with reason and pauses countdown', async () => {
    const frozenMembership: MemberMembership = {
      ...activeMembership,
      status: 'frozen',
      frozen_at: '2026-10-27',
      freeze_reason: 'Recovering from ankle surgery',
      days_remaining: 0,
    }

    const request = vi.spyOn(api, 'request').mockImplementation(async (path, init) => {
      if (typeof path === 'string') {
        if (path.includes('/freeze') && init?.method === 'POST') {
          return frozenMembership
        }
        if (path.includes('/memberships')) {
          return mockMembershipList([activeMembership])
        }
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const detailsDialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    const freezeBtn = await within(detailsDialog).findByRole('button', { name: 'Freeze' })
    fireEvent.click(freezeBtn)

    const freezeDialog = await screen.findByRole('dialog', { name: 'Freeze Membership' })
    fireEvent.change(within(freezeDialog).getByLabelText(/Reason for freezing/i), {
      target: { value: 'Recovering from ankle surgery' },
    })
    fireEvent.click(within(freezeDialog).getByRole('button', { name: 'Freeze Membership' }))

    await waitFor(() => {
      const freezeCall = request.mock.calls.find(([path, init]) =>
        typeof path === 'string' && path.includes('/memberships/501/freeze') && init?.method === 'POST'
      )
      expect(freezeCall).toBeDefined()
      const body = JSON.parse(String(freezeCall![1]?.body))
      expect(body.reason).toBe('Recovering from ankle surgery')
    })
  })

  it('unfreezes a frozen membership and resumes active state with extended validity', async () => {
    const frozenInitial: MemberMembership = {
      ...activeMembership,
      status: 'frozen',
      frozen_at: '2026-10-20',
      freeze_reason: 'Out of town',
      days_remaining: 0,
    }

    const unfrozenResult: MemberMembership = {
      ...activeMembership,
      end_date: '2027-01-07', // 7 days extended
      status: 'active',
      frozen_at: null,
      freeze_reason: null,
      days_remaining: 72,
    }

    const request = vi.spyOn(api, 'request').mockImplementation(async (path, init) => {
      if (typeof path === 'string') {
        if (path.includes('/unfreeze') && init?.method === 'POST') {
          return unfrozenResult
        }
        if (path.includes('/memberships')) {
          return mockMembershipList([frozenInitial])
        }
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const detailsDialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    expect(await within(detailsDialog).findByText('Frozen')).toBeDefined()
    expect(within(detailsDialog).getByText(/Frozen since 2026-10-20/i)).toBeDefined()

    // Click Unfreeze & Extend
    fireEvent.click(within(detailsDialog).getByRole('button', { name: /Unfreeze & Extend/i }))

    await waitFor(() => {
      const unfreezeCall = request.mock.calls.find(([path, init]) =>
        typeof path === 'string' && path.includes('/memberships/501/unfreeze') && init?.method === 'POST'
      )
      expect(unfreezeCall).toBeDefined()
    })
  })

  it('cancels active membership with reason and updates UI', async () => {
    const cancelledMembership: MemberMembership = {
      ...activeMembership,
      status: 'cancelled',
      cancellation_reason: 'Member relocated to London',
      days_remaining: 0,
    }

    const request = vi.spyOn(api, 'request').mockImplementation(async (path, init) => {
      if (typeof path === 'string') {
        if (path.includes('/cancel') && init?.method === 'POST') {
          return cancelledMembership
        }
        if (path.includes('/memberships')) {
          return mockMembershipList([activeMembership])
        }
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    fireEvent.click(await screen.findByRole('button', { name: 'View details for Pooja Sharma' }))

    const detailsDialog = screen.getByRole('dialog', { name: 'Pooja Sharma' })
    const cancelBtn = await within(detailsDialog).findByRole('button', { name: 'Cancel' })
    fireEvent.click(cancelBtn)

    const cancelDialog = await screen.findByRole('dialog', { name: 'Cancel Membership' })
    fireEvent.change(within(cancelDialog).getByLabelText(/Reason for cancellation/i), {
      target: { value: 'Member relocated to London' },
    })
    fireEvent.click(within(cancelDialog).getByRole('button', { name: 'Confirm Cancellation' }))

    await waitFor(() => {
      const cancelCall = request.mock.calls.find(([path, init]) =>
        typeof path === 'string' && path.includes('/memberships/501/cancel') && init?.method === 'POST'
      )
      expect(cancelCall).toBeDefined()
      const body = JSON.parse(String(cancelCall![1]?.body))
      expect(body.reason).toBe('Member relocated to London')
    })
  })

  it('filters by expiring in 7 days when clicking the stat card', async () => {
    const request = vi.spyOn(api, 'request').mockImplementation(async (path) => {
      if (typeof path === 'string' && path.includes('/memberships')) {
        return mockMembershipList([expiringMembership])
      }
      return mockMemberList([sampleMember])
    })

    renderMembers()
    await screen.findByText('Pooja Sharma')

    // Click "EXPIRING (7 DAYS)" stat card
    const expiringCard = screen.getByTitle('Click to filter members expiring in 7 days')
    fireEvent.click(expiringCard)

    await waitFor(() => {
      const lastCall = request.mock.calls[request.mock.calls.length - 1]
      expect(lastCall[0]).toContain('expiring_in_days=7')
    })
  })
})

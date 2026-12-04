import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Members from '../pages/Members'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'
import type { Member, MemberList, Membership } from '../lib/types'

const ownerMembership: Membership = {
  gym: {
    id: 5,
    name: 'Iron Temple',
    address: '123 Main St',
    phone: '9998887770',
    email: 'iron@temple.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const trainerMembership: Membership = {
  ...ownerMembership,
  role: 'trainer',
}

const sampleMember: Member = {
  id: 101,
  gym_id: 5,
  user_id: null,
  member_code: 'MEM-0001',
  full_name: 'Vikram Malhotra',
  phone: '+91 9876543210',
  email: 'vikram@example.com',
  gender: 'male',
  date_of_birth: '1992-08-15',
  joining_date: '2026-10-27',
  emergency_contact_name: 'Anjali Malhotra',
  emergency_contact_phone: '+91 9876500000',
  address: 'B-12 Bandra West, Mumbai',
  photo_url: null,
  status: 'active',
  notes: 'Focus on strength training',
  created_at: '2026-10-27T10:00:00',
  updated_at: '2026-10-27T10:00:00',
}

const mockList = (
  items: Member[] = [sampleMember],
  stats = { total: items.length, active: items.length, inactive: 0, blocked: 0 }
): MemberList => ({
  items,
  total: items.length,
  offset: 0,
  limit: 10,
  stats,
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

describe('Member Management', () => {
  it('renders stats summary cards and empty state when directory is empty', async () => {
    vi.spyOn(api, 'request').mockResolvedValue(
      mockList([], { total: 0, active: 0, inactive: 0, blocked: 0 })
    )
    renderMembers()

    await screen.findByText('Your member directory is empty.')
    expect(screen.getByText('TOTAL MEMBERS')).toBeDefined()
    expect(screen.getByText('ACTIVE MEMBERS')).toBeDefined()
    expect(screen.getByRole('button', { name: /Register member/i })).toBeDefined()
  })

  it('registers a new member and validates request payload', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(mockList([]))
    renderMembers()

    await screen.findByText('Your member directory is empty.')
    fireEvent.click(screen.getByRole('button', { name: /^Register member$/i }))

    const dialog = screen.getByRole('dialog', { name: 'Register new member' })
    fireEvent.change(within(dialog).getByLabelText('Full name'), {
      target: { value: 'Aman Verma' },
    })
    fireEvent.change(within(dialog).getByLabelText('Phone number'), {
      target: { value: '+91 9123456789' },
    })
    fireEvent.change(within(dialog).getByLabelText(/Email address/i), {
      target: { value: 'aman@verma.com' },
    })

    const newMember: Member = {
      ...sampleMember,
      id: 102,
      member_code: 'MEM-0002',
      full_name: 'Aman Verma',
      phone: '+91 9123456789',
      email: 'aman@verma.com',
    }

    request
      .mockResolvedValueOnce(newMember)
      .mockResolvedValue(mockList([newMember]))

    fireEvent.click(within(dialog).getByRole('button', { name: 'Register member' }))

    await screen.findByText(/Aman Verma registered successfully with ID MEM-0002/i)
    const postCall = request.mock.calls.find(([, init]) => init?.method === 'POST')!
    expect(postCall[0]).toBe('/gyms/5/members')
    expect(JSON.parse(String(postCall[1]?.body))).toMatchObject({
      full_name: 'Aman Verma',
      phone: '+91 9123456789',
      email: 'aman@verma.com',
      status: 'active',
    })
  })

  it('renders member table with member code, phone, and walk-in indicator', async () => {
    vi.spyOn(api, 'request').mockResolvedValue(mockList([sampleMember]))
    renderMembers()

    expect(await screen.findByText('Vikram Malhotra')).toBeDefined()
    expect(screen.getByText('MEM-0001')).toBeDefined()
    expect(screen.getByText('+91 9876543210')).toBeDefined()
    expect(screen.getByText('Walk-in')).toBeDefined()
  })

  it('searches members and filters by status', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(mockList([sampleMember]))
    renderMembers()

    await screen.findByText('Vikram Malhotra')

    // Search query
    const searchInput = screen.getByRole('textbox', { name: 'Search members' })
    fireEvent.change(searchInput, { target: { value: 'Vikram' } })
    fireEvent.submit(searchInput.closest('form')!)

    await waitFor(() => {
      const lastCall = request.mock.calls[request.mock.calls.length - 1]
      expect(lastCall[0]).toContain('q=Vikram')
    })

    // Status filter
    const statusSelect = screen.getByLabelText('Filter members by status')
    fireEvent.change(statusSelect, { target: { value: 'blocked' } })

    await waitFor(() => {
      const lastCall = request.mock.calls[request.mock.calls.length - 1]
      expect(lastCall[0]).toContain('status=blocked')
    })
  })

  it('opens member details modal and allows toggling status', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(mockList([sampleMember]))
    renderMembers()

    fireEvent.click(await screen.findByRole('button', { name: 'View details for Vikram Malhotra' }))

    const dialog = screen.getByRole('dialog', { name: 'Vikram Malhotra' })
    expect(within(dialog).getByText('MEM-0001')).toBeDefined()
    expect(within(dialog).getByText(/\+91 9876543210/)).toBeDefined()
    expect(within(dialog).getByText(/Focus on strength training/i)).toBeDefined()

    // Status button to deactivate
    const deactivateBtn = within(dialog).getByRole('button', { name: /Deactivate/i })
    request.mockResolvedValueOnce({ ...sampleMember, status: 'inactive' })
    fireEvent.click(deactivateBtn)

    await screen.findByText('Member marked as inactive.')
  })

  it('trainer has read-only view without registration button', async () => {
    setupClubContext(trainerMembership)
    vi.spyOn(api, 'request').mockResolvedValue(mockList([sampleMember]))
    renderMembers()

    await screen.findByText('Vikram Malhotra')
    expect(screen.queryByRole('button', { name: /^Register member$/i })).toBeNull()
    expect(screen.getByText(/You can search and view member profiles with trainer access/i)).toBeDefined()
  })

  it('validates form requirements before submission', async () => {
    vi.spyOn(api, 'request').mockResolvedValue(mockList([]))
    renderMembers()

    await screen.findByText('Your member directory is empty.')
    fireEvent.click(screen.getByRole('button', { name: /^Register member$/i }))

    const dialog = screen.getByRole('dialog', { name: 'Register new member' })
    fireEvent.change(within(dialog).getByLabelText('Full name'), { target: { value: 'Test User' } })
    fireEvent.change(within(dialog).getByLabelText('Phone number'), { target: { value: '123' } })

    fireEvent.click(within(dialog).getByRole('button', { name: 'Register member' }))

    await screen.findByText('Please enter a valid phone number (at least 7 digits).')
  })
})

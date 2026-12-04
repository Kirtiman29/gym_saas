import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router'
import Admin from '../pages/Admin'
import AdminGymDetails from '../pages/AdminGymDetails'
import AdminAudit from '../pages/AdminAudit'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'

const gym = {id: 7, name: 'Gold Gym', address: 'Delhi', phone: '1234567890', email: 'gym@example.com', logo_url: null, status: 'suspended'}
const owner = {id: 9, full_name: 'Gym Owner', email: 'owner@example.com', is_active: true, is_email_verified: true, membership_active: false}
const plan = {id: 1, gym_id: 7, name: 'Monthly Fitness', description: 'Full gym access', price: '1500.25', currency: 'INR', duration_value: 1, duration_unit: 'months', is_active: false}
const entry = {id: 20, actor_id: 9, actor_name: 'Gym Owner', gym_id: 7, gym_name: 'Gold Gym', event: 'plan.created', created_at: '2026-10-27T12:00:00Z'}
const listing = <T,>(items: T[], total = items.length) => ({items, total, offset: 0, limit: 20})

beforeEach(() => {
  vi.restoreAllMocks()
  HTMLDialogElement.prototype.showModal = function () { this.setAttribute('open', '') }
  vi.spyOn(Clubs, 'useClubs').mockReturnValue({clubs: [], selected: null, loading: false, error: '', select: vi.fn(), reload: vi.fn()})
})
afterEach(() => {cleanup(); vi.restoreAllMocks()})

function details() {render(<MemoryRouter initialEntries={['/admin/gyms/7']}><Routes><Route path="/admin/gyms/:id" element={<AdminGymDetails />} /></Routes></MemoryRouter>)}

describe('Platform administration', () => {
  it('shows counts and reloads them after a confirmed status change', async () => {
    let changed = false
    const request = vi.spyOn(api, 'request').mockImplementation(async (url, init) => {
      if (init?.method === 'PATCH') { changed = true; return {...gym, status: 'active'} }
      if (url === '/admin/overview') return {total: 1, active: changed ? 1 : 0, inactive: 0, suspended: changed ? 0 : 1}
      return [{...gym, status: changed ? 'active' : 'suspended'}]
    })
    render(<MemoryRouter><Admin /></MemoryRouter>)
    expect((await screen.findByRole('link', {name: 'Gold Gym'})).getAttribute('href')).toBe('/admin/gyms/7')
    const counts = screen.getByRole('region', {name: 'Platform gym counts'})
    await waitFor(() => expect(within(counts).getByText('Active gyms').closest('.stat-card')?.textContent).toContain('0'))
    fireEvent.change(screen.getByLabelText('Change status for Gold Gym'), {target: {value: 'active'}})
    expect(request.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(false)
    fireEvent.click(screen.getByRole('button', {name: 'Confirm change'}))
    await waitFor(() => expect(within(counts).getByText('Active gyms').closest('.stat-card')?.textContent).toContain('1'))
    expect(within(counts).getByText('Suspended gyms').closest('.stat-card')?.textContent).toContain('0')
  })

  it('shows owners and read-only plans of a suspended gym with filters and pagination', async () => {
    const request = vi.spyOn(api, 'request').mockImplementation(async url => url === '/admin/gyms/7' ? {...gym, owners: [owner]} : listing([plan], 12))
    details()
    await screen.findByText('Monthly Fitness')
    expect(screen.getByText('owner@example.com')).toBeDefined()
    expect(screen.getByText('Read-only')).toBeDefined()
    expect(screen.getByText('₹1,500.25')).toBeDefined()
    expect(screen.queryByRole('button', {name: /edit|create|deactivate/i})).toBeNull()
    expect(screen.getByRole('link', {name: /this gym's audit history/}).getAttribute('href')).toBe('/admin/audit?gym_id=7')
    fireEvent.click(screen.getByRole('button', {name: 'Next page'}))
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('offset=10'))).toBe(true))
    fireEvent.change(screen.getByLabelText('Plan status'), {target: {value: 'false'}})
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('offset=0') && url.includes('is_active=false'))).toBe(true))
    fireEvent.change(screen.getByLabelText('Search plans'), {target: {value: 'Monthly'}})
    fireEvent.click(screen.getByRole('button', {name: 'Search'}))
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('q=Monthly'))).toBe(true))
    expect(request.mock.calls.every(([, init]) => !init?.method)).toBe(true)
  })

  it('offers retry after details fail, then handles empty owners and plans', async () => {
    const request = vi.spyOn(api, 'request').mockRejectedValueOnce(new Error('Gym not found'))
    details()
    await screen.findByText('Gym not found')
    request.mockImplementation(async url => url === '/admin/gyms/7' ? {...gym, owners: []} : listing([]))
    fireEvent.click(screen.getByRole('button', {name: 'Try again'}))
    await screen.findByText('No owner is assigned to this gym.')
    await screen.findByText('No plans found.')
  })

  it('filters audit events and resets pagination when applying or clearing filters', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing([entry], 22))
    render(<MemoryRouter initialEntries={['/admin/audit?gym_id=7']}><AdminAudit /></MemoryRouter>)
    await screen.findByText('plan.created')
    expect(request.mock.calls[0][0]).toContain('gym_id=7')
    expect(screen.getByText('27/10/2026, 12:00:00')).toBeDefined()
    fireEvent.click(screen.getByRole('button', {name: 'Next page'}))
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('offset=20'))).toBe(true))
    fireEvent.change(screen.getByLabelText('Actor ID'), {target: {value: '9'}})
    fireEvent.change(screen.getByLabelText('Event contains'), {target: {value: 'plan.'}})
    fireEvent.change(screen.getByLabelText('From date (UTC)'), {target: {value: '2026-10-01'}})
    fireEvent.click(screen.getByRole('button', {name: 'Apply filters'}))
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('offset=0') && url.includes('actor_id=9') && url.includes('date_from=2026-10-01') && url.includes('event=plan.'))).toBe(true))
    fireEvent.click(screen.getByRole('button', {name: 'Clear filters'}))
    await waitFor(() => expect(request.mock.calls.at(-1)?.[0]).toBe('/admin/audit-logs?offset=0&limit=20'))
  })

  it('renders events without actor/gym references and empty filtered history', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing([{...entry, actor_id: null, actor_name: null, gym_id: null, gym_name: null}]))
    render(<MemoryRouter><AdminAudit /></MemoryRouter>)
    await screen.findByText('System / unavailable')
    expect(screen.getByText('No gym / unavailable')).toBeDefined()
    request.mockResolvedValue(listing([]))
    fireEvent.change(screen.getByLabelText('Event contains'), {target: {value: 'none'}})
    fireEvent.click(screen.getByRole('button', {name: 'Apply filters'}))
    await screen.findByText('No events found.')
  })

  it('shows audit request errors and supports retry', async () => {
    const request = vi.spyOn(api, 'request').mockRejectedValue(new Error('Cannot load history'))
    render(<MemoryRouter><AdminAudit /></MemoryRouter>)
    await screen.findByText('Cannot load history')
    request.mockResolvedValue(listing([entry]))
    fireEvent.click(screen.getByRole('button', {name: 'Try again'}))
    await screen.findByText('plan.created')
  })
})

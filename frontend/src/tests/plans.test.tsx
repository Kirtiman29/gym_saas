import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Plans from '../pages/Plans'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'
import type { Membership, MembershipPlan, PlanList } from '../lib/types'

const membership: Membership = {gym: {id: 7, name: 'Gold Gym', address: null, phone: null, email: null, logo_url: null, status: 'active'}, role: 'owner'}
const plan: MembershipPlan = {id: 11, gym_id: 7, name: 'Monthly Fitness', description: 'Gym floor access', price: '1500.25', currency: 'INR', duration_value: 1, duration_unit: 'months', is_active: true, created_at: '2026-10-27T00:00:00', updated_at: '2026-10-27T00:00:00'}
const listing = (items = [plan], total = items.length): PlanList => ({items, total, offset: 0, limit: 9})
function context(value: Membership | null = membership) {
  vi.spyOn(Clubs, 'useClubs').mockReturnValue({clubs: value ? [value] : [], selected: value, loading: false, error: '', select: vi.fn(), reload: vi.fn()})
}
function mount() {return render(<MemoryRouter><Plans/></MemoryRouter>)}

beforeEach(() => {
  vi.restoreAllMocks()
  // jsdom does not provide native modal behavior.
  HTMLDialogElement.prototype.showModal = function () {this.setAttribute('open', '')}
  context()
})
afterEach(() => {cleanup(); vi.restoreAllMocks()})

describe('Membership plans', () => {
  it('creates a monthly plan with exact price and refreshes the list', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing([]))
    mount()
    await screen.findByText('Your first plan starts here.')
    fireEvent.click(screen.getByRole('button', {name: /^Create plan$/}))
    const dialog = screen.getByRole('dialog', {name: 'Create membership plan'})
    fireEvent.change(within(dialog).getByLabelText('Plan name'), {target: {value: 'Monthly Fitness'}})
    fireEvent.change(within(dialog).getByLabelText('Price (INR)'), {target: {value: '1500.25'}})
    request.mockResolvedValueOnce(plan).mockResolvedValue(listing())
    fireEvent.click(within(dialog).getByRole('button', {name: 'Create plan'}))
    await screen.findByText('Membership plan created.')
    const call = request.mock.calls.find(([, init]) => init?.method === 'POST')!
    expect(call[0]).toBe('/gyms/7/plans')
    expect(JSON.parse(String(call[1]?.body))).toMatchObject({name: 'Monthly Fitness', price: '1500.25', duration_value: 1, duration_unit: 'months'})
    expect(await screen.findByText('Monthly Fitness')).toBeDefined()
  })

  it('edits a custom fixed-day plan without converting it to months', async () => {
    const custom = {...plan, duration_value: 45, duration_unit: 'days' as const}
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing([custom]))
    mount()
    fireEvent.click(await screen.findByRole('button', {name: 'Edit Monthly Fitness'}))
    const dialog = screen.getByRole('dialog')
    expect((within(dialog).getByLabelText('Duration') as HTMLSelectElement).value).toBe('custom')
    fireEvent.change(within(dialog).getByLabelText('Duration value'), {target: {value: '60'}})
    request.mockResolvedValueOnce({...custom, duration_value: 60}).mockResolvedValue(listing([{...custom, duration_value: 60}]))
    fireEvent.click(within(dialog).getByRole('button', {name: 'Save changes'}))
    await screen.findByText('Plan updated successfully.')
    const call = request.mock.calls.find(([, init]) => init?.method === 'PATCH')!
    expect(JSON.parse(String(call[1]?.body))).toMatchObject({duration_value: 60, duration_unit: 'days'})
  })

  it('requires confirmation to deactivate and supports reactivation', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing())
    mount()
    fireEvent.click(await screen.findByRole('button', {name: 'Deactivate Monthly Fitness'}))
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', {name: 'Cancel'}))
    expect(request.mock.calls.some(([, init]) => init?.method === 'PATCH')).toBe(false)
    fireEvent.click(screen.getByRole('button', {name: 'Deactivate Monthly Fitness'}))
    request.mockResolvedValueOnce({...plan, is_active: false}).mockResolvedValue(listing([{...plan, is_active: false}]))
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', {name: 'Deactivate plan'}))
    await screen.findByRole('button', {name: 'Activate Monthly Fitness'})
    fireEvent.click(screen.getByRole('button', {name: 'Activate Monthly Fitness'}))
    request.mockResolvedValueOnce(plan).mockResolvedValue(listing())
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', {name: 'Activate plan'}))
    await screen.findByText('Monthly Fitness is now active.')
    const patches = request.mock.calls.filter(([, init]) => init?.method === 'PATCH')
    expect(patches.map(([, init]) => JSON.parse(String(init?.body)))).toEqual([{is_active: false}, {is_active: true}])
  })

  it('shows backend errors while preserving form input', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing())
    mount()
    fireEvent.click(await screen.findByRole('button', {name: 'Edit Monthly Fitness'}))
    request.mockRejectedValueOnce(new Error('A plan with this name already exists in this gym'))
    fireEvent.click(within(screen.getByRole('dialog')).getByRole('button', {name: 'Save changes'}))
    await screen.findByText('A plan with this name already exists in this gym')
    expect((screen.getByLabelText('Plan name') as HTMLInputElement).value).toBe('Monthly Fitness')
  })

  it('filters and paginates using the selected gym', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing([plan], 20))
    mount()
    await screen.findByText('Monthly Fitness')
    fireEvent.click(screen.getByRole('button', {name: 'Next plans page'}))
    await waitFor(() => expect(request.mock.calls.some(([url]) => url.includes('offset=9'))).toBe(true))
    fireEvent.change(screen.getByRole('combobox', {name: 'Filter plans by status'}), {target: {value: 'inactive'}})
    await waitFor(() => expect(request.mock.calls.at(-1)?.[0]).toContain('is_active=false'))
    expect(request.mock.calls.at(-1)?.[0]).toContain('offset=0')
    fireEvent.change(screen.getByLabelText('Search membership plans'), {target: {value: 'Gold'}})
    fireEvent.click(screen.getByRole('button', {name: 'Search plans'}))
    await waitFor(() => expect(request.mock.calls.at(-1)?.[0]).toContain('q=Gold'))
  })

  it('hides mutations for nonowners and blocks suspended gyms', async () => {
    context({...membership, role: 'trainer'})
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing())
    const view = mount()
    await screen.findByText('Monthly Fitness')
    expect(screen.queryByRole('button', {name: /^Create plan$/})).toBeNull()
    expect(screen.queryByRole('button', {name: 'Edit Monthly Fitness'})).toBeNull()
    expect(screen.queryByRole('button', {name: 'Deactivate Monthly Fitness'})).toBeNull()
    view.unmount(); request.mockClear()
    context({...membership, gym: {...membership.gym, status: 'suspended'}})
    mount()
    expect(screen.getByText('This gym is suspended.')).toBeDefined()
    expect(request).not.toHaveBeenCalled()
  })

  it('resets plan data when switching gyms', async () => {
    const request = vi.spyOn(api, 'request').mockResolvedValue(listing())
    const view = mount()
    await screen.findByText('Monthly Fitness')
    context({...membership, gym: {...membership.gym, id: 8, name: 'Second Gym'}})
    request.mockResolvedValue(listing([]))
    view.rerender(<MemoryRouter><Plans/></MemoryRouter>)
    await screen.findByText('Your first plan starts here.')
    expect(request.mock.calls.at(-1)?.[0]).toContain('/gyms/8/plans')
    expect(screen.queryByText('Monthly Fitness')).toBeNull()
  })
})

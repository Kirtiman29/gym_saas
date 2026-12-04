import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Payments from '../pages/Payments'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'
import type {
  DueItem,
  DueList,
  FinancialSummary,
  Member,
  MemberList,
  MemberMembership,
  Membership,
  MembershipList,
  Payment,
  PaymentList,
  ReceiptDetail,
} from '../lib/types'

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

const sampleSummary: FinancialSummary = {
  today_collection: '12000.00',
  this_month_collection: '85000.00',
  total_outstanding_dues: '6500.00',
  total_collected: '250000.00',
  by_method: {
    cash: '50000.00',
    upi: '150000.00',
    card: '50000.00',
  },
}

const samplePayment1: Payment = {
  id: 1001,
  gym_id: 5,
  member_id: 101,
  membership_id: 501,
  collected_by_user_id: 1,
  receipt_number: 'REC-0001',
  amount_paid: '5000.00',
  total_amount: '5000.00',
  balance_due: '0.00',
  payment_method: 'upi',
  payment_status: 'paid',
  payment_date: '2026-10-27',
  transaction_reference: 'UPI1234567890',
  notes: 'Quarterly fee full payment',
  created_at: '2026-10-27T10:00:00',
  updated_at: '2026-10-27T10:00:00',
  member_name: 'Pooja Sharma',
  member_code: 'MEM-0001',
  plan_name: 'Quarterly Platinum',
  collector_name: 'Owner Admin',
}

const samplePayment2: Payment = {
  id: 1002,
  gym_id: 5,
  member_id: 102,
  membership_id: 502,
  collected_by_user_id: 1,
  receipt_number: 'REC-0002',
  amount_paid: '2500.00',
  total_amount: '5000.00',
  balance_due: '2500.00',
  payment_method: 'cash',
  payment_status: 'partial',
  payment_date: '2026-10-27',
  transaction_reference: null,
  notes: 'Part payment received',
  created_at: '2026-10-27T11:00:00',
  updated_at: '2026-10-27T11:00:00',
  member_name: 'Rohit Verma',
  member_code: 'MEM-0002',
  plan_name: 'Quarterly Platinum',
  collector_name: 'Owner Admin',
}

const samplePaymentsList: PaymentList = {
  items: [samplePayment1, samplePayment2],
  total: 2,
  offset: 0,
  limit: 15,
}

const sampleDueItem: DueItem = {
  membership_id: 502,
  member_id: 102,
  member_name: 'Rohit Verma',
  member_code: 'MEM-0002',
  phone: '+91 9876501111',
  plan_name: 'Quarterly Platinum',
  validity_period: '2026-10-01 to 2026-12-31',
  agreed_price: '5000.00',
  total_paid: '2500.00',
  balance_due: '2500.00',
  latest_payment_date: '2026-10-27',
  status: 'active',
}

const sampleDuesList: DueList = {
  items: [sampleDueItem],
  total_members_count: 1,
  total_dues_amount: '2500.00',
}

const sampleReceipt: ReceiptDetail = {
  payment: samplePayment1,
  gym: {
    id: 5,
    name: 'Aurum Club',
    address: '123 Park Avenue, Mumbai',
    phone: '9998887770',
    email: 'aurum@club.com',
  },
  member: {
    id: 101,
    full_name: 'Pooja Sharma',
    member_code: 'MEM-0001',
    phone: '+91 9876543210',
    email: 'pooja@example.com',
  },
  membership_plan_name: 'Quarterly Platinum',
  validity_period: '2026-10-01 to 2026-12-31',
  collector_name: 'Owner Admin',
}

const sampleMemberList: MemberList = {
  stats: {
    total: 1,
    active: 1,
    inactive: 0,
    blocked: 0,
  },
  items: [
    {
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
      emergency_contact_name: null,
      emergency_contact_phone: null,
      address: null,
      photo_url: null,
      status: 'active',
      notes: null,
      created_at: '2026-10-27T10:00:00',
      updated_at: '2026-10-27T10:00:00',
    },
  ],
  total: 1,
  offset: 0,
  limit: 100,
}

const sampleMemberMemberships: MembershipList = {
  items: [
    {
      id: 501,
      gym_id: 5,
      member_id: 101,
      plan_id: 201,
      plan_name_snapshot: 'Quarterly Platinum',
      agreed_price: '5000.00',
      currency: 'INR',
      start_date: '2026-10-01',
      end_date: '2026-12-31',
      status: 'active',
      frozen_at: null,
      freeze_reason: null,
      cancellation_reason: null,
      notes: null,
      created_at: '2026-10-01T10:00:00',
      updated_at: '2026-10-01T10:00:00',
      days_remaining: 65,
      is_expiring_soon: false,
    },
  ],
  total: 1,
  offset: 0,
  limit: 50,
}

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

function renderPayments() {
  return render(
    <MemoryRouter>
      <Payments />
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
})

describe('Payments & Receipts Suite (Part 4)', () => {
  it('renders top 4 financial metric cards and transactions list', async () => {
    vi.spyOn(api, 'request').mockImplementation((url) => {
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    // Page title
    expect(screen.getByRole('heading', { level: 1, name: /fees, collections & receipts/i })).toBeDefined()

    // Financial Metric Cards
    await waitFor(() => {
      expect(screen.getByText("TODAY'S COLLECTION")).toBeDefined()
      expect(screen.getByText(/12,000.00/)).toBeDefined()
      expect(screen.getByText("THIS MONTH'S REVENUE")).toBeDefined()
      expect(screen.getByText(/85,000.00/)).toBeDefined()
      expect(screen.getByText('OUTSTANDING DUES')).toBeDefined()
      expect(screen.getByText(/6,500.00/)).toBeDefined()
      expect(screen.getByText('ALL-TIME COLLECTED')).toBeDefined()
      expect(screen.getByText(/2,50,000.00/)).toBeDefined()
    })

    // Transactions table
    expect(screen.getByText('REC-0001')).toBeDefined()
    expect(screen.getByText('Pooja Sharma')).toBeDefined()
    expect(screen.getByText('REC-0002')).toBeDefined()
    expect(screen.getByText('Rohit Verma')).toBeDefined()
  })

  it('switches between Transactions and Outstanding Dues Tracker tabs', async () => {
    vi.spyOn(api, 'request').mockImplementation((url) => {
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    await waitFor(() => {
      expect(screen.getByText('REC-0001')).toBeDefined()
    })

    // Switch to Outstanding Dues Tracker tab
    const duesTabBtn = screen.getByRole('button', { name: /outstanding dues tracker/i })
    fireEvent.click(duesTabBtn)

    // Dues table should be visible
    await waitFor(() => {
      expect(screen.getByText('Pending Balance Dues')).toBeDefined()
      expect(screen.getByText('Rohit Verma')).toBeDefined()
      expect(screen.getByText('MEM-0002')).toBeDefined()
      expect(screen.getByRole('button', { name: /collect due/i })).toBeDefined()
    })

    // Switch back to Transactions tab
    const transTabBtn = screen.getByRole('button', { name: /all transactions/i })
    fireEvent.click(transTabBtn)

    await waitFor(() => {
      expect(screen.getByText('REC-0001')).toBeDefined()
    })
  })

  it('opens record payment modal and successfully records a payment', async () => {
    const postSpy = vi.fn().mockResolvedValue(samplePayment1)

    vi.spyOn(api, 'request').mockImplementation((url, opts) => {
      if (typeof url === 'string' && url.includes('/payments') && opts?.method === 'POST') {
        return postSpy(url, opts)
      }
      if (typeof url === 'string' && url.includes('/members?')) {
        return Promise.resolve(sampleMemberList)
      }
      if (typeof url === 'string' && url.includes('/memberships?')) {
        return Promise.resolve(sampleMemberMemberships)
      }
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/receipt')) {
        return Promise.resolve(sampleReceipt)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    await waitFor(() => {
      expect(screen.getByRole('button', { name: /record payment/i })).toBeDefined()
    })

    fireEvent.click(screen.getByRole('button', { name: /record payment/i }))

    // Modal opens
    await waitFor(() => {
      expect(screen.getByRole('heading', { level: 2, name: /record fee payment/i })).toBeDefined()
    })

    // Fill in amount
    const amountInput = screen.getByLabelText(/amount paid now/i)
    fireEvent.change(amountInput, { target: { value: '5000' } })

    // Submit form
    const submitBtn = screen.getByRole('button', { name: /record payment & generate receipt/i }) as HTMLButtonElement
    expect(submitBtn.disabled).toBe(false)
    fireEvent.click(submitBtn)

    await waitFor(() => {
      expect(postSpy).toHaveBeenCalledTimes(1)
    })

    const [, callOpts] = postSpy.mock.calls[0]
    const parsedBody = JSON.parse(callOpts.body)
    expect(parsedBody.amount_paid).toBe(5000)
  })

  it('collects outstanding due and generates receipt', async () => {
    const collectSpy = vi.fn().mockResolvedValue({
      ...samplePayment2,
      amount_paid: '2500.00',
      balance_due: '0.00',
      payment_status: 'paid',
    })

    vi.spyOn(api, 'request').mockImplementation((url, opts) => {
      if (typeof url === 'string' && url.includes('/collect-due') && opts?.method === 'POST') {
        return collectSpy(url, opts)
      }
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/receipt')) {
        return Promise.resolve(sampleReceipt)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    // Switch to Dues tab
    await waitFor(() => {
      expect(screen.getByRole('button', { name: /outstanding dues tracker/i })).toBeDefined()
    })
    fireEvent.click(screen.getByRole('button', { name: /outstanding dues tracker/i }))

    // Click "Collect Due"
    await waitFor(() => {
      expect(screen.getByRole('button', { name: /collect due/i })).toBeDefined()
    })
    fireEvent.click(screen.getByRole('button', { name: /collect due/i }))

    // Collect Due modal opens
    await waitFor(() => {
      expect(screen.getByRole('heading', { level: 2, name: /collect due · rohit verma/i })).toBeDefined()
    })

    // Submit collection
    const settleBtn = screen.getByRole('button', { name: /confirm collection & generate receipt/i })
    fireEvent.click(settleBtn)

    await waitFor(() => {
      expect(collectSpy).toHaveBeenCalledTimes(1)
    })

    const [, callOpts] = collectSpy.mock.calls[0]
    const parsed = JSON.parse(callOpts.body)
    expect(parsed.membership_id).toBe(502)
    expect(parsed.amount_paid).toBe(2500)
  })

  it('renders official receipt modal with print trigger', async () => {
    const printSpy = vi.spyOn(window, 'print').mockImplementation(() => {})

    vi.spyOn(api, 'request').mockImplementation((url) => {
      if (typeof url === 'string' && url.includes('/receipt')) {
        return Promise.resolve(sampleReceipt)
      }
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    await waitFor(() => {
      expect(screen.getAllByTitle('View Official Receipt').length).toBeGreaterThan(0)
    })

    // Click first row's "Receipt" button
    const receiptBtns = screen.getAllByTitle('View Official Receipt')
    fireEvent.click(receiptBtns[0])

    // Official Receipt modal should open
    await waitFor(() => {
      expect(screen.getByRole('heading', { level: 2, name: /official receipt/i })).toBeDefined()
      expect(screen.getByText('FEE RECEIPT')).toBeDefined()
      expect(screen.getByText('BILLED TO MEMBER')).toBeDefined()
      expect(screen.getAllByText('Quarterly Platinum').length).toBeGreaterThanOrEqual(1)
      expect(screen.getByRole('button', { name: /print \/ save pdf/i })).toBeDefined()
    })

    // Test print button trigger
    fireEvent.click(screen.getByRole('button', { name: /print \/ save pdf/i }))
    expect(printSpy).toHaveBeenCalledTimes(1)
  })

  it('trainer has read-only access without record payment buttons', async () => {
    setupClubContext(trainerMembership)

    vi.spyOn(api, 'request').mockImplementation((url) => {
      if (typeof url === 'string' && url.includes('/analytics/summary')) {
        return Promise.resolve(sampleSummary)
      }
      if (typeof url === 'string' && url.includes('/dues/list')) {
        return Promise.resolve(sampleDuesList)
      }
      if (typeof url === 'string' && url.includes('/payments')) {
        return Promise.resolve(samplePaymentsList)
      }
      return Promise.reject(new Error(`Unhandled URL: ${url}`))
    })

    renderPayments()

    await waitFor(() => {
      expect(screen.getByText(/you have read-only view access to receipts/i)).toBeDefined()
    })

    // "Record payment" button should NOT be present
    expect(screen.queryByRole('button', { name: /record payment/i })).toBeNull()

    // Switch to Dues tab - "Collect Due" button should NOT be present for trainer
    fireEvent.click(screen.getByRole('button', { name: /outstanding dues tracker/i }))
    await waitFor(() => {
      expect(screen.getByText('Rohit Verma')).toBeDefined()
    })
    expect(screen.queryByRole('button', { name: /collect due/i })).toBeNull()
  })
})

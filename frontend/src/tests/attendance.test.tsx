import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import Attendance from '../pages/Attendance'
import { api } from '../lib/api'
import * as Clubs from '../context/ClubContext'
import type {
  AbsenteeMemberItem,
  AttendanceAnalyticsSummary,
  AttendanceList,
  AttendanceRecord,
  LiveFloorSummary,
  MemberDigitalPass,
  Membership,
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

const sampleAnalytics: AttendanceAnalyticsSummary = {
  today_checkins: 42,
  currently_on_floor: 18,
  avg_duration_minutes: 54,
  month_total_visits: 620,
  absentee_7_days_count: 5,
  peak_hours_description: '06:00 PM - 08:30 PM',
}

const sampleLiveFloor: LiveFloorSummary = {
  currently_inside_count: 2,
  crowd_level: 'moderate',
  items: [
    {
      attendance_id: 1,
      member_id: 101,
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      member_phone: '+91 9876543210',
      member_photo_url: null,
      check_in_time: '2026-10-27T08:30:00',
      minutes_inside: 45,
      plan_name: 'Quarterly Platinum',
      membership_status: 'active',
      membership_is_expiring_soon: false,
      balance_due: '0.00',
      punch_source: 'desk_manual',
    },
    {
      attendance_id: 2,
      member_id: 102,
      member_name: 'Rohit Verma',
      member_code: 'MEM-0002',
      member_phone: '+91 9876501111',
      member_photo_url: null,
      check_in_time: '2026-10-27T08:50:00',
      minutes_inside: 25,
      plan_name: 'Quarterly Platinum',
      membership_status: 'active',
      membership_is_expiring_soon: true,
      balance_due: '2500.00',
      punch_source: 'member_app_qr',
    },
  ],
}

const sampleLogsResult: AttendanceList = {
  items: [
    {
      id: 1,
      gym_id: 5,
      member_id: 101,
      membership_id: 501,
      check_in_time: '2026-10-27T08:30:00',
      check_out_time: null,
      attendance_date: '2026-10-27',
      duration_minutes: null,
      punch_source: 'desk_manual',
      status: 'inside',
      notes: null,
      recorded_by_user_id: 1,
      created_at: '2026-10-27T08:30:00',
      updated_at: '2026-10-27T08:30:00',
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      member_phone: '+91 9876543210',
      member_photo_url: null,
      plan_name: 'Quarterly Platinum',
      recorder_name: 'Owner Admin',
      membership_status: 'active',
      membership_days_remaining: 65,
      membership_is_expiring_soon: false,
      balance_due: '0.00',
    },
    {
      id: 3,
      gym_id: 5,
      member_id: 103,
      membership_id: 503,
      check_in_time: '2026-10-27T06:00:00',
      check_out_time: '2026-10-27T07:15:00',
      attendance_date: '2026-10-27',
      duration_minutes: 75,
      punch_source: 'staff_scan',
      status: 'completed',
      notes: 'Cardio + Legs session',
      recorded_by_user_id: 1,
      created_at: '2026-10-27T06:00:00',
      updated_at: '2026-10-27T07:15:00',
      member_name: 'Aman Patel',
      member_code: 'MEM-0003',
      member_phone: '+91 9876502222',
      member_photo_url: null,
      plan_name: 'Annual Gold',
      recorder_name: 'Owner Admin',
      membership_status: 'active',
      membership_days_remaining: 200,
      membership_is_expiring_soon: false,
      balance_due: '0.00',
    },
  ],
  total: 2,
  offset: 0,
  limit: 15,
}

const sampleAbsentees: AbsenteeMemberItem[] = [
  {
    member_id: 104,
    member_name: 'Kavita Singh',
    member_code: 'MEM-0004',
    phone: '+91 9876599999',
    email: null,
    photo_url: null,
    plan_name: 'Monthly Pro',
    membership_status: 'active',
    last_visit_date: '2026-10-15',
    days_since_last_visit: 12,
  },
]

const sampleDigitalPass: MemberDigitalPass = {
  qr_image: 'data:image/svg+xml;base64,PHN2Zy8+',
  member_id: 101,
  member_code: 'MEM-0001',
  full_name: 'Pooja Sharma',
  photo_url: null,
  gym_name: 'Aurum Club',
  gym_logo_url: null,
  plan_name: 'Quarterly Platinum',
  valid_until: '2026-12-31',
  membership_status: 'active',
  balance_due: '0.00',
  qr_data: 'AURUM:5:MEM-0001:101',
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

function renderAttendance() {
  return render(
    <MemoryRouter>
      <Attendance />
    </MemoryRouter>
  )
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

describe('Attendance Tracking & Punch Logs Suite (Part 5)', () => {
  it('renders top 4 attendance KPI metric cards and live occupancy summary', async () => {
    setupClubContext(ownerMembership)

    const requestSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/attendance/analytics')) {
        return sampleAnalytics
      }
      if (path.includes('/attendance/live')) {
        return sampleLiveFloor
      }
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByText("TODAY'S CHECK-INS")).toBeDefined()
    })

    expect(screen.getByText('42')).toBeDefined()
    expect(screen.getByText('18')).toBeDefined()
    expect(screen.getByText('54')).toBeDefined()
    expect(screen.getByText('620')).toBeDefined()
    expect(screen.getByText('(moderate crowd)')).toBeDefined()

    expect(requestSpy).toHaveBeenCalled()
  })

  it('performs Kiosk fast punch submission and displays instant flash alert', async () => {
    setupClubContext(ownerMembership)

    const punchedInRecord: AttendanceRecord = {
      id: 10,
      gym_id: 5,
      member_id: 101,
      membership_id: 501,
      check_in_time: new Date().toISOString(),
      check_out_time: null,
      attendance_date: new Date().toISOString().slice(0, 10),
      duration_minutes: null,
      punch_source: 'desk_manual',
      status: 'inside',
      notes: null,
      recorded_by_user_id: 1,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
      member_name: 'Pooja Sharma',
      member_code: 'MEM-0001',
      member_phone: '+91 9876543210',
      member_photo_url: null,
      plan_name: 'Quarterly Platinum',
      recorder_name: 'Owner Admin',
      membership_status: 'active',
      membership_days_remaining: 65,
      membership_is_expiring_soon: false,
      balance_due: '0.00',
    }

    vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: any) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      if (path.includes('/attendance/quick-toggle') && options?.method === 'POST') {
        return punchedInRecord
      }
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByPlaceholderText(/Type MEM-0001 or phone number…/i)).toBeDefined()
    })

    const input = screen.getByPlaceholderText(/Type MEM-0001 or phone number…/i)
    fireEvent.change(input, { target: { value: 'MEM-0001' } })

    const punchButton = screen.getByRole('button', { name: /Quick Punch/i })
    fireEvent.click(punchButton)

    await waitFor(() => {
      expect(screen.getByText(/Welcome, Pooja Sharma! Punched IN successfully./i)).toBeDefined()
    })
  })

  it('renders Live Floor Roster and allows 1-click punch out', async () => {
    setupClubContext(ownerMembership)

    const punchedOutRecord: AttendanceRecord = {
      ...sampleLogsResult.items[0],
      check_out_time: new Date().toISOString(),
      duration_minutes: 45,
      status: 'completed',
    }

    const requestSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string, options?: any) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      if (path.includes('/punch-out') && options?.method === 'POST') {
        return punchedOutRecord
      }
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByText('Pooja Sharma')).toBeDefined()
    })

    expect(screen.getByText('Rohit Verma')).toBeDefined()
    expect(screen.getByText('45m inside')).toBeDefined()
    expect(screen.getByText('Crowd Level: MODERATE')).toBeDefined()

    const punchOutButtons = screen.getAllByRole('button', { name: /Punch Out/i })
    expect(punchOutButtons.length).toBeGreaterThanOrEqual(1)

    fireEvent.click(punchOutButtons[0])

    await waitFor(() => {
      expect(requestSpy).toHaveBeenCalledWith(
        expect.stringContaining('/punch-out'),
        expect.objectContaining({ method: 'POST' })
      )
    })
  })

  it('switches to Attendance Register tab and filters records by date and status', async () => {
    setupClubContext(ownerMembership)

    const requestSpy = vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      if (path.includes('/attendance?')) return sampleLogsResult
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByText(/Attendance Register/i)).toBeDefined()
    })

    const registerTabBtn = screen.getByRole('button', {
      name: /Attendance Register \(Daily Logs\)/i,
    })
    fireEvent.click(registerTabBtn)

    await waitFor(() => {
      expect(screen.getByText('Aman Patel')).toBeDefined()
    })

    expect(screen.getByText('75m')).toBeDefined()
    expect(screen.getByText('desk manual')).toBeDefined()
    expect(screen.getByText('staff scan')).toBeDefined()

    expect(requestSpy).toHaveBeenCalledWith(expect.stringContaining('/attendance?'))
  })

  it('switches to Absentee Retention Tracker tab and displays WhatsApp and Call actions', async () => {
    setupClubContext(ownerMembership)

    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      if (path.includes('/attendance/absentees')) return sampleAbsentees
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByText(/Absentee Tracker/i)).toBeDefined()
    })

    const absenteeTabBtn = screen.getByRole('button', {
      name: /Absentee Tracker/i,
    })
    fireEvent.click(absenteeTabBtn)

    await waitFor(() => {
      expect(screen.getByText('Kavita Singh')).toBeDefined()
    })

    expect(screen.getByText('12 days absent')).toBeDefined()
    expect(screen.getByText('1 Members At-Risk')).toBeDefined()

    const whatsappLink = screen.getByRole('link', { name: /WhatsApp/i })
    expect(whatsappLink.getAttribute('href')).toContain('wa.me/919876599999')

    const callLink = screen.getByRole('link', { name: /Call/i })
    expect(callLink.getAttribute('href')).toBe('tel:+91 9876599999')
  })

  it('opens Digital ID Pass modal and displays member QR payload', async () => {
    setupClubContext(ownerMembership)

    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      if (path.includes('/digital-pass')) return sampleDigitalPass
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(screen.getByText('Pooja Sharma')).toBeDefined()
    })

    const passButtons = screen.getAllByRole('button', { name: /Pass/i })
    expect(passButtons.length).toBeGreaterThanOrEqual(1)

    fireEvent.click(passButtons[0])

    await waitFor(() => {
      expect(screen.getByText('Digital Gym ID Pass')).toBeDefined()
    })

    expect(screen.getByAltText('Member attendance QR pass').getAttribute('src')).toBe(sampleDigitalPass.qr_image)
    expect(screen.getByText('OFFICIAL MEMBER ACCESS PASS')).toBeDefined()
    expect(screen.getByText('SCAN AT GYM ENTRANCE')).toBeDefined()
    expect(screen.getByRole('button', { name: /Print \/ Save Pass/i })).toBeDefined()
  })

  it('trainer role has read-only access (hides quick punch bar and punch out buttons)', async () => {
    setupClubContext(trainerMembership)

    vi.spyOn(api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/attendance/analytics')) return sampleAnalytics
      if (path.includes('/attendance/live')) return sampleLiveFloor
      return {}
    })

    renderAttendance()

    await waitFor(() => {
      expect(
        screen.getByText(/You have trainer view-only access to live rosters and attendance logs./i)
      ).toBeDefined()
    })

    // Kiosk fast punch input should NOT be present for trainers
    expect(screen.queryByPlaceholderText(/Type MEM-0001 or phone number…/i)).toBeNull()

    // 1-click Punch Out buttons should NOT be present for trainers
    expect(screen.queryByRole('button', { name: /Punch Out/i })).toBeNull()

    // Pass button is still accessible to view credentials
    const passButtons = screen.getAllByRole('button', { name: /Pass/i })
    expect(passButtons.length).toBeGreaterThanOrEqual(1)
  })
})

import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import Workouts from '../pages/Workouts'
import * as AuthContextModule from '../context/AuthContext'
import * as Clubs from '../context/ClubContext'
import * as Api from '../lib/api'
import type {
  Exercise,
  Member,
  MemberList,
  MemberWorkoutAssignment,
  Membership,
  TodayWorkout,
  User,
  WorkoutPlan,
} from '../lib/types'

const mockUser: User = {
  id: 1,
  full_name: 'Vikram Malhotra',
  email: 'vikram@aurumclub.com',
  is_active: true,
  is_email_verified: true,
  is_platform_admin: false,
}

const mockMembership: Membership = {
  gym: {
    id: 1,
    name: 'Aurum Gold Mumbai',
    address: 'Bandra West, Mumbai',
    phone: '9876543210',
    email: 'mumbai@aurumclub.com',
    logo_url: null,
    status: 'active',
  },
  role: 'owner',
}

const sampleExercises: Exercise[] = [
  {
    id: 1,
    gym_id: null,
    name: 'Barbell Bench Press',
    muscle_group: 'chest',
    description: 'Standard flat bench barbell press for chest hypertrophy.',
    secondary_muscles: 'Triceps, Front Delts',
    equipment: 'Barbell & Bench',
    instructions: 'Lower to mid-chest with control, press up.',
    media_url: null,
    is_custom: false,
    setup_steps: [
      'Lie flat on the bench with eyes directly under the bar.',
      'Pinch shoulder blades together and plant feet firmly.',
    ],
    execution_steps: [
      'Unrack the bar and hold over chest.',
      'Lower under control for 2-3 seconds to nipple line.',
      'Press upward forcefully until arms extend.',
    ],
    breathing_pattern: 'Inhale on the eccentric descent; exhale on the concentric press.',
    mind_muscle_cue: 'Imagine bending the barbell inward to engage lats and chest.',
    common_mistakes: [
      'Flaring elbows out to 90 degrees.',
      'Bouncing bar off the ribcage.',
    ],
    muscle_activation: {
      primary: 'Pectoralis Major (Mid/Lower Chest)',
      secondary: ['Anterior Deltoids', 'Triceps Brachii'],
      stabilizers: ['Rotator Cuff', 'Core'],
    },
    created_at: '2026-10-28T10:00:00',
    updated_at: '2026-10-28T10:00:00',
  },
  {
    id: 2,
    gym_id: null,
    name: 'Barbell Back Squat',
    muscle_group: 'legs',
    description: null,
    secondary_muscles: 'Glutes, Hamstrings',
    equipment: 'Squat Rack',
    instructions: 'Descend to parallel, drive up.',
    media_url: null,
    is_custom: false,
    created_at: '2026-10-28T10:00:00',
    updated_at: '2026-10-28T10:00:00',
  },
  {
    id: 3,
    gym_id: 1,
    name: 'Custom Bulgarian Split Squat',
    muscle_group: 'legs',
    description: null,
    secondary_muscles: 'Glutes',
    equipment: 'Dumbbells',
    instructions: 'Rear foot elevated on bench.',
    media_url: null,
    is_custom: true,
    created_at: '2026-10-28T10:00:00',
    updated_at: '2026-10-28T10:00:00',
  },
]

const samplePlans: WorkoutPlan[] = [
  {
    id: 10,
    gym_id: 1,
    created_by_user_id: 1,
    name: 'Hypertrophy Push-Pull-Legs',
    description: '8-week body recomposition protocol',
    goal: 'muscle_building',
    difficulty: 'intermediate',
    duration_weeks: 8,
    is_active: true,
    created_at: '2026-10-28T10:00:00',
    updated_at: '2026-10-28T10:00:00',
    assigned_members_count: 5,
    days: [
      {
        id: 101,
        workout_plan_id: 10,
        day_of_week: 'monday',
        title: 'Push Power',
        is_rest_day: false,
        order_index: 0,
        exercises: [
          {
            id: 1001,
            workout_plan_day_id: 101,
            exercise_id: 1,
            order_index: 0,
            sets: 4,
            reps: '8-10',
            rest_seconds: 90,
            notes: 'Heavy compound set',
            exercise: sampleExercises[0],
          },
        ],
      },
      {
        id: 102,
        workout_plan_id: 10,
        day_of_week: 'tuesday',
        title: 'Legs & Core',
        is_rest_day: false,
        order_index: 1,
        exercises: [
          {
            id: 1002,
            workout_plan_day_id: 102,
            exercise_id: 2,
            order_index: 0,
            sets: 4,
            reps: '6-8',
            rest_seconds: 120,
            notes: 'Deep squat',
            exercise: sampleExercises[1],
          },
        ],
      },
      {
        id: 103,
        workout_plan_id: 10,
        day_of_week: 'wednesday',
        title: 'Rest & Mobility',
        is_rest_day: true,
        order_index: 2,
        exercises: [],
      },
    ],
  },
  {
    id: 20,
    gym_id: 1,
    created_by_user_id: 1,
    name: 'Fat Loss Circuit Shred',
    description: 'High intensity metabolic conditioning',
    goal: 'fat_loss',
    difficulty: 'beginner',
    duration_weeks: 4,
    is_active: true,
    created_at: '2026-10-28T10:00:00',
    updated_at: '2026-10-28T10:00:00',
    assigned_members_count: 2,
    days: [],
  },
]

const sampleAssignments: MemberWorkoutAssignment[] = [
  {
    id: 1,
    gym_id: 1,
    member_id: 101,
    member_name: 'Aarav Patel',
    member_code: 'MEM-001',
    workout_plan_id: 10,
    workout_plan_name: 'Hypertrophy Push-Pull-Legs',
    goal: 'muscle_building',
    difficulty: 'intermediate',
    assigned_by_user_id: 1,
    assigned_by_name: 'Vikram Malhotra',
    start_date: '2026-10-20',
    end_date: '2026-12-15',
    is_active: true,
    notes: 'Aim for weekly weight increases',
    created_at: '2026-10-20T08:00:00',
  },
]

const sampleMembers: Member[] = [
  {
    id: 101,
    gym_id: 1,
    user_id: null,
    member_code: 'MEM-001',
    full_name: 'Aarav Patel',
    phone: '9876500001',
    email: 'aarav@example.com',
    gender: 'male',
    date_of_birth: '1995-04-12',
    joining_date: '2026-01-01',
    emergency_contact_name: null,
    emergency_contact_phone: null,
    address: null,
    photo_url: null,
    status: 'active',
    created_at: '2026-01-01T00:00:00',
    updated_at: '2026-01-01T00:00:00',
    assigned_trainer_id: null,
    notes: null,
  },
]

const sampleTodayWorkout: TodayWorkout = {
  has_active_plan: true,
  member_id: 101,
  member_name: 'Aarav Patel',
  plan_id: 10,
  plan_name: 'Hypertrophy Push-Pull-Legs',
  day_of_week: 'monday',
  is_rest_day: false,
  day_title: 'Push Power',
  exercises: [
    {
      id: 1001,
      workout_plan_day_id: 101,
      exercise_id: 1,
      order_index: 0,
      sets: 4,
      reps: '8-10',
      rest_seconds: 90,
      notes: 'Heavy compound set',
      exercise: sampleExercises[0],
    },
  ],
  is_completed_today: false,
}

describe('Workout Management Engine Suite (Module 10)', () => {
  beforeEach(() => {
    vi.clearAllMocks()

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
      login: vi.fn(),
      logout: vi.fn(),
      reload: vi.fn(),
    })

    vi.spyOn(Clubs, 'useClubs').mockReturnValue({
      clubs: [mockMembership],
      selected: mockMembership,
      select: vi.fn(),
      reload: vi.fn(),
      error: '',
      loading: false,
    })

    vi.spyOn(Api.api, 'request').mockImplementation(async (path: string) => {
      if (path.includes('/workout-plans') && !path.includes('/members')) {
        return { items: samplePlans, total: samplePlans.length }
      }
      if (path.includes('/exercises')) {
        return { items: sampleExercises, total: sampleExercises.length }
      }
      if (path.includes('/workout-assignments')) {
        return { items: sampleAssignments, total: sampleAssignments.length }
      }
      if (path.includes('/members?')) {
        return { items: sampleMembers, total: sampleMembers.length, offset: 0, limit: 100, stats: { total: 1, active: 1, inactive: 0, blocked: 0 } }
      }
      if (path.includes('/today-workout')) {
        return sampleTodayWorkout
      }
      if (path.includes('/workout-logs')) {
        return { items: [], total: 0 }
      }
      return {}
    })
  })

  it('renders top 4 metric KPI cards and routines list', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('TOTAL ROUTINES')).toBeDefined()
      expect(screen.getByText('ACTIVE ASSIGNMENTS')).toBeDefined()
      expect(screen.getByText('EXERCISE CATALOG')).toBeDefined()
      expect(screen.getByText('Hypertrophy Push-Pull-Legs')).toBeDefined()
      expect(screen.getByText('Fat Loss Circuit Shred')).toBeDefined()
    })
  })

  it('filters workout routines by goal and search query', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText('Hypertrophy Push-Pull-Legs')).toBeDefined()
    })

    // Search input
    const searchInput = screen.getByPlaceholderText('Search routine by name...')
    fireEvent.change(searchInput, { target: { value: 'Hypertrophy' } })

    expect(screen.getByText('Hypertrophy Push-Pull-Legs')).toBeDefined()
    expect(screen.queryByText('Fat Loss Circuit Shred')).toBeNull()
  })

  it('switches to Exercise Library tab and filters by muscle group', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText(/Exercise Library/)).toBeDefined()
    })

    // Click Exercise Library tab
    fireEvent.click(screen.getByText(/Exercise Library/))

    await waitFor(() => {
      expect(screen.getByText('Barbell Bench Press')).toBeDefined()
      expect(screen.getByText('Barbell Back Squat')).toBeDefined()
      expect(screen.getByText('Custom Bulgarian Split Squat')).toBeDefined()
    })

    // Click 'Chest' filter pill
    const chestPill = screen.getByRole('button', { name: 'Chest' })
    fireEvent.click(chestPill)

    expect(screen.getByText('Barbell Bench Press')).toBeDefined()
    expect(screen.queryByText('Barbell Back Squat')).toBeNull()
  })

  it('opens Create Workout Plan modal and checks form fields', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByRole('button', { name: /Create Workout Plan/ })).toBeDefined()
    })

    fireEvent.click(screen.getByRole('button', { name: /Create Workout Plan/ }))

    await waitFor(() => {
      expect(screen.getByText('Create Weekly Workout Plan')).toBeDefined()
      expect(screen.getByPlaceholderText(/12-Week Hypertrophy/)).toBeDefined()
      expect(screen.getByText('PLAN OVERVIEW')).toBeDefined()
      expect(screen.getByText(/WEEKLY SCHEDULE SPLIT/)).toBeDefined()
    })
  })

  it('switches to Member Assignments tab and renders trainee records', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText(/Member Assignments/)).toBeDefined()
    })

    fireEvent.click(screen.getByText(/Member Assignments/))

    await waitFor(() => {
      expect(screen.getByText('Aarav Patel')).toBeDefined()
      expect(screen.getByText('MEM-001')).toBeDefined()
      expect(screen.getAllByText('Hypertrophy Push-Pull-Legs').length).toBeGreaterThan(0)
      expect(screen.getByText('Vikram Malhotra')).toBeDefined()
      expect(screen.getByText('Active')).toBeDefined()
    })
  })

  it('opens Member Workout Center modal and displays today schedule', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText(/Member Assignments/)).toBeDefined()
    })

    fireEvent.click(screen.getByText(/Member Assignments/))

    await waitFor(() => {
      expect(screen.getByRole('button', { name: /Today & Logs/ })).toBeDefined()
    })

    fireEvent.click(screen.getByRole('button', { name: /Today & Logs/ }))

    await waitFor(() => {
      expect(screen.getByText(/Aarav Patel's Workout Center/)).toBeDefined()
      expect(screen.getByText(/TODAY'S SCHEDULED SESSION/)).toBeDefined()
      expect(screen.getByText('Push Power')).toBeDefined()
      expect(screen.getByText('Barbell Bench Press')).toBeDefined()
    })
  })

  it('opens Exercise Form & Muscle Activation preview modal from Exercise Library', async () => {
    render(
      <MemoryRouter>
        <Workouts />
      </MemoryRouter>
    )

    await waitFor(() => {
      expect(screen.getByText(/Exercise Library/)).toBeDefined()
    })

    fireEvent.click(screen.getByText(/Exercise Library/))

    await waitFor(() => {
      expect(screen.getAllByRole('button', { name: /Preview Form & Muscle Activation/ }).length).toBeGreaterThan(0)
    })

    fireEvent.click(screen.getAllByRole('button', { name: /Preview Form & Muscle Activation/ })[0])

    await waitFor(() => {
      expect(screen.getByText('Exercise Form & Muscle Activation')).toBeDefined()
      expect(screen.getByText('Target Muscle Impact & Activation')).toBeDefined()
      expect(screen.getAllByText('Pectoralis Major (Mid/Lower Chest)').length).toBeGreaterThan(0)
      expect(screen.getByText('100% Direct Tension')).toBeDefined()
      expect(screen.getByText('Anterior Deltoids')).toBeDefined()
      expect(screen.getByText('Mind-Muscle Connection Cue')).toBeDefined()
      expect(screen.getByText(/"Imagine bending the barbell inward to engage lats and chest."/)).toBeDefined()
      expect(screen.getByText('Biomechanical Execution Guide')).toBeDefined()
      expect(screen.getByText(/Breathing Rhythm:/)).toBeDefined()
      expect(screen.getByText('Common Mistakes & Safety Warnings')).toBeDefined()
      expect(screen.getByText('Flaring elbows out to 90 degrees.')).toBeDefined()
      expect(screen.getByRole('button', { name: 'Got It' })).toBeDefined()
    })

    fireEvent.click(screen.getByRole('button', { name: 'Got It' }))

    await waitFor(() => {
      expect(screen.queryByText('Biomechanical Execution Guide')).toBeNull()
    })
  })
})

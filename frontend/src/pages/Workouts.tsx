import {
  Activity,
  AlertCircle,
  Calendar,
  Check,
  CheckCircle2,
  ChevronDown,
  Clock,
  Dumbbell,
  Eye,
  Filter,
  Flame,
  HelpCircle,
  Info,
  Layers,
  ListFilter,
  LoaderCircle,
  MoreVertical,
  Plus,
  RefreshCw,
  Search,
  Sparkles,
  Target,
  Trash2,
  TrendingUp,
  User,
  UserCheck,
  Users,
  X,
  Zap,
} from 'lucide-react'
import { useCallback, useEffect, useMemo, useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner } from '../components/ui'
import { useAuth } from '../context/AuthContext'
import { useClubs } from '../context/ClubContext'
import { api, body, errorMessage } from '../lib/api'
import type {
  AssignWorkoutPayload,
  DayOfWeek,
  DifficultyLevel,
  Exercise,
  ExerciseCreate,
  Member,
  MemberList,
  MemberWorkoutAssignment,
  MemberWorkoutLog,
  MuscleGroup,
  TodayWorkout,
  WorkoutGoal,
  WorkoutPlan,
  WorkoutPlanCreate,
  WorkoutPlanDayCreate,
  WorkoutPlanExerciseCreate,
} from '../lib/types'

const MUSCLE_GROUPS: { id: MuscleGroup | 'all'; label: string }[] = [
  { id: 'all', label: 'All Muscles' },
  { id: 'chest', label: 'Chest' },
  { id: 'back', label: 'Back' },
  { id: 'shoulders', label: 'Shoulders' },
  { id: 'biceps', label: 'Biceps' },
  { id: 'triceps', label: 'Triceps' },
  { id: 'legs', label: 'Legs' },
  { id: 'core', label: 'Core & Abs' },
  { id: 'cardio', label: 'Cardio & HIIT' },
  { id: 'full_body', label: 'Full Body' },
]

const GOAL_OPTIONS: { id: WorkoutGoal; label: string }[] = [
  { id: 'strength', label: 'Strength & Power' },
  { id: 'muscle_building', label: 'Muscle Hypertrophy' },
  { id: 'fat_loss', label: 'Fat Loss & Shred' },
  { id: 'endurance', label: 'Endurance & Stamina' },
  { id: 'general_fitness', label: 'General Fitness' },
]

const DIFFICULTY_OPTIONS: { id: DifficultyLevel; label: string }[] = [
  { id: 'beginner', label: 'Beginner' },
  { id: 'intermediate', label: 'Intermediate' },
  { id: 'advanced', label: 'Advanced' },
]

const DAYS_OF_WEEK: { id: DayOfWeek; label: string }[] = [
  { id: 'monday', label: 'Monday' },
  { id: 'tuesday', label: 'Tuesday' },
  { id: 'wednesday', label: 'Wednesday' },
  { id: 'thursday', label: 'Thursday' },
  { id: 'friday', label: 'Friday' },
  { id: 'saturday', label: 'Saturday' },
  { id: 'sunday', label: 'Sunday' },
]

export default function Workouts() {
  const { user } = useAuth()
  const { selected } = useClubs()

  if (!selected) {
    return (
      <section className="panel">
        <EmptyState
          title="Select your gym first."
          action={
            <Link to="/clubs" className="button secondary">
              View my clubs
            </Link>
          }
        >
          Workout management belongs to a specific gym. No gym is currently selected for this account.
        </EmptyState>
      </section>
    )
  }

  return <WorkoutsContent key={selected.gym.id} gym={selected.gym} />
}

interface WorkoutsContentProps {
  gym: { id: number; name: string }
}

function WorkoutsContent({ gym }: WorkoutsContentProps) {
  const [activeTab, setActiveTab] = useState<'routines' | 'exercises' | 'assignments'>('routines')
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [notification, setNotification] = useState<string | null>(null)

  // Data states
  const [plans, setPlans] = useState<WorkoutPlan[]>([])
  const [exercises, setExercises] = useState<Exercise[]>([])
  const [assignments, setAssignments] = useState<MemberWorkoutAssignment[]>([])
  const [members, setMembers] = useState<Member[]>([])

  // Filters
  const [goalFilter, setGoalFilter] = useState<string>('all')
  const [difficultyFilter, setDifficultyFilter] = useState<string>('all')
  const [searchPlan, setSearchPlan] = useState('')
  const [muscleFilter, setMuscleFilter] = useState<MuscleGroup | 'all'>('all')
  const [searchExercise, setSearchExercise] = useState('')
  const [searchAssignment, setSearchAssignment] = useState('')
  const [activeAssignmentsOnly, setActiveAssignmentsOnly] = useState(true)

  // Modals
  const [createPlanOpen, setCreatePlanOpen] = useState(false)
  const [assignPlanOpen, setAssignPlanOpen] = useState(false)
  const [createExerciseOpen, setCreateExerciseOpen] = useState(false)
  const [viewPlan, setViewPlan] = useState<WorkoutPlan | null>(null)
  const [viewMemberWorkout, setViewMemberWorkout] = useState<MemberWorkoutAssignment | null>(null)
  const [previewExercise, setPreviewExercise] = useState<Exercise | null>(null)
  const [deleteConfirmPlan, setDeleteConfirmPlan] = useState<WorkoutPlan | null>(null)
  const [deleteConfirmExercise, setDeleteConfirmExercise] = useState<Exercise | null>(null)
  const [preselectedPlanId, setPreselectedPlanId] = useState<number | null>(null)

  // Load all necessary initial data
  const loadData = useCallback(async (silent = false) => {
    if (!silent) setLoading(true)
    else setRefreshing(true)
    setError(null)

    try {
      const [plansRes, exercisesRes, assignmentsRes, membersRes] = await Promise.all([
        api.request<{ items: WorkoutPlan[]; total: number }>(`/gyms/${gym.id}/workout-plans`),
        api.request<{ items: Exercise[]; total: number }>(`/gyms/${gym.id}/exercises`),
        api.request<{ items: MemberWorkoutAssignment[]; total: number }>(`/gyms/${gym.id}/workout-assignments`),
        api.request<MemberList>(`/gyms/${gym.id}/members?limit=100`),
      ])

      setPlans(plansRes.items || [])
      setExercises(exercisesRes.items || [])
      setAssignments(assignmentsRes.items || [])
      setMembers(membersRes.items || [])
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setLoading(false)
      setRefreshing(false)
    }
  }, [gym.id])

  useEffect(() => {
    loadData()
  }, [loadData])

  // Filtered views
  const filteredPlans = useMemo(() => {
    return plans.filter((p) => {
      const matchGoal = goalFilter === 'all' || p.goal === goalFilter
      const matchDiff = difficultyFilter === 'all' || p.difficulty === difficultyFilter
      const matchSearch =
        !searchPlan.trim() ||
        p.name.toLowerCase().includes(searchPlan.toLowerCase()) ||
        (p.description && p.description.toLowerCase().includes(searchPlan.toLowerCase()))
      return matchGoal && matchDiff && matchSearch
    })
  }, [plans, goalFilter, difficultyFilter, searchPlan])

  const filteredExercises = useMemo(() => {
    return exercises.filter((ex) => {
      const matchMuscle = muscleFilter === 'all' || ex.muscle_group === muscleFilter
      const matchSearch =
        !searchExercise.trim() ||
        ex.name.toLowerCase().includes(searchExercise.toLowerCase()) ||
        (ex.equipment && ex.equipment.toLowerCase().includes(searchExercise.toLowerCase())) ||
        (ex.secondary_muscles && ex.secondary_muscles.toLowerCase().includes(searchExercise.toLowerCase()))
      return matchMuscle && matchSearch
    })
  }, [exercises, muscleFilter, searchExercise])

  const filteredAssignments = useMemo(() => {
    return assignments.filter((a) => {
      const matchActive = !activeAssignmentsOnly || a.is_active
      const matchSearch =
        !searchAssignment.trim() ||
        a.member_name.toLowerCase().includes(searchAssignment.toLowerCase()) ||
        a.member_code.toLowerCase().includes(searchAssignment.toLowerCase()) ||
        a.workout_plan_name.toLowerCase().includes(searchAssignment.toLowerCase())
      return matchActive && matchSearch
    })
  }, [assignments, activeAssignmentsOnly, searchAssignment])

  // Summary Metrics
  const totalRoutines = plans.length
  const activeAssignmentsCount = assignments.filter((a) => a.is_active).length
  const totalExercisesCount = exercises.length
  const customExercisesCount = exercises.filter((e) => e.is_custom).length

  // Handlers
  const handleOpenAssign = (planId?: number) => {
    setPreselectedPlanId(planId || null)
    setAssignPlanOpen(true)
  }

  const handleDeletePlan = async () => {
    if (!deleteConfirmPlan) return
    try {
      await api.request(`/gyms/${gym.id}/workout-plans/${deleteConfirmPlan.id}`, { method: 'DELETE' })
      setNotification(`Workout plan "${deleteConfirmPlan.name}" updated/deleted.`)
      setTimeout(() => setNotification(null), 4000)
      setDeleteConfirmPlan(null)
      loadData(true)
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  const handleDeleteExercise = async () => {
    if (!deleteConfirmExercise) return
    try {
      await api.request(`/gyms/${gym.id}/exercises/${deleteConfirmExercise.id}`, { method: 'DELETE' })
      setNotification(`Custom exercise "${deleteConfirmExercise.name}" removed from library.`)
      setTimeout(() => setNotification(null), 4000)
      setDeleteConfirmExercise(null)
      loadData(true)
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  if (loading) {
    return (
      <div className="loading-state">
        <Spinner />
        <span>Loading Aurum Workout Engine...</span>
      </div>
    )
  }

  return (
    <div className="page-content">
      {/* Page Header */}
      <div className="page-heading">
        <div>
          <div className="eyebrow">AURUM CLUB FITNESS ARCHITECTURE</div>
          <h1>Workout Management Engine</h1>
          <p className="muted">
            Prescribe elite weekly splits, configure day-wise exercise progressions, and assign custom workout plans to members.
          </p>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <button
            type="button"
            className="button secondary small"
            onClick={() => loadData(true)}
            disabled={refreshing}
            title="Refresh workout engine"
          >
            <RefreshCw size={14} className={refreshing ? 'spin' : ''} />
            {refreshing ? 'Refreshing...' : 'Sync'}
          </button>
          {activeTab === 'routines' && (
            <button
              type="button"
              className="button primary small"
              onClick={() => setCreatePlanOpen(true)}
            >
              <Plus size={15} />
              Create Workout Plan
            </button>
          )}
          {activeTab === 'exercises' && (
            <button
              type="button"
              className="button primary small"
              onClick={() => setCreateExerciseOpen(true)}
            >
              <Plus size={15} />
              Add Custom Exercise
            </button>
          )}
          {activeTab === 'assignments' && (
            <button
              type="button"
              className="button primary small"
              onClick={() => handleOpenAssign()}
            >
              <Plus size={15} />
              Assign Plan to Member
            </button>
          )}
        </div>
      </div>

      {notification && <Alert success>{notification}</Alert>}
      {error && <Alert>{error}</Alert>}

      {/* Top 4 Metric KPI Cards */}
      <div className="stat-grid" style={{ marginBottom: '24px' }}>
        <div className="stat-card">
          <div className="stat-top">
            <span>TOTAL ROUTINES</span>
            <Layers size={18} color="#d4af37" />
          </div>
          <strong>{totalRoutines}</strong>
          <span className="stat-caption">
            <span className="green-dot" /> Curated weekly splits
          </span>
        </div>

        <div className="stat-card">
          <div className="stat-top">
            <span>ACTIVE ASSIGNMENTS</span>
            <UserCheck size={18} color="#34d399" />
          </div>
          <strong>{activeAssignmentsCount}</strong>
          <span className="stat-caption">
            <span className="green-dot" /> Members with live routines
          </span>
        </div>

        <div className="stat-card">
          <div className="stat-top">
            <span>EXERCISE CATALOG</span>
            <Dumbbell size={18} color="#818cf8" />
          </div>
          <strong>{totalExercisesCount}</strong>
          <span className="stat-caption">
            {customExercisesCount} custom gym additions
          </span>
        </div>

        <div className="stat-card">
          <div className="stat-top">
            <span>WEEKLY TARGET SPLITS</span>
            <Zap size={18} color="#f59e0b" />
          </div>
          <strong>7 Days</strong>
          <span className="stat-caption">
            Auto-synced to member mobile app
          </span>
        </div>
      </div>

      {/* Modern Navigation Tabs */}
      <div
        style={{
          display: 'flex',
          gap: '8px',
          borderBottom: '1px solid rgba(255, 255, 255, 0.08)',
          marginBottom: '24px',
          paddingBottom: '2px',
        }}
      >
        <button
          type="button"
          onClick={() => setActiveTab('routines')}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '10px 18px',
            fontSize: '12px',
            fontWeight: activeTab === 'routines' ? 700 : 500,
            color: activeTab === 'routines' ? '#d4af37' : '#94a3b8',
            background: activeTab === 'routines' ? 'rgba(212, 175, 55, 0.12)' : 'transparent',
            border: 'none',
            borderBottom: activeTab === 'routines' ? '2px solid #d4af37' : '2px solid transparent',
            borderRadius: '6px 6px 0 0',
            cursor: 'pointer',
            transition: 'all 0.15s ease',
          }}
        >
          <Layers size={16} />
          Workout Plans & Routines ({plans.length})
        </button>

        <button
          type="button"
          onClick={() => setActiveTab('exercises')}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '10px 18px',
            fontSize: '12px',
            fontWeight: activeTab === 'exercises' ? 700 : 500,
            color: activeTab === 'exercises' ? '#d4af37' : '#94a3b8',
            background: activeTab === 'exercises' ? 'rgba(212, 175, 55, 0.12)' : 'transparent',
            border: 'none',
            borderBottom: activeTab === 'exercises' ? '2px solid #d4af37' : '2px solid transparent',
            borderRadius: '6px 6px 0 0',
            cursor: 'pointer',
            transition: 'all 0.15s ease',
          }}
        >
          <Dumbbell size={16} />
          Exercise Library ({exercises.length})
        </button>

        <button
          type="button"
          onClick={() => setActiveTab('assignments')}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '10px 18px',
            fontSize: '12px',
            fontWeight: activeTab === 'assignments' ? 700 : 500,
            color: activeTab === 'assignments' ? '#d4af37' : '#94a3b8',
            background: activeTab === 'assignments' ? 'rgba(212, 175, 55, 0.12)' : 'transparent',
            border: 'none',
            borderBottom: activeTab === 'assignments' ? '2px solid #d4af37' : '2px solid transparent',
            borderRadius: '6px 6px 0 0',
            cursor: 'pointer',
            transition: 'all 0.15s ease',
          }}
        >
          <UserCheck size={16} />
          Member Assignments ({assignments.length})
        </button>
      </div>

      {/* ==================== TAB 1: WORKOUT PLANS & ROUTINES ==================== */}
      {activeTab === 'routines' && (
        <div>
          {/* Filter Bar */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '12px',
              marginBottom: '20px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <div className="search-field" style={{ minWidth: '240px' }}>
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Search routine by name..."
                  value={searchPlan}
                  onChange={(e) => setSearchPlan(e.target.value)}
                />
              </div>

              <select
                value={goalFilter}
                onChange={(e) => setGoalFilter(e.target.value)}
                style={{ padding: '8px 12px', fontSize: '11px', borderRadius: '5px' }}
              >
                <option value="all">All Goals</option>
                {GOAL_OPTIONS.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.label}
                  </option>
                ))}
              </select>

              <select
                value={difficultyFilter}
                onChange={(e) => setDifficultyFilter(e.target.value)}
                style={{ padding: '8px 12px', fontSize: '11px', borderRadius: '5px' }}
              >
                <option value="all">All Difficulty Levels</option>
                {DIFFICULTY_OPTIONS.map((d) => (
                  <option key={d.id} value={d.id}>
                    {d.label}
                  </option>
                ))}
              </select>
            </div>

            <div style={{ fontSize: '12px', color: '#94a3b8' }}>
              Showing {filteredPlans.length} of {plans.length} routines
            </div>
          </div>

          {filteredPlans.length === 0 ? (
            <div className="panel" style={{ padding: '40px 20px', textAlign: 'center' }}>
              <EmptyState
                title="No workout plans found."
                action={
                  <button
                    type="button"
                    className="button primary"
                    onClick={() => setCreatePlanOpen(true)}
                  >
                    <Plus size={16} />
                    Create Your First Workout Plan
                  </button>
                }
              >
                Create structured weekly splits with custom exercises, sets, reps, and rest intervals.
              </EmptyState>
            </div>
          ) : (
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fill, minmax(360px, 1fr))',
                gap: '18px',
              }}
            >
              {filteredPlans.map((plan) => {
                const totalEx = plan.days.reduce((acc, d) => acc + d.exercises.length, 0)
                const activeDays = plan.days.filter((d) => !d.is_rest_day).length
                const restDays = plan.days.filter((d) => d.is_rest_day).length

                return (
                  <div
                    key={plan.id}
                    className="panel"
                    style={{
                      padding: '22px',
                      display: 'flex',
                      flexDirection: 'column',
                      border: '1px solid #353a32',
                      background: '#202421',
                      borderRadius: '8px',
                      transition: 'border-color 0.2s',
                    }}
                  >
                    {/* Card Top */}
                    <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: '10px', marginBottom: '14px' }}>
                      <div>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '6px' }}>
                          <span
                            style={{
                              fontSize: '9px',
                              padding: '3px 8px',
                              borderRadius: '4px',
                              fontWeight: 700,
                              textTransform: 'uppercase',
                              background: 'rgba(212, 175, 55, 0.15)',
                              color: '#d4af37',
                              border: '1px solid rgba(212, 175, 55, 0.3)',
                            }}
                          >
                            {plan.goal.replace('_', ' ')}
                          </span>
                          <span
                            style={{
                              fontSize: '9px',
                              padding: '3px 8px',
                              borderRadius: '4px',
                              fontWeight: 600,
                              textTransform: 'capitalize',
                              background: 'rgba(255, 255, 255, 0.06)',
                              color: '#cbd5e1',
                              border: '1px solid rgba(255, 255, 255, 0.1)',
                            }}
                          >
                            {plan.difficulty}
                          </span>
                        </div>
                        <h3 style={{ fontSize: '18px', fontWeight: 600, color: '#f0ede4', margin: '0 0 4px' }}>
                          {plan.name}
                        </h3>
                        <p style={{ fontSize: '11px', color: '#94a3b8', margin: 0, lineClamp: 2 }}>
                          {plan.description || 'Standard tailored training routine.'}
                        </p>
                      </div>

                      <div
                        style={{
                          display: 'flex',
                          flexDirection: 'column',
                          alignItems: 'center',
                          padding: '6px 10px',
                          background: 'rgba(52, 211, 153, 0.1)',
                          border: '1px solid rgba(52, 211, 153, 0.2)',
                          borderRadius: '6px',
                        }}
                      >
                        <span style={{ fontSize: '16px', fontWeight: 700, color: '#34d399', lineHeight: 1 }}>
                          {plan.assigned_members_count}
                        </span>
                        <span style={{ fontSize: '8px', color: '#94a3b8', textTransform: 'uppercase', marginTop: '2px' }}>
                          Trainees
                        </span>
                      </div>
                    </div>

                    {/* Quick Specs */}
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: '14px',
                        fontSize: '11px',
                        color: '#94a3b8',
                        padding: '10px 0',
                        borderTop: '1px solid rgba(255, 255, 255, 0.05)',
                        borderBottom: '1px solid rgba(255, 255, 255, 0.05)',
                        marginBottom: '14px',
                      }}
                    >
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px' }}>
                        <Clock size={13} color="#d4af37" /> {plan.duration_weeks} Weeks
                      </span>
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px' }}>
                        <Activity size={13} color="#34d399" /> {activeDays} Workout Days
                      </span>
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: '5px' }}>
                        <Dumbbell size={13} color="#818cf8" /> {totalEx} Exercises Total
                      </span>
                    </div>

                    {/* Day Split Badges */}
                    <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', marginBottom: '18px' }}>
                      {plan.days.map((day) => (
                        <span
                          key={day.id}
                          style={{
                            fontSize: '10px',
                            padding: '4px 8px',
                            borderRadius: '4px',
                            background: day.is_rest_day ? 'rgba(255, 255, 255, 0.04)' : 'rgba(129, 140, 248, 0.1)',
                            border: day.is_rest_day ? '1px solid rgba(255, 255, 255, 0.08)' : '1px solid rgba(129, 140, 248, 0.25)',
                            color: day.is_rest_day ? '#94a3b8' : '#c7d2fe',
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '4px',
                          }}
                        >
                          <span style={{ fontWeight: 700, textTransform: 'capitalize' }}>
                            {day.day_of_week.slice(0, 3)}:
                          </span>{' '}
                          {day.title} ({day.is_rest_day ? 'Rest' : `${day.exercises.length} ex`})
                        </span>
                      ))}
                    </div>

                    {/* Card Actions */}
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'space-between',
                        gap: '8px',
                        marginTop: 'auto',
                        paddingTop: '12px',
                        borderTop: '1px solid rgba(255, 255, 255, 0.05)',
                      }}
                    >
                      <button
                        type="button"
                        className="button primary small"
                        onClick={() => handleOpenAssign(plan.id)}
                        style={{ flex: 1 }}
                      >
                        <UserCheck size={14} />
                        Assign Routine
                      </button>

                      <button
                        type="button"
                        className="button secondary small"
                        onClick={() => setViewPlan(plan)}
                        title="View Day-by-Day Progression"
                      >
                        <Eye size={14} />
                        Details
                      </button>

                      <button
                        type="button"
                        className="button secondary small"
                        style={{ color: '#f87171' }}
                        onClick={() => setDeleteConfirmPlan(plan)}
                        title="Delete or Deactivate Plan"
                      >
                        <Trash2 size={14} />
                      </button>
                    </div>
                  </div>
                )
              })}
            </div>
          )}
        </div>
      )}

      {/* ==================== TAB 2: EXERCISE LIBRARY ==================== */}
      {activeTab === 'exercises' && (
        <div>
          {/* Muscle Category Filter Pills */}
          <div
            style={{
              display: 'flex',
              gap: '6px',
              overflowX: 'auto',
              paddingBottom: '8px',
              marginBottom: '18px',
            }}
          >
            {MUSCLE_GROUPS.map((mg) => (
              <button
                key={mg.id}
                type="button"
                onClick={() => setMuscleFilter(mg.id)}
                style={{
                  padding: '6px 14px',
                  borderRadius: '20px',
                  fontSize: '11px',
                  fontWeight: muscleFilter === mg.id ? 700 : 500,
                  whiteSpace: 'nowrap',
                  background: muscleFilter === mg.id ? 'var(--gold)' : 'rgba(255, 255, 255, 0.05)',
                  color: muscleFilter === mg.id ? '#171a18' : '#e2e8f0',
                  border: '1px solid',
                  borderColor: muscleFilter === mg.id ? 'var(--gold)' : 'rgba(255, 255, 255, 0.1)',
                  cursor: 'pointer',
                  transition: 'all 0.15s ease',
                }}
              >
                {mg.label}
              </button>
            ))}
          </div>

          {/* Search bar */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: '12px',
              marginBottom: '20px',
            }}
          >
            <div className="search-field" style={{ minWidth: '280px' }}>
              <Search size={15} />
              <input
                type="text"
                placeholder="Search exercise by name, equipment, or secondary muscle..."
                value={searchExercise}
                onChange={(e) => setSearchExercise(e.target.value)}
              />
            </div>

            <div style={{ fontSize: '12px', color: '#94a3b8' }}>
              Showing {filteredExercises.length} of {exercises.length} exercises
            </div>
          </div>

          {filteredExercises.length === 0 ? (
            <div className="panel" style={{ padding: '40px 20px', textAlign: 'center' }}>
              <EmptyState
                title="No exercises found matching your filter."
                action={
                  <button
                    type="button"
                    className="button primary"
                    onClick={() => setCreateExerciseOpen(true)}
                  >
                    <Plus size={16} />
                    Add Custom Exercise
                  </button>
                }
              >
                Try switching the muscle group category or search query.
              </EmptyState>
            </div>
          ) : (
            <div
              style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))',
                gap: '16px',
              }}
            >
              {filteredExercises.map((ex) => (
                <div
                  key={ex.id}
                  className="panel"
                  style={{
                    padding: '18px',
                    display: 'flex',
                    flexDirection: 'column',
                    border: '1px solid #353a32',
                    background: '#202421',
                    borderRadius: '8px',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: '10px', marginBottom: '8px' }}>
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '6px', marginBottom: '4px' }}>
                        <span
                          style={{
                            fontSize: '9px',
                            padding: '2px 7px',
                            borderRadius: '4px',
                            fontWeight: 700,
                            textTransform: 'uppercase',
                            background: 'rgba(52, 211, 153, 0.15)',
                            color: '#34d399',
                            border: '1px solid rgba(52, 211, 153, 0.3)',
                          }}
                        >
                          {ex.muscle_group}
                        </span>
                        {ex.is_custom ? (
                          <span
                            style={{
                              fontSize: '9px',
                              padding: '2px 6px',
                              borderRadius: '4px',
                              fontWeight: 600,
                              background: 'rgba(212, 175, 55, 0.15)',
                              color: '#d4af37',
                              border: '1px solid rgba(212, 175, 55, 0.3)',
                            }}
                          >
                            Custom Club
                          </span>
                        ) : (
                          <span
                            style={{
                              fontSize: '9px',
                              padding: '2px 6px',
                              borderRadius: '4px',
                              fontWeight: 600,
                              background: 'rgba(255, 255, 255, 0.06)',
                              color: '#94a3b8',
                            }}
                          >
                            Master Catalog
                          </span>
                        )}
                      </div>
                      <h4
                        style={{
                          fontSize: '15px',
                          fontWeight: 600,
                          color: '#f0ede4',
                          margin: 0,
                          cursor: 'pointer',
                        }}
                        onClick={() => setPreviewExercise(ex)}
                        title="Click to preview exercise form and muscle activation"
                      >
                        {ex.name}
                      </h4>
                    </div>

                    {ex.is_custom && (
                      <button
                        type="button"
                        onClick={() => setDeleteConfirmExercise(ex)}
                        style={{
                          background: 'transparent',
                          border: 'none',
                          color: '#f87171',
                          cursor: 'pointer',
                          padding: '4px',
                        }}
                        title="Delete custom exercise"
                      >
                        <Trash2 size={14} />
                      </button>
                    )}
                  </div>

                  <div style={{ fontSize: '11px', color: '#cbd5e1', marginBottom: '6px' }}>
                    <strong style={{ color: '#d4af37' }}>Equipment:</strong> {ex.equipment || 'Standard Gym'}
                  </div>

                  {ex.muscle_activation?.primary && (
                    <div style={{ fontSize: '11px', color: '#cbd5e1', marginBottom: '6px' }}>
                      <strong style={{ color: '#34d399' }}>Target:</strong> {ex.muscle_activation.primary}
                    </div>
                  )}

                  {ex.secondary_muscles && (
                    <div style={{ fontSize: '11px', color: '#94a3b8', marginBottom: '8px' }}>
                      <strong>Secondary:</strong> {ex.secondary_muscles}
                    </div>
                  )}

                  {ex.instructions && (
                    <p
                      style={{
                        fontSize: '11px',
                        color: '#94a3b8',
                        background: 'rgba(0, 0, 0, 0.2)',
                        padding: '8px 10px',
                        borderRadius: '4px',
                        margin: 'auto 0 10px',
                        lineHeight: 1.5,
                      }}
                    >
                      {ex.instructions}
                    </p>
                  )}

                  <button
                    type="button"
                    className="button secondary small"
                    style={{
                      marginTop: 'auto',
                      width: '100%',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      gap: '6px',
                      borderColor: 'rgba(52, 211, 153, 0.4)',
                      color: '#34d399',
                      background: 'rgba(52, 211, 153, 0.08)',
                      fontWeight: 600,
                    }}
                    onClick={() => setPreviewExercise(ex)}
                  >
                    <Activity size={14} />
                    Preview Form & Muscle Activation
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* ==================== TAB 3: MEMBER WORKOUT ASSIGNMENTS ==================== */}
      {activeTab === 'assignments' && (
        <div>
          {/* Controls */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              flexWrap: 'wrap',
              gap: '12px',
              marginBottom: '20px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
              <div className="search-field" style={{ minWidth: '260px' }}>
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Search member name, code, or routine..."
                  value={searchAssignment}
                  onChange={(e) => setSearchAssignment(e.target.value)}
                />
              </div>

              <label
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '8px',
                  fontSize: '12px',
                  color: '#cbd5e1',
                  cursor: 'pointer',
                }}
              >
                <input
                  type="checkbox"
                  checked={activeAssignmentsOnly}
                  onChange={(e) => setActiveAssignmentsOnly(e.target.checked)}
                  style={{ accentColor: 'var(--gold)', width: '16px', height: '16px' }}
                />
                Active Assignments Only
              </label>
            </div>

            <div style={{ fontSize: '12px', color: '#94a3b8' }}>
              Showing {filteredAssignments.length} of {assignments.length} member assignments
            </div>
          </div>

          {filteredAssignments.length === 0 ? (
            <div className="panel" style={{ padding: '40px 20px', textAlign: 'center' }}>
              <EmptyState
                title="No member workout assignments found."
                action={
                  <button
                    type="button"
                    className="button primary"
                    onClick={() => handleOpenAssign()}
                  >
                    <Plus size={16} />
                    Assign Routine to Member
                  </button>
                }
              >
                Assign structured workout splits to gym members so they can follow them in the mobile app.
              </EmptyState>
            </div>
          ) : (
            <div className="panel members-table-panel">
              <div className="table-scroll">
                <table>
                  <thead>
                    <tr>
                      <th>MEMBER</th>
                      <th>ASSIGNED ROUTINE</th>
                      <th>GOAL & LEVEL</th>
                      <th>TIMELINE</th>
                      <th>ASSIGNED BY</th>
                      <th>STATUS</th>
                      <th style={{ textAlign: 'right' }}>ACTIONS</th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredAssignments.map((a) => (
                      <tr key={a.id} className="member-row">
                        <td>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                            <div
                              style={{
                                width: '32px',
                                height: '32px',
                                borderRadius: '50%',
                                background: 'rgba(212, 175, 55, 0.15)',
                                color: '#d4af37',
                                display: 'grid',
                                placeItems: 'center',
                                fontWeight: 700,
                                fontSize: '12px',
                              }}
                            >
                              {a.member_name.slice(0, 1)}
                            </div>
                            <div>
                              <strong style={{ display: 'block', color: '#f0ede4', fontSize: '13px' }}>
                                {a.member_name}
                              </strong>
                              <span style={{ fontSize: '10px', color: '#94a3b8', fontFamily: 'monospace' }}>
                                {a.member_code}
                              </span>
                            </div>
                          </div>
                        </td>

                        <td>
                          <strong style={{ color: '#d4af37', fontSize: '13px' }}>
                            {a.workout_plan_name}
                          </strong>
                          {a.notes && (
                            <span style={{ display: 'block', fontSize: '10px', color: '#94a3b8', marginTop: '2px' }}>
                              Note: {a.notes}
                            </span>
                          )}
                        </td>

                        <td>
                          <div style={{ display: 'flex', flexDirection: 'column', gap: '3px' }}>
                            <span style={{ fontSize: '11px', textTransform: 'capitalize', color: '#34d399' }}>
                              {a.goal.replace('_', ' ')}
                            </span>
                            <span style={{ fontSize: '10px', textTransform: 'capitalize', color: '#94a3b8' }}>
                              {a.difficulty}
                            </span>
                          </div>
                        </td>

                        <td>
                          <div style={{ fontSize: '11px', color: '#f0ede4' }}>
                            Started: {a.start_date}
                          </div>
                          {a.end_date && (
                            <div style={{ fontSize: '10px', color: '#94a3b8' }}>
                              Until: {a.end_date}
                            </div>
                          )}
                        </td>

                        <td>
                          <span style={{ fontSize: '11px', color: '#cbd5e1' }}>
                            {a.assigned_by_name || 'Staff / Coach'}
                          </span>
                        </td>

                        <td>
                          {a.is_active ? (
                            <span
                              style={{
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '4px',
                                fontSize: '10px',
                                padding: '3px 8px',
                                borderRadius: '20px',
                                background: 'rgba(52, 211, 153, 0.15)',
                                color: '#34d399',
                                border: '1px solid rgba(52, 211, 153, 0.3)',
                                fontWeight: 600,
                                whiteSpace: 'nowrap',
                              }}
                            >
                              <span style={{ width: '5px', height: '5px', borderRadius: '50%', background: '#34d399' }} />
                              Active
                            </span>
                          ) : (
                            <span
                              style={{
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '4px',
                                fontSize: '10px',
                                padding: '3px 8px',
                                borderRadius: '20px',
                                background: 'rgba(255, 255, 255, 0.05)',
                                color: '#94a3b8',
                                border: '1px solid rgba(255, 255, 255, 0.1)',
                              }}
                            >
                              Completed
                            </span>
                          )}
                        </td>

                        <td style={{ textAlign: 'right' }}>
                          <button
                            type="button"
                            className="button secondary small"
                            onClick={() => setViewMemberWorkout(a)}
                          >
                            <Activity size={13} />
                            Today & Logs
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}

      {/* ==================== MODAL: CREATE WORKOUT PLAN ==================== */}
      <CreateWorkoutPlanModal
        open={createPlanOpen}
        onClose={() => setCreatePlanOpen(false)}
        gymId={gym.id}
        exercises={exercises}
        onSuccess={() => {
          setCreatePlanOpen(false)
          setNotification('Workout plan created successfully with full weekly split.')
          setTimeout(() => setNotification(null), 4000)
          loadData(true)
        }}
      />

      {/* ==================== MODAL: ASSIGN PLAN TO MEMBER ==================== */}
      <AssignPlanModal
        open={assignPlanOpen}
        onClose={() => setAssignPlanOpen(false)}
        gymId={gym.id}
        plans={plans}
        members={members}
        preselectedPlanId={preselectedPlanId}
        onSuccess={() => {
          setAssignPlanOpen(false)
          setNotification('Workout routine assigned to member successfully.')
          setTimeout(() => setNotification(null), 4000)
          loadData(true)
        }}
      />

      {/* ==================== MODAL: ADD CUSTOM EXERCISE ==================== */}
      <CreateExerciseModal
        open={createExerciseOpen}
        onClose={() => setCreateExerciseOpen(false)}
        gymId={gym.id}
        onSuccess={() => {
          setCreateExerciseOpen(false)
          setNotification('Custom exercise added to gym library.')
          setTimeout(() => setNotification(null), 4000)
          loadData(true)
        }}
      />

      {/* ==================== MODAL: VIEW WORKOUT PLAN DETAILS ==================== */}
      {viewPlan && (
        <ViewWorkoutPlanModal
          plan={viewPlan}
          onClose={() => setViewPlan(null)}
          onAssign={() => {
            const pid = viewPlan.id
            setViewPlan(null)
            handleOpenAssign(pid)
          }}
          onPreviewExercise={(ex) => setPreviewExercise(ex)}
        />
      )}

      {/* ==================== MODAL: MEMBER TODAY WORKOUT & LOGS ==================== */}
      {viewMemberWorkout && (
        <MemberWorkoutAuditModal
          assignment={viewMemberWorkout}
          gymId={gym.id}
          onClose={() => setViewMemberWorkout(null)}
          onPreviewExercise={(ex) => setPreviewExercise(ex)}
          onLogSuccess={() => {
            setNotification('Workout completion recorded for member.')
            setTimeout(() => setNotification(null), 4000)
            loadData(true)
          }}
        />
      )}

      {/* ==================== MODAL: EXERCISE FORM & MUSCLE ACTIVATION PREVIEW ==================== */}
      {previewExercise && (
        <ExercisePreviewModal
          exercise={previewExercise}
          onClose={() => setPreviewExercise(null)}
        />
      )}

      {/* ==================== MODAL: CONFIRM DELETE PLAN ==================== */}
      {deleteConfirmPlan && (
        <Dialog
          onClose={() => setDeleteConfirmPlan(null)}
          title="Delete Workout Routine?"
        >
          <p style={{ fontSize: '13px', color: '#cbd5e1', marginBottom: '16px' }}>
            Are you sure you want to remove <strong>{deleteConfirmPlan.name}</strong>? If members currently have this routine assigned, it will be safely deactivated instead of deleted.
          </p>
          <div className="dialog-actions">
            <button type="button" className="button secondary" onClick={() => setDeleteConfirmPlan(null)}>
              Cancel
            </button>
            <button type="button" className="button primary" style={{ background: '#f87171' }} onClick={handleDeletePlan}>
              Confirm Remove
            </button>
          </div>
        </Dialog>
      )}

      {/* ==================== MODAL: CONFIRM DELETE EXERCISE ==================== */}
      {deleteConfirmExercise && (
        <Dialog
          onClose={() => setDeleteConfirmExercise(null)}
          title="Delete Custom Exercise?"
        >
          <p style={{ fontSize: '13px', color: '#cbd5e1', marginBottom: '16px' }}>
            Are you sure you want to remove <strong>{deleteConfirmExercise.name}</strong> from your gym's custom catalog?
          </p>
          <div className="dialog-actions">
            <button type="button" className="button secondary" onClick={() => setDeleteConfirmExercise(null)}>
              Cancel
            </button>
            <button type="button" className="button primary" style={{ background: '#f87171' }} onClick={handleDeleteExercise}>
              Delete Exercise
            </button>
          </div>
        </Dialog>
      )}
    </div>
  )
}

// ==================== SUBCOMPONENT: CREATE WORKOUT PLAN MODAL ====================

interface DayFormState {
  day_of_week: DayOfWeek
  title: string
  is_rest_day: boolean
  exercises: {
    exercise_id: number
    sets: number
    reps: string
    rest_seconds: number
    notes: string
  }[]
}

function CreateWorkoutPlanModal({
  open,
  onClose,
  gymId,
  exercises,
  onSuccess,
}: {
  open: boolean
  onClose: () => void
  gymId: number
  exercises: Exercise[]
  onSuccess: () => void
}) {
  const [name, setName] = useState('')
  const [description, setDescription] = useState('')
  const [goal, setGoal] = useState<WorkoutGoal>('muscle_building')
  const [difficulty, setDifficulty] = useState<DifficultyLevel>('intermediate')
  const [durationWeeks, setDurationWeeks] = useState(4)
  const [days, setDays] = useState<DayFormState[]>([
    {
      day_of_week: 'monday',
      title: 'Chest & Triceps Hypertrophy',
      is_rest_day: false,
      exercises: [],
    },
    {
      day_of_week: 'tuesday',
      title: 'Back & Biceps Power',
      is_rest_day: false,
      exercises: [],
    },
    {
      day_of_week: 'wednesday',
      title: 'Active Rest & Recovery',
      is_rest_day: true,
      exercises: [],
    },
  ])
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleAddDay = () => {
    // Pick next unused day
    const usedDays = new Set(days.map((d) => d.day_of_week))
    const nextDay = DAYS_OF_WEEK.find((d) => !usedDays.has(d.id))?.id || 'thursday'
    setDays((prev) => [
      ...prev,
      {
        day_of_week: nextDay,
        title: 'Full Body Conditioning',
        is_rest_day: false,
        exercises: [],
      },
    ])
  }

  const handleRemoveDay = (idx: number) => {
    setDays((prev) => prev.filter((_, i) => i !== idx))
  }

  const handleAddExerciseToDay = (dayIdx: number) => {
    const defaultExId = exercises[0]?.id || 1
    setDays((prev) =>
      prev.map((d, i) => {
        if (i !== dayIdx) return d
        return {
          ...d,
          exercises: [
            ...d.exercises,
            {
              exercise_id: defaultExId,
              sets: 3,
              reps: '10-12',
              rest_seconds: 60,
              notes: '',
            },
          ],
        }
      })
    )
  }

  const handleRemoveExerciseFromDay = (dayIdx: number, exIdx: number) => {
    setDays((prev) =>
      prev.map((d, i) => {
        if (i !== dayIdx) return d
        return {
          ...d,
          exercises: d.exercises.filter((_, idx) => idx !== exIdx),
        }
      })
    )
  }

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault()
    if (!name.trim()) {
      setError('Please provide a workout plan name.')
      return
    }
    if (days.length === 0) {
      setError('Please add at least one day to the workout schedule.')
      return
    }

    setSubmitting(true)
    setError(null)

    try {
      const payload: WorkoutPlanCreate = {
        name: name.trim(),
        description: description.trim() || null,
        goal,
        difficulty,
        duration_weeks: durationWeeks,
        days: days.map((d, dIdx) => ({
          day_of_week: d.day_of_week,
          title: d.title.trim() || `${d.day_of_week.toUpperCase()} Workout`,
          is_rest_day: d.is_rest_day,
          order_index: dIdx,
          exercises: d.is_rest_day
            ? []
            : d.exercises.map((ex, exIdx) => ({
                exercise_id: Number(ex.exercise_id),
                order_index: exIdx,
                sets: Number(ex.sets),
                reps: String(ex.reps),
                rest_seconds: Number(ex.rest_seconds),
                notes: ex.notes.trim() || null,
              })),
        })),
      }

      await api.request(`/gyms/${gymId}/workout-plans`, body(payload))
      onSuccess()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setSubmitting(false)
    }
  }

  if (!open) return null

  return (
    <Dialog onClose={onClose} title="Create Weekly Workout Plan" className="dialog-wide">
      <form onSubmit={handleSubmit} className="dialog-form-container">
        {error && <Alert>{error}</Alert>}

        <div className="dialog-scrollable" style={{ maxHeight: '72vh' }}>
          {/* Section 1: Basic Plan Info */}
          <div className="form-section-card">
            <span className="form-section-title">PLAN OVERVIEW</span>
            <div className="field">
              <label>Plan Name *</label>
              <input
                type="text"
                placeholder="e.g. 12-Week Hypertrophy Push-Pull-Legs Split"
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
              />
            </div>

            <div className="form-grid">
              <div className="field">
                <label>Target Goal</label>
                <select value={goal} onChange={(e) => setGoal(e.target.value as WorkoutGoal)}>
                  {GOAL_OPTIONS.map((g) => (
                    <option key={g.id} value={g.id}>
                      {g.label}
                    </option>
                  ))}
                </select>
              </div>

              <div className="field">
                <label>Experience Level</label>
                <select value={difficulty} onChange={(e) => setDifficulty(e.target.value as DifficultyLevel)}>
                  {DIFFICULTY_OPTIONS.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.label}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="form-grid">
              <div className="field">
                <label>Program Duration (Weeks)</label>
                <input
                  type="number"
                  min="1"
                  max="52"
                  value={durationWeeks}
                  onChange={(e) => setDurationWeeks(Math.max(1, Number(e.target.value)))}
                />
              </div>

              <div className="field">
                <label>Coach Description (Optional)</label>
                <input
                  type="text"
                  placeholder="e.g. High intensity with progressive overload on core compound lifts"
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                />
              </div>
            </div>
          </div>

          {/* Section 2: Day-by-Day Schedule Builder */}
          <div className="form-section-card" style={{ marginTop: '14px' }}>
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '12px' }}>
              <span className="form-section-title" style={{ margin: 0 }}>
                WEEKLY SCHEDULE SPLIT ({days.length} DAYS)
              </span>
              <button
                type="button"
                className="button secondary small"
                onClick={handleAddDay}
                style={{ fontSize: '10px', minHeight: '30px', padding: '4px 10px' }}
              >
                <Plus size={13} />
                Add Day
              </button>
            </div>

            {days.map((day, dIdx) => (
              <div
                key={dIdx}
                style={{
                  background: 'rgba(0, 0, 0, 0.25)',
                  border: '1px solid #353a32',
                  borderRadius: '6px',
                  padding: '14px',
                  marginBottom: '14px',
                }}
              >
                {/* Day Header Row */}
                <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap', marginBottom: '10px' }}>
                  <select
                    value={day.day_of_week}
                    onChange={(e) =>
                      setDays((prev) =>
                        prev.map((d, i) => (i === dIdx ? { ...d, day_of_week: e.target.value as DayOfWeek } : d))
                      )
                    }
                    style={{ minWidth: '110px' }}
                  >
                    {DAYS_OF_WEEK.map((dow) => (
                      <option key={dow.id} value={dow.id}>
                        {dow.label}
                      </option>
                    ))}
                  </select>

                  <input
                    type="text"
                    placeholder="Day title (e.g. Push - Chest & Shoulders)"
                    value={day.title}
                    onChange={(e) =>
                      setDays((prev) =>
                        prev.map((d, i) => (i === dIdx ? { ...d, title: e.target.value } : d))
                      )
                    }
                    style={{ flex: 1, minWidth: '180px' }}
                    required
                  />

                  <label
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px',
                      fontSize: '11px',
                      color: '#cbd5e1',
                      cursor: 'pointer',
                    }}
                  >
                    <input
                      type="checkbox"
                      checked={day.is_rest_day}
                      onChange={(e) =>
                        setDays((prev) =>
                          prev.map((d, i) => (i === dIdx ? { ...d, is_rest_day: e.target.checked } : d))
                        )
                      }
                      style={{ accentColor: 'var(--gold)' }}
                    />
                    Rest Day
                  </label>

                  <button
                    type="button"
                    onClick={() => handleRemoveDay(dIdx)}
                    style={{ background: 'transparent', border: 'none', color: '#f87171', cursor: 'pointer', padding: '4px' }}
                    title="Remove Day"
                  >
                    <Trash2 size={15} />
                  </button>
                </div>

                {/* Day Exercises List */}
                {!day.is_rest_day && (
                  <div style={{ paddingLeft: '8px', borderLeft: '2px solid rgba(212, 175, 55, 0.3)' }}>
                    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
                      <span style={{ fontSize: '10px', color: '#d4af37', fontWeight: 600 }}>
                        EXERCISES ({day.exercises.length})
                      </span>
                      <button
                        type="button"
                        onClick={() => handleAddExerciseToDay(dIdx)}
                        style={{
                          background: 'rgba(212, 175, 55, 0.1)',
                          border: '1px solid rgba(212, 175, 55, 0.25)',
                          color: '#d4af37',
                          borderRadius: '4px',
                          padding: '3px 8px',
                          fontSize: '10px',
                          cursor: 'pointer',
                        }}
                      >
                        + Add Exercise
                      </button>
                    </div>

                    {day.exercises.length === 0 ? (
                      <p style={{ fontSize: '11px', color: '#94a3b8', margin: 0 }}>
                        No exercises added to this day yet. Click "+ Add Exercise" above.
                      </p>
                    ) : (
                      <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                        {day.exercises.map((exItem, exIdx) => (
                          <div
                            key={exIdx}
                            style={{
                              display: 'grid',
                              gridTemplateColumns: '1.8fr 70px 90px 80px 1.2fr 24px',
                              alignItems: 'center',
                              gap: '8px',
                              background: '#1c201c',
                              padding: '6px 8px',
                              borderRadius: '4px',
                              border: '1px solid #2f362b',
                            }}
                          >
                            <select
                              value={exItem.exercise_id}
                              onChange={(e) =>
                                setDays((prev) =>
                                  prev.map((d, i) => {
                                    if (i !== dIdx) return d
                                    return {
                                      ...d,
                                      exercises: d.exercises.map((item, idx) =>
                                        idx === exIdx ? { ...item, exercise_id: Number(e.target.value) } : item
                                      ),
                                    }
                                  })
                                )
                              }
                            >
                              {exercises.map((catEx) => (
                                <option key={catEx.id} value={catEx.id}>
                                  {catEx.name} ({catEx.muscle_group})
                                </option>
                              ))}
                            </select>

                            <input
                              type="number"
                              min="1"
                              max="20"
                              placeholder="Sets"
                              value={exItem.sets}
                              title="Sets"
                              onChange={(e) =>
                                setDays((prev) =>
                                  prev.map((d, i) => {
                                    if (i !== dIdx) return d
                                    return {
                                      ...d,
                                      exercises: d.exercises.map((item, idx) =>
                                        idx === exIdx ? { ...item, sets: Number(e.target.value) } : item
                                      ),
                                    }
                                  })
                                )
                              }
                            />

                            <input
                              type="text"
                              placeholder="Reps"
                              value={exItem.reps}
                              title="Reps"
                              onChange={(e) =>
                                setDays((prev) =>
                                  prev.map((d, i) => {
                                    if (i !== dIdx) return d
                                    return {
                                      ...d,
                                      exercises: d.exercises.map((item, idx) =>
                                        idx === exIdx ? { ...item, reps: e.target.value } : item
                                      ),
                                    }
                                  })
                                )
                              }
                            />

                            <input
                              type="number"
                              min="0"
                              max="600"
                              placeholder="Rest (s)"
                              value={exItem.rest_seconds}
                              title="Rest seconds"
                              onChange={(e) =>
                                setDays((prev) =>
                                  prev.map((d, i) => {
                                    if (i !== dIdx) return d
                                    return {
                                      ...d,
                                      exercises: d.exercises.map((item, idx) =>
                                        idx === exIdx ? { ...item, rest_seconds: Number(e.target.value) } : item
                                      ),
                                    }
                                  })
                                )
                              }
                            />

                            <input
                              type="text"
                              placeholder="Notes / tempo"
                              value={exItem.notes}
                              title="Notes"
                              onChange={(e) =>
                                setDays((prev) =>
                                  prev.map((d, i) => {
                                    if (i !== dIdx) return d
                                    return {
                                      ...d,
                                      exercises: d.exercises.map((item, idx) =>
                                        idx === exIdx ? { ...item, notes: e.target.value } : item
                                      ),
                                    }
                                  })
                                )
                              }
                            />

                            <button
                              type="button"
                              onClick={() => handleRemoveExerciseFromDay(dIdx, exIdx)}
                              style={{ background: 'transparent', border: 'none', color: '#f87171', cursor: 'pointer', padding: 0 }}
                              title="Remove exercise"
                            >
                              <X size={14} />
                            </button>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                )}
              </div>
            ))}
          </div>
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" onClick={onClose} disabled={submitting}>
            Cancel
          </button>
          <button type="submit" className="button primary" disabled={submitting}>
            {submitting ? 'Creating Routine...' : 'Save & Publish Workout Plan'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

// ==================== SUBCOMPONENT: ASSIGN PLAN MODAL ====================

function AssignPlanModal({
  open,
  onClose,
  gymId,
  plans,
  members,
  preselectedPlanId,
  onSuccess,
}: {
  open: boolean
  onClose: () => void
  gymId: number
  plans: WorkoutPlan[]
  members: Member[]
  preselectedPlanId: number | null
  onSuccess: () => void
}) {
  const [memberId, setMemberId] = useState<number>(members[0]?.id || 0)
  const [planId, setPlanId] = useState<number>(preselectedPlanId || plans[0]?.id || 0)
  const [startDate, setStartDate] = useState(new Date().toISOString().split('T')[0])
  const [endDate, setEndDate] = useState('')
  const [notes, setNotes] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (preselectedPlanId) setPlanId(preselectedPlanId)
    else if (plans[0]) setPlanId(plans[0].id)
    if (members[0] && !memberId) setMemberId(members[0].id)
  }, [preselectedPlanId, plans, members, memberId])

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault()
    if (!memberId) {
      setError('Please select a member.')
      return
    }
    if (!planId) {
      setError('Please select a workout plan.')
      return
    }

    setSubmitting(true)
    setError(null)

    try {
      const payload: AssignWorkoutPayload = {
        workout_plan_id: planId,
        start_date: startDate || null,
        end_date: endDate || null,
        notes: notes.trim() || null,
      }
      await api.request(`/gyms/${gymId}/members/${memberId}/workout-assignments`, body(payload))
      onSuccess()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setSubmitting(false)
    }
  }

  if (!open) return null

  return (
    <Dialog onClose={onClose} title="Assign Workout Routine to Member">
      <form onSubmit={handleSubmit} className="dialog-form-container">
        {error && <Alert>{error}</Alert>}

        <div className="field">
          <label>Select Member *</label>
          <select value={memberId} onChange={(e) => setMemberId(Number(e.target.value))} required>
            {members.map((m) => (
              <option key={m.id} value={m.id}>
                {m.full_name} ({m.member_code}) - {m.status}
              </option>
            ))}
          </select>
        </div>

        <div className="field">
          <label>Select Workout Plan *</label>
          <select value={planId} onChange={(e) => setPlanId(Number(e.target.value))} required>
            {plans.map((p) => (
              <option key={p.id} value={p.id}>
                {p.name} ({p.goal.replace('_', ' ')} • {p.duration_weeks} wks)
              </option>
            ))}
          </select>
        </div>

        <div className="form-grid">
          <div className="field">
            <label>Start Date</label>
            <input
              type="date"
              value={startDate}
              onChange={(e) => setStartDate(e.target.value)}
              required
            />
          </div>

          <div className="field">
            <label>Target End Date (Optional)</label>
            <input
              type="date"
              value={endDate}
              onChange={(e) => setEndDate(e.target.value)}
            />
          </div>
        </div>

        <div className="field">
          <label>Coach Directives / Notes (Optional)</label>
          <textarea
            placeholder="e.g. Focus on progressive overload on bench press; keep 2 reps in reserve."
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            rows={3}
          />
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" onClick={onClose} disabled={submitting}>
            Cancel
          </button>
          <button type="submit" className="button primary" disabled={submitting}>
            {submitting ? 'Assigning...' : 'Confirm Assignment'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

// ==================== SUBCOMPONENT: ADD CUSTOM EXERCISE MODAL ====================

function CreateExerciseModal({
  open,
  onClose,
  gymId,
  onSuccess,
}: {
  open: boolean
  onClose: () => void
  gymId: number
  onSuccess: () => void
}) {
  const [name, setName] = useState('')
  const [muscleGroup, setMuscleGroup] = useState<MuscleGroup>('chest')
  const [equipment, setEquipment] = useState('')
  const [secondaryMuscles, setSecondaryMuscles] = useState('')
  const [instructions, setInstructions] = useState('')
  const [showAdvancedGuide, setShowAdvancedGuide] = useState(false)
  const [primaryMuscleDetail, setPrimaryMuscleDetail] = useState('')
  const [stabilizers, setStabilizers] = useState('')
  const [mindMuscleCue, setMindMuscleCue] = useState('')
  const [breathingPattern, setBreathingPattern] = useState('')
  const [setupStepsText, setSetupStepsText] = useState('')
  const [executionStepsText, setExecutionStepsText] = useState('')
  const [commonMistakesText, setCommonMistakesText] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault()
    if (!name.trim()) {
      setError('Please provide an exercise name.')
      return
    }

    setSubmitting(true)
    setError(null)

    try {
      const setupArr = setupStepsText.split('\n').map((s) => s.trim()).filter(Boolean)
      const execArr = executionStepsText.split('\n').map((s) => s.trim()).filter(Boolean)
      const mistakesArr = commonMistakesText.split('\n').map((s) => s.trim()).filter(Boolean)
      const secondaryArr = secondaryMuscles.split(',').map((s) => s.trim()).filter(Boolean)
      const stabilizersArr = stabilizers.split(',').map((s) => s.trim()).filter(Boolean)

      const muscleActivation =
        primaryMuscleDetail.trim() || secondaryArr.length > 0 || stabilizersArr.length > 0
          ? {
              primary: primaryMuscleDetail.trim() || muscleGroup.toUpperCase(),
              secondary: secondaryArr,
              stabilizers: stabilizersArr,
            }
          : null

      const payload: ExerciseCreate = {
        name: name.trim(),
        muscle_group: muscleGroup,
        equipment: equipment.trim() || null,
        secondary_muscles: secondaryMuscles.trim() || null,
        instructions: instructions.trim() || null,
        setup_steps: setupArr.length > 0 ? setupArr : null,
        execution_steps: execArr.length > 0 ? execArr : null,
        breathing_pattern: breathingPattern.trim() || null,
        mind_muscle_cue: mindMuscleCue.trim() || null,
        common_mistakes: mistakesArr.length > 0 ? mistakesArr : null,
        muscle_activation: muscleActivation,
      }
      await api.request(`/gyms/${gymId}/exercises`, body(payload))
      onSuccess()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setSubmitting(false)
    }
  }

  if (!open) return null

  return (
    <Dialog onClose={onClose} title="Add Custom Exercise to Library" className="dialog-wide">
      <form onSubmit={handleSubmit} className="dialog-form-container">
        {error && <Alert>{error}</Alert>}

        <div className="field">
          <label>Exercise Name *</label>
          <input
            type="text"
            placeholder="e.g. Incline Cable Hex Press"
            value={name}
            onChange={(e) => setName(e.target.value)}
            required
          />
        </div>

        <div className="form-grid">
          <div className="field">
            <label>Primary Muscle Group *</label>
            <select
              value={muscleGroup}
              onChange={(e) => setMuscleGroup(e.target.value as MuscleGroup)}
            >
              {MUSCLE_GROUPS.filter((m) => m.id !== 'all').map((m) => (
                <option key={m.id} value={m.id}>
                  {m.label}
                </option>
              ))}
            </select>
          </div>

          <div className="field">
            <label>Equipment Needed</label>
            <input
              type="text"
              placeholder="e.g. Cables, Bench, Dumbbells"
              value={equipment}
              onChange={(e) => setEquipment(e.target.value)}
            />
          </div>
        </div>

        <div className="field">
          <label>Secondary Muscles (Optional)</label>
          <input
            type="text"
            placeholder="e.g. Triceps, Anterior Deltoid"
            value={secondaryMuscles}
            onChange={(e) => setSecondaryMuscles(e.target.value)}
          />
        </div>

        <div className="field">
          <label>Execution Instructions (Optional)</label>
          <textarea
            placeholder="e.g. Set pulleys to chest height, lean slightly forward, push handles together with maximum squeeze."
            value={instructions}
            onChange={(e) => setInstructions(e.target.value)}
            rows={2}
          />
        </div>

        <div style={{ marginTop: '4px', marginBottom: '10px' }}>
          <button
            type="button"
            style={{
              background: 'transparent',
              border: 'none',
              color: '#d4af37',
              fontSize: '12px',
              fontWeight: 600,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
              padding: '4px 0',
            }}
            onClick={() => setShowAdvancedGuide((v) => !v)}
          >
            <Sparkles size={14} />
            {showAdvancedGuide
              ? 'Hide Biomechanical & Muscle Activation Details'
              : '+ Add Form Biomechanics & Muscle Activation Details (Optional)'}
          </button>
        </div>

        {showAdvancedGuide && (
          <div
            style={{
              padding: '14px',
              background: 'rgba(0, 0, 0, 0.25)',
              border: '1px solid #353a32',
              borderRadius: '8px',
              marginBottom: '16px',
              display: 'flex',
              flexDirection: 'column',
              gap: '12px',
            }}
          >
            <div className="form-grid">
              <div className="field">
                <label>Target Anatomical Muscle</label>
                <input
                  type="text"
                  placeholder="e.g. Sternal Pectoralis Major (Mid Chest)"
                  value={primaryMuscleDetail}
                  onChange={(e) => setPrimaryMuscleDetail(e.target.value)}
                />
              </div>

              <div className="field">
                <label>Stabilizers & Joint Protectors</label>
                <input
                  type="text"
                  placeholder="e.g. Rotator Cuff, Serratus Anterior"
                  value={stabilizers}
                  onChange={(e) => setStabilizers(e.target.value)}
                />
              </div>
            </div>

            <div className="field">
              <label>Mind-Muscle Connection Cue</label>
              <input
                type="text"
                placeholder="e.g. Drive hands inward at peak lockout without moving hands on the bar"
                value={mindMuscleCue}
                onChange={(e) => setMindMuscleCue(e.target.value)}
              />
            </div>

            <div className="field">
              <label>Breathing Rhythm Pattern</label>
              <input
                type="text"
                placeholder="e.g. Inhale on eccentric lowering; exhale past concentric sticking point"
                value={breathingPattern}
                onChange={(e) => setBreathingPattern(e.target.value)}
              />
            </div>

            <div className="field">
              <label>Phase 1: Setup Checklist (One step per line)</label>
              <textarea
                placeholder="1. Lie flat with eyes directly under the racked bar&#10;2. Pinch shoulder blades together and arch upper back&#10;3. Plant feet flat on the gym floor"
                value={setupStepsText}
                onChange={(e) => setSetupStepsText(e.target.value)}
                rows={3}
              />
            </div>

            <div className="field">
              <label>Phase 2: Movement Execution & Tempo (One step per line)</label>
              <textarea
                placeholder="1. Unrack and stabilize with locked elbows&#10;2. Lower under control over 2-3 seconds to mid-chest&#10;3. Press explosively upwards without losing scapular tightness"
                value={executionStepsText}
                onChange={(e) => setExecutionStepsText(e.target.value)}
                rows={3}
              />
            </div>

            <div className="field">
              <label>Common Mistakes & Safety Warnings (One per line)</label>
              <textarea
                placeholder="Flaring elbows out to 90 degrees risking shoulder injury&#10;Bouncing bar off sternum&#10;Excessive lower back arch lifting glutes off bench"
                value={commonMistakesText}
                onChange={(e) => setCommonMistakesText(e.target.value)}
                rows={3}
              />
            </div>
          </div>
        )}

        <div className="dialog-actions">
          <button type="button" className="button secondary" onClick={onClose} disabled={submitting}>
            Cancel
          </button>
          <button type="submit" className="button primary" disabled={submitting}>
            {submitting ? 'Saving...' : 'Add to Catalog'}
          </button>
        </div>
      </form>
    </Dialog>
  )
}

// ==================== SUBCOMPONENT: VIEW WORKOUT PLAN MODAL ====================

function ViewWorkoutPlanModal({
  plan,
  onClose,
  onAssign,
  onPreviewExercise,
}: {
  plan: WorkoutPlan
  onClose: () => void
  onAssign: () => void
  onPreviewExercise: (exercise: Exercise) => void
}) {
  return (
    <Dialog onClose={onClose} title={plan.name} className="dialog-wide">
      <div className="dialog-form-container">
        <div className="dialog-scrollable" style={{ maxHeight: '72vh' }}>
          {/* Top Banner */}
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: '12px',
              padding: '12px 16px',
              background: 'rgba(212, 175, 55, 0.08)',
              border: '1px solid rgba(212, 175, 55, 0.2)',
              borderRadius: '8px',
              marginBottom: '16px',
            }}
          >
            <div>
              <span style={{ fontSize: '11px', color: '#94a3b8' }}>Program Goal:</span>{' '}
              <strong style={{ color: '#d4af37', textTransform: 'capitalize' }}>
                {plan.goal.replace('_', ' ')}
              </strong>{' '}
              • <span style={{ color: '#cbd5e1' }}>{plan.difficulty}</span>
            </div>
            <div style={{ fontSize: '11px', color: '#34d399', fontWeight: 600 }}>
              {plan.duration_weeks} Weeks Schedule
            </div>
          </div>

          {plan.description && (
            <p style={{ fontSize: '12px', color: '#cbd5e1', marginBottom: '16px', lineHeight: 1.6 }}>
              {plan.description}
            </p>
          )}

          {/* Days breakdown */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
            {plan.days.map((day) => (
              <div
                key={day.id}
                style={{
                  background: '#1d221e',
                  border: '1px solid #2f362b',
                  borderRadius: '8px',
                  padding: '14px 16px',
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
                  <h4 style={{ fontSize: '14px', fontWeight: 700, color: '#f0ede4', margin: 0 }}>
                    <span style={{ color: '#d4af37', textTransform: 'capitalize' }}>
                      {day.day_of_week}:
                    </span>{' '}
                    {day.title}
                  </h4>
                  {day.is_rest_day ? (
                    <span
                      style={{
                        fontSize: '9px',
                        padding: '2px 8px',
                        borderRadius: '4px',
                        background: 'rgba(255, 255, 255, 0.06)',
                        color: '#94a3b8',
                      }}
                    >
                      Rest & Recovery
                    </span>
                  ) : (
                    <span style={{ fontSize: '10px', color: '#34d399', fontWeight: 600 }}>
                      {day.exercises.length} Exercises
                    </span>
                  )}
                </div>

                {!day.is_rest_day && day.exercises.length > 0 && (
                  <div className="table-scroll" style={{ marginTop: '10px' }}>
                    <table style={{ fontSize: '11px' }}>
                      <thead>
                        <tr>
                          <th style={{ padding: '6px 10px' }}>EXERCISE</th>
                          <th style={{ padding: '6px 10px' }}>SETS</th>
                          <th style={{ padding: '6px 10px' }}>REPS</th>
                          <th style={{ padding: '6px 10px' }}>REST</th>
                          <th style={{ padding: '6px 10px' }}>COACH NOTES</th>
                        </tr>
                      </thead>
                      <tbody>
                        {day.exercises.map((ex) => (
                          <tr key={ex.id}>
                            <td style={{ padding: '8px 10px' }}>
                              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '8px' }}>
                                <div>
                                  <strong style={{ color: '#f0ede4' }}>{ex.exercise.name}</strong>
                                  <small style={{ color: '#94a3b8', display: 'block' }}>
                                    {ex.exercise.muscle_group} • {ex.exercise.equipment || 'Gym'}
                                  </small>
                                </div>
                                <button
                                  type="button"
                                  onClick={() => onPreviewExercise(ex.exercise)}
                                  style={{
                                    background: 'rgba(52, 211, 153, 0.1)',
                                    border: '1px solid rgba(52, 211, 153, 0.3)',
                                    color: '#34d399',
                                    cursor: 'pointer',
                                    padding: '3px 8px',
                                    borderRadius: '4px',
                                    fontSize: '10px',
                                    fontWeight: 600,
                                    display: 'inline-flex',
                                    alignItems: 'center',
                                    gap: '4px',
                                    whiteSpace: 'nowrap',
                                  }}
                                  title="Preview form and muscle activation"
                                >
                                  <Activity size={12} />
                                  Guide
                                </button>
                              </div>
                            </td>
                            <td style={{ padding: '8px 10px' }}>{ex.sets}</td>
                            <td style={{ padding: '8px 10px' }}>{ex.reps}</td>
                            <td style={{ padding: '8px 10px' }}>{ex.rest_seconds}s</td>
                            <td style={{ padding: '8px 10px', color: '#94a3b8' }}>
                              {ex.notes || '—'}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            ))}
          </div>
        </div>

        <div className="dialog-actions">
          <button type="button" className="button secondary" onClick={onClose}>
            Close
          </button>
          <button type="button" className="button primary" onClick={onAssign}>
            <UserCheck size={14} />
            Assign this Routine
          </button>
        </div>
      </div>
    </Dialog>
  )
}

// ==================== SUBCOMPONENT: MEMBER TODAY WORKOUT & LOGS MODAL ====================

function MemberWorkoutAuditModal({
  assignment,
  gymId,
  onClose,
  onLogSuccess,
  onPreviewExercise,
}: {
  assignment: MemberWorkoutAssignment
  gymId: number
  onClose: () => void
  onLogSuccess: () => void
  onPreviewExercise: (exercise: Exercise) => void
}) {
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [todayWorkout, setTodayWorkout] = useState<TodayWorkout | null>(null)
  const [logs, setLogs] = useState<MemberWorkoutLog[]>([])
  const [loggingDone, setLoggingDone] = useState(false)
  const [durationMinutes, setDurationMinutes] = useState(45)
  const [feedback, setFeedback] = useState('')

  const fetchAuditData = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const [todayRes, logsRes] = await Promise.all([
        api.request<TodayWorkout>(`/gyms/${gymId}/members/${assignment.member_id}/today-workout`),
        api.request<{ items: MemberWorkoutLog[]; total: number }>(
          `/gyms/${gymId}/members/${assignment.member_id}/workout-logs`
        ),
      ])
      setTodayWorkout(todayRes)
      setLogs(logsRes.items || [])
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [gymId, assignment.member_id])

  useEffect(() => {
    fetchAuditData()
  }, [fetchAuditData])

  const handleRecordWorkout = async () => {
    setLoggingDone(true)
    try {
      await api.request(
        `/gyms/${gymId}/members/${assignment.member_id}/workout-logs`,
        body({
          workout_plan_id: assignment.workout_plan_id,
          duration_minutes: durationMinutes,
          completed_exercises_count: todayWorkout?.exercises.length || 0,
          total_exercises_count: todayWorkout?.exercises.length || 0,
          status: 'completed',
          feedback_notes: feedback.trim() || 'Floor coach marked session completed.',
        })
      )
      await fetchAuditData()
      onLogSuccess()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setLoggingDone(false)
    }
  }

  return (
    <Dialog onClose={onClose} title={`${assignment.member_name}'s Workout Center`} className="dialog-wide">
      <div className="dialog-form-container">
        {error && <Alert>{error}</Alert>}

        {loading ? (
          <div className="loading-state">
            <Spinner />
            <span>Fetching workout schedule and history...</span>
          </div>
        ) : (
          <div className="dialog-scrollable" style={{ maxHeight: '72vh' }}>
            {/* Member Card Header */}
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                padding: '12px 16px',
                background: 'rgba(255, 255, 255, 0.04)',
                border: '1px solid rgba(255, 255, 255, 0.08)',
                borderRadius: '8px',
                marginBottom: '16px',
              }}
            >
              <div>
                <strong style={{ color: '#f0ede4', fontSize: '14px' }}>{assignment.member_name}</strong>
                <span style={{ fontSize: '11px', color: '#94a3b8', marginLeft: '8px', fontFamily: 'monospace' }}>
                  ({assignment.member_code})
                </span>
                <span style={{ display: 'block', fontSize: '11px', color: '#d4af37', marginTop: '2px' }}>
                  Active Plan: {assignment.workout_plan_name}
                </span>
              </div>

              {todayWorkout?.is_completed_today ? (
                <span
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '5px',
                    fontSize: '11px',
                    padding: '4px 10px',
                    borderRadius: '20px',
                    background: 'rgba(52, 211, 153, 0.15)',
                    color: '#34d399',
                    border: '1px solid rgba(52, 211, 153, 0.3)',
                    fontWeight: 600,
                  }}
                >
                  <CheckCircle2 size={13} /> Completed Today
                </span>
              ) : (
                <span
                  style={{
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '5px',
                    fontSize: '11px',
                    padding: '4px 10px',
                    borderRadius: '20px',
                    background: 'rgba(245, 158, 11, 0.15)',
                    color: '#f59e0b',
                    border: '1px solid rgba(245, 158, 11, 0.3)',
                    fontWeight: 600,
                  }}
                >
                  <Clock size={13} /> Pending Today
                </span>
              )}
            </div>

            {/* Today's Prescribed Session */}
            <div className="form-section-card" style={{ marginBottom: '16px' }}>
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
                <span className="form-section-title" style={{ margin: 0 }}>
                  TODAY'S SCHEDULED SESSION ({todayWorkout?.day_of_week?.toUpperCase()})
                </span>
                <span style={{ fontSize: '12px', color: '#d4af37', fontWeight: 600 }}>
                  {todayWorkout?.day_title}
                </span>
              </div>

              {todayWorkout?.is_rest_day ? (
                <div style={{ padding: '12px', background: 'rgba(0, 0, 0, 0.2)', borderRadius: '6px', textAlign: 'center' }}>
                  <p style={{ fontSize: '12px', color: '#94a3b8', margin: 0 }}>
                    Today is an active recovery day according to the assigned schedule.
                  </p>
                </div>
              ) : todayWorkout?.exercises.length === 0 ? (
                <p style={{ fontSize: '12px', color: '#94a3b8', margin: 0 }}>
                  No exercises configured for today.
                </p>
              ) : (
                <div className="table-scroll">
                  <table style={{ fontSize: '11px' }}>
                    <thead>
                      <tr>
                        <th style={{ padding: '6px 10px' }}>EXERCISE</th>
                        <th style={{ padding: '6px 10px' }}>TARGET SETS</th>
                        <th style={{ padding: '6px 10px' }}>TARGET REPS</th>
                        <th style={{ padding: '6px 10px' }}>REST INTERVAL</th>
                      </tr>
                    </thead>
                    <tbody>
                      {todayWorkout?.exercises.map((ex) => (
                        <tr key={ex.id}>
                          <td style={{ padding: '8px 10px' }}>
                            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '8px' }}>
                              <div>
                                <strong style={{ color: '#f0ede4' }}>{ex.exercise.name}</strong>
                                <small style={{ color: '#94a3b8', display: 'block' }}>
                                  {ex.exercise.muscle_group} • {ex.exercise.equipment || 'Bodyweight'}
                                </small>
                              </div>
                              <button
                                type="button"
                                onClick={() => onPreviewExercise(ex.exercise)}
                                style={{
                                  background: 'rgba(52, 211, 153, 0.1)',
                                  border: '1px solid rgba(52, 211, 153, 0.3)',
                                  color: '#34d399',
                                  cursor: 'pointer',
                                  padding: '3px 8px',
                                  borderRadius: '4px',
                                  fontSize: '10px',
                                  fontWeight: 600,
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px',
                                  whiteSpace: 'nowrap',
                                }}
                                title="Preview form and muscle activation"
                              >
                                <Activity size={12} />
                                Guide
                              </button>
                            </div>
                          </td>
                          <td style={{ padding: '8px 10px' }}>{ex.sets}</td>
                          <td style={{ padding: '8px 10px' }}>{ex.reps}</td>
                          <td style={{ padding: '8px 10px' }}>{ex.rest_seconds}s</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}

              {/* Fast completion logger if not completed today */}
              {!todayWorkout?.is_completed_today && !todayWorkout?.is_rest_day && (
                <div
                  style={{
                    marginTop: '12px',
                    padding: '12px',
                    background: 'rgba(52, 211, 153, 0.06)',
                    border: '1px solid rgba(52, 211, 153, 0.2)',
                    borderRadius: '6px',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '12px',
                    flexWrap: 'wrap',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '11px' }}>
                    <Clock size={14} color="#34d399" />
                    <span>Duration:</span>
                    <input
                      type="number"
                      min="1"
                      max="180"
                      value={durationMinutes}
                      onChange={(e) => setDurationMinutes(Number(e.target.value))}
                      style={{ width: '60px', padding: '4px 6px', fontSize: '11px' }}
                    />
                    <span>mins</span>
                  </div>

                  <input
                    type="text"
                    placeholder="Coach feedback notes (optional)"
                    value={feedback}
                    onChange={(e) => setFeedback(e.target.value)}
                    style={{ flex: 1, minWidth: '180px', padding: '4px 8px', fontSize: '11px' }}
                  />

                  <button
                    type="button"
                    className="button primary small"
                    onClick={handleRecordWorkout}
                    disabled={loggingDone}
                  >
                    <Check size={14} />
                    {loggingDone ? 'Recording...' : 'Mark Session Completed'}
                  </button>
                </div>
              )}
            </div>

            {/* Past Workout Completion Logs */}
            <div className="form-section-card">
              <span className="form-section-title">WORKOUT LOGS HISTORY ({logs.length})</span>
              {logs.length === 0 ? (
                <p style={{ fontSize: '11px', color: '#94a3b8', margin: 0 }}>
                  No completed workout sessions recorded yet for this member.
                </p>
              ) : (
                <div className="table-scroll">
                  <table style={{ fontSize: '11px' }}>
                    <thead>
                      <tr>
                        <th style={{ padding: '6px 10px' }}>DATE</th>
                        <th style={{ padding: '6px 10px' }}>SESSION / DAY</th>
                        <th style={{ padding: '6px 10px' }}>DURATION</th>
                        <th style={{ padding: '6px 10px' }}>EXERCISES</th>
                        <th style={{ padding: '6px 10px' }}>STATUS</th>
                        <th style={{ padding: '6px 10px' }}>FEEDBACK</th>
                      </tr>
                    </thead>
                    <tbody>
                      {logs.map((log) => (
                        <tr key={log.id}>
                          <td style={{ padding: '8px 10px' }}>{log.log_date}</td>
                          <td style={{ padding: '8px 10px' }}>
                            <strong style={{ color: '#d4af37' }}>
                              {log.workout_plan_name || 'Workout'}
                            </strong>
                          </td>
                          <td style={{ padding: '8px 10px' }}>{log.duration_minutes || '—'} mins</td>
                          <td style={{ padding: '8px 10px' }}>
                            {log.completed_exercises_count} completed
                          </td>
                          <td style={{ padding: '8px 10px' }}>
                            <span style={{ color: '#34d399', fontWeight: 600 }}>{log.status}</span>
                          </td>
                          <td style={{ padding: '8px 10px', color: '#94a3b8' }}>
                            {log.feedback_notes || '—'}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}

        <div className="dialog-actions">
          <button type="button" className="button secondary" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </Dialog>
  )
}

// ==================== SUBCOMPONENT: EXERCISE PREVIEW MODAL ====================

function ExercisePreviewModal({
  exercise,
  onClose,
}: {
  exercise: Exercise
  onClose: () => void
}) {
  const primaryMuscle = exercise.muscle_activation?.primary || exercise.muscle_group.toUpperCase()
  const secondaryMuscles =
    exercise.muscle_activation?.secondary ||
    (exercise.secondary_muscles
      ? exercise.secondary_muscles.split(',').map((s) => s.trim())
      : [])
  const stabilizers = exercise.muscle_activation?.stabilizers || []

  const setupSteps =
    exercise.setup_steps && exercise.setup_steps.length > 0
      ? exercise.setup_steps
      : [
          'Set up equipment and ensure safety locks and collars are secured.',
          'Adopt a stable, balanced athletic stance with core braced.',
          'Align body and adjust seat/bench angles to targeted muscle line of pull.',
        ]

  const executionSteps =
    exercise.execution_steps && exercise.execution_steps.length > 0
      ? exercise.execution_steps
      : exercise.instructions
        ? [exercise.instructions]
        : [
            'Initiate movement with controlled eccentric lowering (2-3 seconds).',
            'Briefly pause at the point of maximum safe stretch without bouncing.',
            'Contract target muscle forcefully through concentric range to full contraction.',
          ]

  const commonMistakes =
    exercise.common_mistakes && exercise.common_mistakes.length > 0
      ? exercise.common_mistakes
      : [
          'Using excessive momentum or ego-lifting compromising strict form.',
          'Incomplete range of motion cutting off peak contraction or stretch.',
          'Loss of core stabilization or spinal neutral alignment.',
        ]

  const breathing =
    exercise.breathing_pattern ||
    'Inhale deeply on eccentric lowering to stabilize core; exhale forcefully on concentric effort.'

  const cue =
    exercise.mind_muscle_cue ||
    `Focus direct attention on squeezing the ${primaryMuscle} at peak contraction and controlling every inch of the negative stretch.`

  return (
    <Dialog onClose={onClose} title="Exercise Form & Muscle Activation" className="dialog-wide">
      <div className="dialog-form-container">
        <div className="dialog-scrollable" style={{ maxHeight: '74vh' }}>
          {/* Header Card */}
          <div
            style={{
              padding: '16px 20px',
              borderRadius: '8px',
              background: 'linear-gradient(135deg, rgba(32, 36, 33, 0.95), rgba(23, 26, 24, 0.98))',
              border: '1px solid #353a32',
              marginBottom: '16px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '8px', flexWrap: 'wrap' }}>
              <span
                style={{
                  fontSize: '10px',
                  padding: '3px 9px',
                  borderRadius: '20px',
                  fontWeight: 700,
                  textTransform: 'uppercase',
                  background: 'rgba(52, 211, 153, 0.15)',
                  color: '#34d399',
                  border: '1px solid rgba(52, 211, 153, 0.35)',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '4px',
                }}
              >
                <Target size={11} />
                {exercise.muscle_group}
              </span>

              {exercise.equipment && (
                <span
                  style={{
                    fontSize: '10px',
                    padding: '3px 9px',
                    borderRadius: '20px',
                    fontWeight: 600,
                    background: 'rgba(212, 175, 55, 0.15)',
                    color: '#d4af37',
                    border: '1px solid rgba(212, 175, 55, 0.3)',
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '4px',
                  }}
                >
                  <Dumbbell size={11} />
                  {exercise.equipment}
                </span>
              )}

              {exercise.is_custom ? (
                <span
                  style={{
                    fontSize: '10px',
                    padding: '3px 8px',
                    borderRadius: '20px',
                    fontWeight: 600,
                    background: 'rgba(212, 175, 55, 0.1)',
                    color: '#e2e8f0',
                    border: '1px solid rgba(212, 175, 55, 0.25)',
                  }}
                >
                  Custom Gym Exercise
                </span>
              ) : (
                <span
                  style={{
                    fontSize: '10px',
                    padding: '3px 8px',
                    borderRadius: '20px',
                    fontWeight: 600,
                    background: 'rgba(255, 255, 255, 0.06)',
                    color: '#94a3b8',
                  }}
                >
                  Master Exercise Catalog
                </span>
              )}
            </div>

            <h3 style={{ fontSize: '20px', fontWeight: 700, color: '#f0ede4', margin: '0 0 6px 0' }}>
              {exercise.name}
            </h3>

            {exercise.description && (
              <p style={{ fontSize: '12px', color: '#cbd5e1', margin: 0, lineHeight: 1.5 }}>
                {exercise.description}
              </p>
            )}
          </div>

          {/* Section 1: Muscle Activation & Anatomical Breakdown */}
          <div
            style={{
              padding: '16px',
              borderRadius: '8px',
              background: '#1d221e',
              border: '1px solid #2f362b',
              marginBottom: '16px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '14px' }}>
              <Zap size={16} style={{ color: '#d4af37' }} />
              <h4 style={{ fontSize: '13px', fontWeight: 700, color: '#d4af37', textTransform: 'uppercase', letterSpacing: '0.5px', margin: 0 }}>
                Target Muscle Impact & Activation
              </h4>
            </div>

            {/* Primary Target Muscle with Visual Load Meter */}
            <div
              style={{
                padding: '12px 14px',
                borderRadius: '6px',
                background: 'rgba(212, 175, 55, 0.08)',
                border: '1px solid rgba(212, 175, 55, 0.22)',
                marginBottom: '12px',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '6px' }}>
                <span style={{ fontSize: '11px', color: '#94a3b8', textTransform: 'uppercase', fontWeight: 600 }}>
                  Primary Agonist (Target Muscle)
                </span>
                <span style={{ fontSize: '11px', color: '#d4af37', fontWeight: 700 }}>
                  100% Direct Tension
                </span>
              </div>
              <div style={{ fontSize: '15px', fontWeight: 700, color: '#f0ede4', marginBottom: '8px' }}>
                {primaryMuscle}
              </div>
              <div style={{ width: '100%', height: '6px', borderRadius: '3px', background: 'rgba(0, 0, 0, 0.4)', overflow: 'hidden' }}>
                <div
                  style={{
                    width: '100%',
                    height: '100%',
                    background: 'linear-gradient(90deg, #d4af37, #34d399)',
                    borderRadius: '3px',
                  }}
                />
              </div>
            </div>

            {/* Secondary Synergists & Stabilizers */}
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '12px', marginBottom: '14px' }}>
              <div
                style={{
                  padding: '12px 14px',
                  borderRadius: '6px',
                  background: 'rgba(52, 211, 153, 0.05)',
                  border: '1px solid rgba(52, 211, 153, 0.18)',
                }}
              >
                <div style={{ fontSize: '10px', color: '#34d399', fontWeight: 700, textTransform: 'uppercase', marginBottom: '6px' }}>
                  Secondary Synergists (Assisting Movers)
                </div>
                {secondaryMuscles.length > 0 ? (
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px' }}>
                    {secondaryMuscles.map((sm, idx) => (
                      <span
                        key={idx}
                        style={{
                          fontSize: '11px',
                          padding: '2px 8px',
                          borderRadius: '4px',
                          background: 'rgba(52, 211, 153, 0.12)',
                          color: '#e2e8f0',
                          border: '1px solid rgba(52, 211, 153, 0.25)',
                        }}
                      >
                        {sm}
                      </span>
                    ))}
                  </div>
                ) : (
                  <span style={{ fontSize: '11px', color: '#94a3b8' }}>None specified</span>
                )}
              </div>

              <div
                style={{
                  padding: '12px 14px',
                  borderRadius: '6px',
                  background: 'rgba(255, 255, 255, 0.03)',
                  border: '1px solid rgba(255, 255, 255, 0.08)',
                }}
              >
                <div style={{ fontSize: '10px', color: '#94a3b8', fontWeight: 700, textTransform: 'uppercase', marginBottom: '6px' }}>
                  Stabilizers & Joint Protectors
                </div>
                {stabilizers.length > 0 ? (
                  <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px' }}>
                    {stabilizers.map((st, idx) => (
                      <span
                        key={idx}
                        style={{
                          fontSize: '11px',
                          padding: '2px 8px',
                          borderRadius: '4px',
                          background: 'rgba(255, 255, 255, 0.06)',
                          color: '#cbd5e1',
                          border: '1px solid rgba(255, 255, 255, 0.1)',
                        }}
                      >
                        {st}
                      </span>
                    ))}
                  </div>
                ) : (
                  <span style={{ fontSize: '11px', color: '#94a3b8' }}>Core, Rotator Cuff & Spine Stabilizers</span>
                )}
              </div>
            </div>

            {/* Mind-Muscle Connection Cue */}
            <div
              style={{
                padding: '12px 14px',
                borderRadius: '6px',
                background: 'linear-gradient(135deg, rgba(212, 175, 55, 0.12), rgba(32, 36, 33, 0.7))',
                border: '1px solid rgba(212, 175, 55, 0.3)',
                display: 'flex',
                alignItems: 'flex-start',
                gap: '10px',
              }}
            >
              <Sparkles size={16} style={{ color: '#d4af37', marginTop: '2px', flexShrink: 0 }} />
              <div>
                <div style={{ fontSize: '10px', color: '#d4af37', fontWeight: 700, textTransform: 'uppercase', marginBottom: '2px' }}>
                  Mind-Muscle Connection Cue
                </div>
                <p style={{ fontSize: '12px', color: '#f0ede4', margin: 0, lineHeight: 1.5, fontStyle: 'italic' }}>
                  "{cue}"
                </p>
              </div>
            </div>
          </div>

          {/* Section 2: Step-by-Step Form & Execution Guide */}
          <div
            style={{
              padding: '16px',
              borderRadius: '8px',
              background: '#1d221e',
              border: '1px solid #2f362b',
              marginBottom: '16px',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '14px' }}>
              <CheckCircle2 size={16} style={{ color: '#34d399' }} />
              <h4 style={{ fontSize: '13px', fontWeight: 700, color: '#34d399', textTransform: 'uppercase', letterSpacing: '0.5px', margin: 0 }}>
                Biomechanical Execution Guide
              </h4>
            </div>

            {/* Phase 1: Setup Checklist */}
            <div style={{ marginBottom: '16px' }}>
              <div style={{ fontSize: '11px', color: '#d4af37', fontWeight: 700, textTransform: 'uppercase', marginBottom: '8px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                <span style={{ display: 'inline-flex', alignItems: 'center', justifyContent: 'center', width: '18px', height: '18px', borderRadius: '50%', background: 'rgba(212, 175, 55, 0.2)', fontSize: '10px', color: '#d4af37' }}>
                  1
                </span>
                Setup & Alignment
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                {setupSteps.map((step, idx) => (
                  <div
                    key={idx}
                    style={{
                      display: 'flex',
                      alignItems: 'flex-start',
                      gap: '8px',
                      padding: '8px 10px',
                      background: 'rgba(0, 0, 0, 0.25)',
                      borderRadius: '4px',
                      fontSize: '12px',
                      color: '#e2e8f0',
                      lineHeight: 1.45,
                    }}
                  >
                    <span style={{ color: '#34d399', fontWeight: 700, fontSize: '11px', marginTop: '1px' }}>•</span>
                    <span>{step}</span>
                  </div>
                ))}
              </div>
            </div>

            {/* Phase 2: Movement & Range of Motion */}
            <div style={{ marginBottom: '16px' }}>
              <div style={{ fontSize: '11px', color: '#d4af37', fontWeight: 700, textTransform: 'uppercase', marginBottom: '8px', display: 'flex', alignItems: 'center', gap: '6px' }}>
                <span style={{ display: 'inline-flex', alignItems: 'center', justifyContent: 'center', width: '18px', height: '18px', borderRadius: '50%', background: 'rgba(212, 175, 55, 0.2)', fontSize: '10px', color: '#d4af37' }}>
                  2
                </span>
                Movement Execution & Tempo
              </div>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
                {executionSteps.map((step, idx) => (
                  <div
                    key={idx}
                    style={{
                      display: 'flex',
                      alignItems: 'flex-start',
                      gap: '8px',
                      padding: '8px 10px',
                      background: 'rgba(0, 0, 0, 0.25)',
                      borderRadius: '4px',
                      fontSize: '12px',
                      color: '#e2e8f0',
                      lineHeight: 1.45,
                    }}
                  >
                    <span style={{ color: '#d4af37', fontWeight: 700, fontSize: '11px', marginTop: '1px' }}>{idx + 1}.</span>
                    <span>{step}</span>
                  </div>
                ))}
              </div>
            </div>

            {/* Breathing Rhythm Banner */}
            <div
              style={{
                padding: '10px 14px',
                borderRadius: '6px',
                background: 'rgba(56, 189, 248, 0.08)',
                border: '1px solid rgba(56, 189, 248, 0.25)',
                display: 'flex',
                alignItems: 'center',
                gap: '10px',
              }}
            >
              <Activity size={15} style={{ color: '#38bdf8', flexShrink: 0 }} />
              <div>
                <span style={{ fontSize: '10px', color: '#38bdf8', fontWeight: 700, textTransform: 'uppercase' }}>
                  Breathing Rhythm:
                </span>{' '}
                <span style={{ fontSize: '12px', color: '#e2e8f0' }}>{breathing}</span>
              </div>
            </div>
          </div>

          {/* Section 3: Common Mistakes & Injury Prevention */}
          <div
            style={{
              padding: '16px',
              borderRadius: '8px',
              background: 'rgba(239, 68, 68, 0.06)',
              border: '1px solid rgba(239, 68, 68, 0.25)',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '12px' }}>
              <AlertCircle size={16} style={{ color: '#f87171' }} />
              <h4 style={{ fontSize: '13px', fontWeight: 700, color: '#f87171', textTransform: 'uppercase', letterSpacing: '0.5px', margin: 0 }}>
                Common Mistakes & Safety Warnings
              </h4>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '6px' }}>
              {commonMistakes.map((mistake, idx) => (
                <div
                  key={idx}
                  style={{
                    display: 'flex',
                    alignItems: 'flex-start',
                    gap: '8px',
                    padding: '8px 10px',
                    background: 'rgba(0, 0, 0, 0.2)',
                    borderRadius: '4px',
                    fontSize: '12px',
                    color: '#fca5a5',
                    lineHeight: 1.4,
                  }}
                >
                  <span style={{ color: '#f87171', fontWeight: 700, fontSize: '12px', marginTop: '1px' }}>✕</span>
                  <span>{mistake}</span>
                </div>
              ))}
            </div>
          </div>
        </div>

        <div className="dialog-actions">
          <button type="button" className="button primary" onClick={onClose}>
            Got It
          </button>
        </div>
      </div>
    </Dialog>
  )
}

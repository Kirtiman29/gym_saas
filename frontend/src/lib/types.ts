export type GymStatus = 'active' | 'inactive' | 'suspended'
export type GymRole = 'owner' | 'trainer' | 'staff' | 'member'

export interface User {
  id: number
  full_name: string
  email: string
  is_active: boolean
  is_email_verified: boolean
  is_platform_admin: boolean
}

export interface Gym {
  id: number
  name: string
  address: string | null
  phone: string | null
  email: string | null
  logo_url: string | null
  status: GymStatus
}

export interface GymCreate {
  name: string
  address?: string | null
  phone?: string | null
  email?: string | null
}

export interface Membership {
  gym: Gym
  role: GymRole
}

export interface TokenPair {
  access_token: string
  refresh_token: string
  token_type: string
  expires_in: number
}

export interface Registration {
  user: User
  gym: Gym
  message: string
}

export type GymUpdate = Pick<Gym, 'name' | 'address' | 'phone' | 'email' | 'logo_url'>

export interface MembershipPlan {
  id: number
  gym_id: number
  name: string
  description: string | null
  price: string
  currency: 'INR'
  duration_value: number
  duration_unit: 'days' | 'months'
  is_active: boolean
  created_at: string
  updated_at: string
}

export interface PlanList {
  items: MembershipPlan[]
  total: number
  offset: number
  limit: number
}

export type MemberStatus = 'active' | 'inactive' | 'blocked'
export type Gender = 'male' | 'female' | 'other'

export interface Member {
  id: number
  gym_id: number
  user_id: number | null
  member_code: string
  full_name: string
  phone: string
  email: string | null
  gender: Gender | null
  date_of_birth: string | null
  joining_date: string
  emergency_contact_name: string | null
  emergency_contact_phone: string | null
  address: string | null
  photo_url: string | null
  status: MemberStatus
  assigned_trainer_id?: number | null
  assigned_trainer_name?: string | null
  notes: string | null
  created_at: string
  updated_at: string
}

export interface MemberStats {
  total: number
  active: number
  inactive: number
  blocked: number
  expiring_soon?: number
}

export interface MemberList {
  items: Member[]
  total: number
  offset: number
  limit: number
  stats: MemberStats
}

export interface MemberCreate {
  full_name: string
  phone: string
  email?: string | null
  gender?: Gender | null
  date_of_birth?: string | null
  joining_date?: string | null
  emergency_contact_name?: string | null
  emergency_contact_phone?: string | null
  address?: string | null
  notes?: string | null
  member_code?: string | null
  status?: MemberStatus
  assigned_trainer_id?: number | null
}

export interface MemberUpdate {
  full_name?: string
  phone?: string
  email?: string | null
  gender?: Gender | null
  date_of_birth?: string | null
  joining_date?: string
  emergency_contact_name?: string | null
  emergency_contact_phone?: string | null
  address?: string | null
  notes?: string | null
  member_code?: string
  status?: MemberStatus
  assigned_trainer_id?: number | null
}

export interface AdminCounts {
  total: number
  active: number
  inactive: number
  suspended: number
}

export interface AdminGym extends Gym {
  owners: Array<Pick<User, 'id' | 'full_name' | 'email' | 'is_active' | 'is_email_verified'> & { membership_active: boolean }>
}

export interface AuditEntry {
  id: number
  actor_id: number | null
  actor_name: string | null
  gym_id: number | null
  gym_name: string | null
  event: string
  created_at: string
}

export interface AuditList {
  items: AuditEntry[]
  total: number
  offset: number
  limit: number
}

export type MembershipStatus = 'active' | 'upcoming' | 'expired' | 'frozen' | 'cancelled'

export interface MemberMembership {
  id: number
  gym_id: number
  member_id: number
  plan_id: number | null
  plan_name_snapshot: string
  agreed_price: string
  currency: string
  start_date: string
  end_date: string
  status: MembershipStatus
  frozen_at: string | null
  freeze_reason: string | null
  cancellation_reason: string | null
  notes: string | null
  created_at: string
  updated_at: string
  days_remaining: number
  is_expiring_soon: boolean
}

export interface MembershipList {
  items: MemberMembership[]
  total: number
  offset: number
  limit: number
}

export interface ExpiringSummary {
  expiring_7_days: number
  expiring_15_days: number
  expiring_30_days: number
}

export interface MembershipAssign {
  member_id: number
  plan_id: number
  agreed_price?: number | string | null
  start_date?: string | null
  end_date?: string | null
  notes?: string | null
}

export interface MembershipRenew {
  plan_id?: number | null
  agreed_price?: number | string | null
  start_date?: string | null
  end_date?: string | null
  notes?: string | null
}

export interface MembershipFreeze {
  reason?: string | null
}

export interface MembershipCancel {
  reason?: string | null
}

export type PaymentMethod = 'cash' | 'upi' | 'card' | 'bank_transfer' | 'cheque' | 'other'
export type PaymentStatus = 'paid' | 'partial' | 'pending' | 'refunded'

export interface Payment {
  id: number
  gym_id: number
  member_id: number
  membership_id: number | null
  receipt_number: string
  amount_paid: string
  total_amount: string
  balance_due: string
  payment_method: PaymentMethod
  payment_status: PaymentStatus
  transaction_reference: string | null
  notes: string | null
  collected_by_user_id: number | null
  payment_date: string
  created_at: string
  updated_at: string
  member_name?: string | null
  member_code?: string | null
  plan_name?: string | null
  collector_name?: string | null
}

export interface PaymentCreate {
  member_id: number
  membership_id?: number | null
  amount_paid: number | string
  total_amount?: number | string | null
  payment_method?: PaymentMethod
  transaction_reference?: string | null
  notes?: string | null
  receipt_number?: string | null
  payment_date?: string | null
}

export interface PaymentCollectDue {
  membership_id: number
  amount_paid: number | string
  payment_method?: PaymentMethod
  transaction_reference?: string | null
  notes?: string | null
  receipt_number?: string | null
  payment_date?: string | null
}

export interface PaymentList {
  items: Payment[]
  total: number
  offset: number
  limit: number
}

export interface FinancialSummary {
  today_collection: string
  this_month_collection: string
  total_collected: string
  total_outstanding_dues: string
  by_method: Record<string, string>
}

export interface DueItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  membership_id: number
  plan_name: string
  agreed_price: string
  total_paid: string
  balance_due: string
  latest_payment_date: string | null
  validity_period: string
  status: string
}

export interface DueList {
  items: DueItem[]
  total_dues_amount: string
  total_members_count: number
}

export interface ReceiptDetail {
  payment: Payment
  gym: {
    id: number
    name: string
    phone: string | null
    email: string | null
    address: string | null
  }
  member: {
    id: number
    full_name: string
    member_code: string
    phone: string
    email: string | null
  }
  membership_plan_name: string | null
  validity_period: string | null
  collector_name: string | null
}

export type PunchSource = 'desk_manual' | 'member_app_qr' | 'staff_scan' | 'biometric'
export type AttendanceStatus = 'inside' | 'completed' | 'auto_checked_out'

export interface AttendanceRecord {
  id: number
  gym_id: number
  member_id: number
  membership_id: number | null
  check_in_time: string
  check_out_time: string | null
  attendance_date: string
  duration_minutes: number | null
  punch_source: PunchSource
  status: AttendanceStatus
  notes: string | null
  recorded_by_user_id: number | null
  created_at: string
  updated_at: string
  member_name: string
  member_code: string
  member_phone: string | null
  member_photo_url: string | null
  plan_name: string | null
  recorder_name: string | null
  membership_status: string | null
  membership_days_remaining: number | null
  membership_is_expiring_soon: boolean
  balance_due: string
}

export interface LiveFloorRosterItem {
  attendance_id: number
  member_id: number
  member_name: string
  member_code: string
  member_phone: string | null
  member_photo_url: string | null
  check_in_time: string
  minutes_inside: number
  plan_name: string | null
  membership_status: string | null
  membership_is_expiring_soon: boolean
  balance_due: string
  punch_source: PunchSource
}

export interface LiveFloorSummary {
  currently_inside_count: number
  crowd_level: 'low' | 'moderate' | 'high' | 'peak'
  items: LiveFloorRosterItem[]
}

export interface AttendanceAnalyticsSummary {
  today_checkins: number
  currently_on_floor: number
  avg_duration_minutes: number
  month_total_visits: number
  absentee_7_days_count: number
  peak_hours_description: string | null
}

export interface AbsenteeMemberItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  email: string | null
  photo_url: string | null
  plan_name: string | null
  membership_status: string | null
  days_since_last_visit: number | null
  last_visit_date: string | null
}

export interface AttendanceList {
  items: AttendanceRecord[]
  total: number
  offset: number
  limit: number
}

export interface MemberAttendanceStats {
  member_id: number
  total_visits_lifetime: number
  visits_this_month: number
  current_streak_days: number
  last_visit_at: string | null
  avg_duration_minutes: number
  recent_history: AttendanceRecord[]
}

export interface MemberDigitalPass {
  member_id: number
  member_code: string
  full_name: string
  photo_url: string | null
  gym_name: string
  gym_logo_url: string | null
  plan_name: string | null
  membership_status: string | null
  valid_until: string | null
  qr_data: string
  qr_image: string
  balance_due: string
}

export interface DashboardKPIs {
  today_checkins: number
  currently_on_floor: number
  crowd_level: 'low' | 'moderate' | 'high' | 'peak'
  today_collection: string
  this_month_collection: string
  total_active_members: number
  total_members: number
  expiring_soon_count: number
  total_dues_amount: string
  absentee_count: number
}

export interface DashboardLiveFloorItem {
  attendance_id: number
  member_id: number
  member_name: string
  member_code: string
  member_photo_url: string | null
  check_in_time: string
  minutes_inside: number
  plan_name: string | null
}

export interface DashboardExpiringItem {
  membership_id: number
  member_id: number
  member_name: string
  member_code: string
  phone: string
  plan_name: string
  end_date: string
  days_remaining: number
}

export interface DashboardDueItem {
  membership_id: number
  member_id: number
  member_name: string
  member_code: string
  phone: string
  plan_name: string
  agreed_price: string
  total_paid: string
  balance_due: string
}

export interface DashboardAbsenteeItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  last_visit_date: string | null
  days_since_last_visit: number | null
}

export interface DashboardActivityItem {
  id: string
  activity_type: 'check_in' | 'check_out' | 'payment' | 'member_joined'
  timestamp: string
  title: string
  description: string
  member_name: string | null
  member_code: string | null
  amount: string | null
}

export interface DashboardOverview {
  gym_id: number
  gym_name: string
  kpis: DashboardKPIs
  live_floor: DashboardLiveFloorItem[]
  expiring_soon: DashboardExpiringItem[]
  pending_dues: DashboardDueItem[]
  absentees: DashboardAbsenteeItem[]
  recent_activity: DashboardActivityItem[]
}

export interface StaffMember {
  is_email_verified?: boolean
  gym_user_id: number
  user_id: number
  full_name: string
  email: string
  phone: string | null
  role: 'owner' | 'trainer' | 'staff'
  is_active: boolean
  assigned_trainees_count: number
  created_at: string
}

export interface StaffSummary {
  total_staff: number
  active_trainers: number
  active_front_desk: number
  total_assigned_trainees: number
}

export interface StaffList {
  summary: StaffSummary
  items: StaffMember[]
}

export interface StaffCreate {
  full_name: string
  email: string
  phone?: string | null
  role: 'trainer' | 'staff'
  password?: string | null
}

export interface StaffUpdate {
  role?: 'trainer' | 'staff'
  is_active?: boolean
}

export interface TraineeItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  status: string
  plan_name: string | null
  joining_date: string | null
}

export interface TrainerTraineesList {
  trainer_user_id: number
  trainer_name: string
  trainees: TraineeItem[]
}

// Reports & Analytics Types
export interface DailyCollectionItem {
  date: string
  amount: string
  count: number
}

export interface PaymentMethodBreakdownItem {
  method: string
  label: string
  amount: string
  count: number
  percentage: number
}

export interface ReportTransactionItem {
  id: number
  receipt_number: string
  payment_date: string
  member_name: string
  member_code: string
  amount_paid: string
  total_amount: string
  balance_due: string
  payment_method: string
  payment_status: string
  notes?: string | null
}

export interface FinancialReport {
  start_date: string
  end_date: string
  total_collected: string
  total_transactions: number
  total_outstanding_dues: string
  defaulters_count: number
  average_transaction_value: string
  by_payment_method: PaymentMethodBreakdownItem[]
  daily_collections: DailyCollectionItem[]
  recent_transactions: ReportTransactionItem[]
}

export interface PlanDistributionItem {
  plan_name: string
  active_count: number
  total_assigned: number
  revenue_generated: string
}

export interface ExpiringMemberItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  plan_name: string
  end_date: string
  days_remaining: number
  status: string
}

export interface MembershipsReport {
  start_date: string
  end_date: string
  total_members: number
  new_registrations: number
  active_members: number
  inactive_members: number
  expiring_in_7_days: number
  expiring_in_30_days: number
  expired_count: number
  plan_distribution: PlanDistributionItem[]
  expiring_members: ExpiringMemberItem[]
}

export interface HourlyDistributionItem {
  hour: number
  label: string
  checkin_count: number
  percentage: number
}

export interface DailyAttendanceItem {
  date: string
  checkins: number
  unique_members: number
}

export interface AttendanceReport {
  start_date: string
  end_date: string
  total_checkins: number
  unique_members_attended: number
  average_daily_footfall: number
  average_duration_minutes: number
  busiest_hour: string
  busiest_day: string | null
  hourly_distribution: HourlyDistributionItem[]
  daily_attendance: DailyAttendanceItem[]
}

export interface DueReportItem {
  member_id: number
  member_name: string
  member_code: string
  phone: string
  membership_id: number | null
  plan_name: string
  total_amount: string
  amount_paid: string
  balance_due: string
  last_payment_date: string | null
}

export interface DuesReport {
  total_dues_amount: string
  defaulters_count: number
  items: DueReportItem[]
}

// ==================== WORKOUT MANAGEMENT ENGINE (MODULE 10) ====================

export type MuscleGroup =
  | 'chest'
  | 'back'
  | 'shoulders'
  | 'biceps'
  | 'triceps'
  | 'legs'
  | 'core'
  | 'cardio'
  | 'full_body'

export type WorkoutGoal =
  | 'strength'
  | 'fat_loss'
  | 'muscle_building'
  | 'endurance'
  | 'general_fitness'

export type DifficultyLevel = 'beginner' | 'intermediate' | 'advanced'

export type DayOfWeek =
  | 'monday'
  | 'tuesday'
  | 'wednesday'
  | 'thursday'
  | 'friday'
  | 'saturday'
  | 'sunday'

export interface MuscleActivationInfo {
  primary?: string
  secondary?: string[]
  stabilizers?: string[]
}

export interface Exercise {
  id: number
  gym_id: number | null
  name: string
  description: string | null
  muscle_group: MuscleGroup
  secondary_muscles: string | null
  equipment: string | null
  instructions: string | null
  media_url: string | null
  is_custom: boolean
  setup_steps?: string[] | null
  execution_steps?: string[] | null
  breathing_pattern?: string | null
  mind_muscle_cue?: string | null
  common_mistakes?: string[] | null
  muscle_activation?: MuscleActivationInfo | null
  created_at: string
  updated_at: string
}

export interface ExerciseCreate {
  name: string
  muscle_group: MuscleGroup
  description?: string | null
  secondary_muscles?: string | null
  equipment?: string | null
  instructions?: string | null
  media_url?: string | null
  setup_steps?: string[] | null
  execution_steps?: string[] | null
  breathing_pattern?: string | null
  mind_muscle_cue?: string | null
  common_mistakes?: string[] | null
  muscle_activation?: MuscleActivationInfo | null
}

export interface WorkoutPlanExercise {
  id: number
  workout_plan_day_id: number
  exercise_id: number
  order_index: number
  sets: number
  reps: string
  rest_seconds: number
  notes: string | null
  exercise: Exercise
}

export interface WorkoutPlanExerciseCreate {
  exercise_id: number
  order_index?: number
  sets: number
  reps: string
  rest_seconds: number
  notes?: string | null
}

export interface WorkoutPlanDay {
  id: number
  workout_plan_id: number
  day_of_week: DayOfWeek
  title: string
  is_rest_day: boolean
  order_index: number
  exercises: WorkoutPlanExercise[]
}

export interface WorkoutPlanDayCreate {
  day_of_week: DayOfWeek
  title: string
  is_rest_day?: boolean
  order_index?: number
  exercises?: WorkoutPlanExerciseCreate[]
}

export interface WorkoutPlan {
  id: number
  gym_id: number
  created_by_user_id: number | null
  name: string
  description: string | null
  goal: WorkoutGoal
  difficulty: DifficultyLevel
  duration_weeks: number
  is_active: boolean
  created_at: string
  updated_at: string
  days: WorkoutPlanDay[]
  assigned_members_count: number
}

export interface WorkoutPlanCreate {
  name: string
  description?: string | null
  goal: WorkoutGoal
  difficulty: DifficultyLevel
  duration_weeks: number
  days: WorkoutPlanDayCreate[]
}

export interface MemberWorkoutAssignment {
  id: number
  gym_id: number
  member_id: number
  member_name: string
  member_code: string
  workout_plan_id: number
  workout_plan_name: string
  goal: WorkoutGoal
  difficulty: DifficultyLevel
  assigned_by_user_id: number | null
  assigned_by_name: string | null
  start_date: string
  end_date: string | null
  is_active: boolean
  notes: string | null
  created_at: string
}

export interface AssignWorkoutPayload {
  workout_plan_id: number
  start_date?: string | null
  end_date?: string | null
  notes?: string | null
}

export interface MemberWorkoutLog {
  id: number
  gym_id: number
  member_id: number
  workout_plan_id: number | null
  workout_plan_name: string | null
  workout_plan_day_id: number | null
  day_title: string | null
  log_date: string
  duration_minutes: number | null
  completed_exercises_count: number
  total_exercises_count: number
  status: string
  feedback_notes: string | null
  created_at: string
}

export interface TodayWorkout {
  has_active_plan: boolean
  member_id: number
  member_name: string
  plan_id: number | null
  plan_name: string | null
  day_of_week: DayOfWeek
  is_rest_day: boolean
  day_title: string | null
  exercises: WorkoutPlanExercise[]
  is_completed_today: boolean
}






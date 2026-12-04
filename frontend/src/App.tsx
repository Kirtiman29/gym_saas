import type { ReactNode } from 'react'
import { Link, Navigate, Route, Routes } from 'react-router'
import { Alert, Brand, Spinner } from './components/ui'
import Shell from './components/Shell'
import { useAuth } from './context/AuthContext'
import { ClubProvider } from './context/ClubContext'
import { PasswordRecovery, Register, SignIn, VerifyEmail } from './pages/AuthPages'
import Overview from './pages/Overview'
import Clubs from './pages/Clubs'
import ClubSettings from './pages/ClubSettings'
import Profile from './pages/Profile'
import Admin from './pages/Admin'
import AdminGymDetails from './pages/AdminGymDetails'
import AdminAudit from './pages/AdminAudit'
import Plans from './pages/Plans'
import Members from './pages/Members'
import Payments from './pages/Payments'
import Attendance from './pages/Attendance'
import Staff from './pages/Staff'
import Reports from './pages/Reports'
import Workouts from './pages/Workouts'

function Protected({ children, admin = false }: { children: ReactNode; admin?: boolean }) {
  const { user } = useAuth()
  if (!user) return <Navigate to="/sign-in" replace />
  if (!user.is_email_verified) return <Navigate to="/verify-email" replace />
  if (admin && !user.is_platform_admin) return <Navigate to="/" replace />
  return children
}

export default function App() {
  const { user, loading, error, reload } = useAuth()

  if (loading) {
    return (
      <div className="boot-screen">
        <Brand />
        <Spinner />
      </div>
    )
  }

  if (error) {
    return (
      <div className="boot-screen">
        <Brand />
        <div className="boot-error">
          <Alert>{error}</Alert>
          <button className="button primary" onClick={() => void reload()} type="button">
            Reconnect to workspace
          </button>
        </div>
      </div>
    )
  }

  return (
    <Routes>
      <Route path="/sign-in" element={<SignIn />} />
      <Route path="/register" element={<Register />} />
      <Route path="/verify-email" element={<VerifyEmail />} />
      <Route path="/forgot-password" element={<PasswordRecovery />} />
      <Route path="/reset-password" element={<PasswordRecovery reset />} />
      <Route path="/accept-invitation" element={<PasswordRecovery reset invitation />} />

      <Route
        element={
          <Protected>
            <ClubProvider>
              <Shell />
            </ClubProvider>
          </Protected>
        }
      >
        <Route index element={user?.is_platform_admin ? <Navigate to="/admin" replace /> : <Overview />} />
        <Route path="/clubs" element={<Clubs />} />
        <Route path="/clubs/:id" element={<ClubSettings />} />
        <Route path="/members" element={<Members />} />
        <Route path="/plans" element={<Plans />} />
        <Route path="/payments" element={<Payments />} />
        <Route path="/attendance" element={<Attendance />} />
        <Route path="/staff" element={<Staff />} />
        <Route path="/workouts" element={<Workouts />} />
        <Route path="/reports" element={<Reports />} />
        <Route path="/profile" element={<Profile />} />
        <Route path="/admin/gyms/:id" element={<Protected admin><AdminGymDetails /></Protected>} />
        <Route path="/admin/audit" element={<Protected admin><AdminAudit /></Protected>} />
        <Route
          path="/admin"
          element={
            <Protected admin>
              <Admin />
            </Protected>
          }
        />
      </Route>

      <Route
        path="*"
        element={
          <div className="boot-screen">
            <Brand />
            <h1>A little off the beaten path.</h1>
            <p className="muted">This page doesn’t exist.</p>
            <Link to="/" className="button primary">
              Back to your workspace
            </Link>
          </div>
        }
      />
    </Routes>
  )
}

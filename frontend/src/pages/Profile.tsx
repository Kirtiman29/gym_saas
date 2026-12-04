import { Check, Info, LogOut, Mail, ShieldCheck, UserRound } from 'lucide-react'
import { useState } from 'react'
import { Link } from 'react-router'
import { useAuth } from '../context/AuthContext'
import { Alert, Dialog, PageTitle, Status } from '../components/ui'
import { errorMessage } from '../lib/api'

export default function Profile() {
  const { user, logout } = useAuth()
  const [confirmAll, setConfirmAll] = useState(false)
  const [confirmSingle, setConfirmSingle] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  if (!user) return null

  const initials = user.full_name
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((s) => s[0])
    .join('')
    .toUpperCase()

  async function handleLogoutSingle() {
    setBusy(true)
    setError('')
    try {
      await logout(false)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  async function handleLogoutAll() {
    setBusy(true)
    setError('')
    try {
      await logout(true)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <>
      <PageTitle
        eyebrow="A SPACE THAT’S YOURS"
        title="Your account, considered."
        description="Your identity, your access and session security."
      />

      <div className="profile-layout">
        <section className="panel profile-card">
          <div className="profile-cover" />
          <div className="profile-avatar">{initials}</div>
          <h2>{user.full_name}</h2>
          <p className="muted">{user.email}</p>
          <Status value={user.is_email_verified ? 'active' : 'inactive'} />
          <div className="profile-card-bottom">
            <ShieldCheck size={17} />
            {user.is_platform_admin ? 'Platform administrator' : 'Aurum Club account'}
          </div>
        </section>

        <div>
          <section className="panel account-details">
            <div className="panel-heading">
              <div>
                <p className="eyebrow">THE ESSENTIALS</p>
                <h2>Personal details.</h2>
              </div>
              <UserRound size={21} />
            </div>

            <div
              className="alert"
              style={{
                background: '#232921',
                borderColor: '#4e5843',
                color: '#c4ceb8',
                marginBottom: '20px',
              }}
            >
              <Info size={17} style={{ color: '#d8c08b' }} />
              <span>
                Personal details are currently read-only. Profile editing API will be available in an upcoming release.
              </span>
            </div>

            <dl className="detail-list">
              <div>
                <dt>Full name</dt>
                <dd>{user.full_name}</dd>
              </div>
              <div>
                <dt>Email address</dt>
                <dd>{user.email}</dd>
              </div>
              <div>
                <dt>Email verification</dt>
                <dd className="verified-value">
                  {user.is_email_verified ? (
                    <>
                      <Check size={15} />
                      Verified
                    </>
                  ) : (
                    'Unverified'
                  )}
                </dd>
              </div>
              <div>
                <dt>Account status</dt>
                <dd>{user.is_active ? 'Active' : 'Disabled'}</dd>
              </div>
              <div>
                <dt>Role type</dt>
                <dd>{user.is_platform_admin ? 'Platform Administrator' : 'Club Member / Owner'}</dd>
              </div>
            </dl>
          </section>

          <section className="panel account-security">
            <div className="panel-heading">
              <div>
                <p className="eyebrow">PEACE OF MIND, BUILT IN</p>
                <h2>Access & security.</h2>
              </div>
              <ShieldCheck size={21} />
            </div>

            <div className="security-action">
              <span className="shortcut-icon">
                <Mail size={19} />
              </span>
              <div>
                <strong>A fresh password</strong>
                <p>Request an email to securely reset your password.</p>
              </div>
              <Link to="/forgot-password" className="button secondary small">
                Reset password
              </Link>
            </div>

            <div className="security-action">
              <span className="shortcut-icon">
                <LogOut size={19} />
              </span>
              <div>
                <strong>Sign out current session</strong>
                <p>Sign out only from this current browser session.</p>
              </div>
              <button
                type="button"
                className="button secondary small"
                onClick={() => {
                  setError('')
                  setConfirmSingle(true)
                }}
              >
                Sign out
              </button>
            </div>

            <div className="security-action">
              <span className="shortcut-icon">
                <LogOut size={19} />
              </span>
              <div>
                <strong>Sign out everywhere</strong>
                <p>Revoke all active sessions on every device, including this one.</p>
              </div>
              <button
                type="button"
                className="button secondary small"
                onClick={() => {
                  setError('')
                  setConfirmAll(true)
                }}
              >
                Sign out all
              </button>
            </div>
          </section>
        </div>
      </div>

      {confirmSingle && (
        <Dialog title="Sign out" onClose={() => !busy && setConfirmSingle(false)}>
          <p className="muted">Are you sure you want to sign out of this session?</p>
          {error && <Alert>{error}</Alert>}
          <div className="dialog-actions">
            <button
              disabled={busy}
              className="button secondary"
              type="button"
              onClick={() => setConfirmSingle(false)}
            >
              Cancel
            </button>
            <button
              disabled={busy}
              className="button primary"
              type="button"
              onClick={handleLogoutSingle}
            >
              {busy ? 'Signing out…' : 'Sign out'}
            </button>
          </div>
        </Dialog>
      )}

      {confirmAll && (
        <Dialog title="Sign out on all devices" onClose={() => !busy && setConfirmAll(false)}>
          <p className="muted">
            This immediately signs you out on every phone, computer, and tab. You will need to sign in
            again to access your workspace.
          </p>
          {error && <Alert>{error}</Alert>}
          <div className="dialog-actions">
            <button
              disabled={busy}
              className="button secondary"
              type="button"
              onClick={() => setConfirmAll(false)}
            >
              Cancel
            </button>
            <button
              disabled={busy}
              className="button primary"
              type="button"
              onClick={handleLogoutAll}
            >
              {busy ? 'Signing out…' : 'Sign out everywhere'}
            </button>
          </div>
        </Dialog>
      )}
    </>
  )
}

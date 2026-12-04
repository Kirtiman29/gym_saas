import { ArrowLeft, ArrowRight, Check, CheckCircle2, Fingerprint, Info, LoaderCircle, ShieldCheck } from 'lucide-react'
import { useState } from 'react'
import type { FormEvent, ReactNode } from 'react'
import { Link, Navigate, useLocation, useNavigate } from 'react-router'
import { Alert, Brand, Field } from '../components/ui'
import { useAuth } from '../context/AuthContext'
import { api, body, errorMessage } from '../lib/api'
import type { Registration } from '../lib/types'

function AuthLayout({ children, register = false }: { children: ReactNode; register?: boolean }) {
  return (
    <div className="auth-layout">
      <aside className="auth-story">
        <div className="auth-photo" />
        <div className="auth-photo-shade" />
        <Brand />
        <div className="story-content">
          <span className="edition">
            <span /> THE CLUB MANAGEMENT EDITION
          </span>
          <h1>
            Exceptional clubs.
            <br />
            Extraordinary
            <br />
            <em>possibilities.</em>
          </h1>
          <p>
            A thoughtful workspace for the people
            <br className="desktop-break" /> building something stronger.
          </p>
          <div className="story-rule" />
          <div className="story-values">
            <span>
              <Check size={14} /> Your club, connected
            </span>
            <span>
              <Check size={14} /> Every detail, considered
            </span>
          </div>
        </div>
        <div className="story-footer">
          <span>BUILT FOR THE WAY YOU LEAD.</span>
          <span>EST. 2026</span>
        </div>
      </aside>

      <main className={`auth-content ${register ? 'register-content' : ''}`}>
        <div className="mobile-brand">
          <Brand />
        </div>
        <div className="auth-top">
          <span>{register ? 'Already part of the club?' : 'New to Aurum?'}</span>
          <Link to={register ? '/sign-in' : '/register'}>
            {register ? 'Sign in' : 'Create your club'}
            <ArrowRight size={14} />
          </Link>
        </div>

        <div className="auth-form-container">{children}</div>

        <footer className="auth-bottom">
          <span>© {new Date().getFullYear()} Aurum Club</span>
          <span>
            <ShieldCheck size={14} /> A secure space for your club
          </span>
        </footer>
      </main>
    </div>
  )
}

function Submit({ busy, children }: { busy: boolean; children: ReactNode }) {
  return (
    <button disabled={busy} className="button primary full" type="submit">
      {busy ? (
        <>
          <LoaderCircle className="spin" size={17} />
          Please wait…
        </>
      ) : (
        <>
          {children}
          <ArrowRight size={17} />
        </>
      )}
    </button>
  )
}

export function SignIn() {
  const { user, login } = useAuth()
  const location = useLocation()
  const navigate = useNavigate()
  const [email, setEmail] = useState(location.state?.email || '')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  if (user) {
    return <Navigate to={user.is_email_verified ? '/' : '/verify-email'} replace />
  }

  async function submit(event: FormEvent) {
    event.preventDefault()
    setError('')
    setBusy(true)
    try {
      const profile = await login(email.trim(), password)
      navigate(profile.is_email_verified ? '/' : '/verify-email', { replace: true })
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthLayout>
      <div className="auth-emblem">
        <Fingerprint size={25} />
      </div>
      <p className="eyebrow">YOUR NEXT CHAPTER STARTS HERE</p>
      <h2>Welcome back.</h2>
      <p className="auth-description">Your club. Your people. All in one place.</p>

      {location.state?.message && <Alert success>{location.state.message}</Alert>}
      {error && <Alert>{error}</Alert>}

      <form onSubmit={submit}>
        <Field
          label="Email address"
          type="email"
          placeholder="you@yourclub.com"
          autoComplete="username"
          required
          maxLength={254}
          value={email}
          onChange={(e) => setEmail(e.target.value)}
        />
        <Field
          label="Password"
          type="password"
          placeholder="Enter your password"
          autoComplete="current-password"
          required
          maxLength={128}
          value={password}
          onChange={(e) => setPassword(e.target.value)}
        />
        <div className="form-between">
          <span className="subtle">Your session stays in this tab.</span>
          <Link to="/forgot-password">Forgot password?</Link>
        </div>
        <Submit busy={busy}>Enter your workspace</Submit>
      </form>

      <div className="auth-divider">
        <span />
        BUILT AROUND YOUR CLUB
        <span />
      </div>
      <div className="auth-benefits">
        <span>
          <ShieldCheck size={16} /> Protected access
        </span>
        <span>
          <CheckCircle2 size={16} /> One connected space
        </span>
      </div>
    </AuthLayout>
  )
}

export function Register() {
  const { user } = useAuth()
  const navigate = useNavigate()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  if (user) {
    return <Navigate to={user.is_email_verified ? '/' : '/verify-email'} replace />
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    const data = new FormData(event.currentTarget)
    const password = String(data.get('password') || '')
    const confirm = String(data.get('confirm') || '')

    if (password !== confirm) {
      setError('Your passwords don’t match. Please try again.')
      return
    }

    const payload = {
      full_name: String(data.get('name') || '').trim(),
      email: String(data.get('email') || '').trim(),
      password,
      gym: {
        name: String(data.get('gym') || '').trim(),
        address: String(data.get('address') || '').trim() || null,
        phone: String(data.get('phone') || '').trim() || null,
        email: String(data.get('gym_email') || '').trim() || null,
      },
    }

    setBusy(true)
    try {
      const result = await api.request<Registration>('/auth/register', body(payload), false)
      navigate('/verify-email', {
        state: {
          email: result.user.email,
          registered: true,
          message: 'Account created successfully! Verification email queued.',
        },
      })
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthLayout register>
      <p className="eyebrow">MAKE IT YOUR OWN</p>
      <h2>
        A new home
        <br />
        for your club.
      </h2>
      <p className="auth-description">Start with the essentials. Make every detail yours.</p>

      {error && <Alert>{error}</Alert>}

      <form onSubmit={submit}>
        <div className="form-grid">
          <Field
            label="Owner full name"
            name="name"
            placeholder="Alex Morgan"
            autoComplete="name"
            required
            maxLength={100}
          />
          <Field
            label="Owner email"
            name="email"
            type="email"
            placeholder="owner@yourclub.com"
            autoComplete="email"
            required
            maxLength={254}
          />
        </div>

        <div className="form-grid">
          <Field
            label="Password"
            name="password"
            type="password"
            autoComplete="new-password"
            placeholder="At least 12 characters"
            required
            minLength={12}
            maxLength={128}
          />
          <Field
            label="Confirm password"
            name="confirm"
            type="password"
            autoComplete="new-password"
            placeholder="Repeat your password"
            required
            minLength={12}
            maxLength={128}
          />
        </div>

        <div className="auth-divider">
          <span />
          GYM DETAILS
          <span />
        </div>

        <div className="form-grid">
          <Field
            label="Gym / Club name"
            name="gym"
            placeholder="e.g. Iron & Gold Fitness"
            autoComplete="organization"
            required
            maxLength={150}
          />
          <Field
            label="Gym contact phone"
            name="phone"
            type="tel"
            placeholder="+1 555-0199"
            autoComplete="tel"
            maxLength={20}
          />
        </div>

        <div className="form-grid">
          <Field
            label="Gym contact email"
            name="gym_email"
            type="email"
            placeholder="contact@yourgym.com"
            autoComplete="email"
            maxLength={254}
          />
          <Field
            label="Gym address"
            name="address"
            placeholder="123 Fitness Ave, Suite 100"
            autoComplete="street-address"
            maxLength={2000}
          />
        </div>

        <p className="form-note">
          <ShieldCheck size={15} />
          You will verify your email before entering your workspace.
        </p>

        <Submit busy={busy}>Create my club</Submit>
      </form>
    </AuthLayout>
  )
}

export function VerifyEmail() {
  const { user, reload, logout } = useAuth()
  const location = useLocation()
  const navigate = useNavigate()
  const [email, setEmail] = useState(user?.email || location.state?.email || '')
  const [token, setToken] = useState('')
  const [error, setError] = useState('')
  const [message, setMessage] = useState(
    location.state?.registered
      ? 'Your club account is created! Please enter the verification token to proceed.'
      : ''
  )
  const [busy, setBusy] = useState('')

  if (user?.is_email_verified) {
    return <Navigate to="/" replace />
  }

  async function handleVerify(event: FormEvent) {
    event.preventDefault()
    setError('')
    setMessage('')
    setBusy('verify')
    try {
      await api.request('/auth/verify-email', body({ token: token.trim() }), false)
      if (user) {
        await reload()
        navigate('/', { replace: true })
      } else {
        navigate('/sign-in', {
          state: { email, message: 'Email verified successfully! Please sign in.' },
          replace: true,
        })
      }
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy('')
    }
  }

  async function handleResend(event: FormEvent) {
    event.preventDefault()
    setError('')
    setMessage('')
    setBusy('resend')
    try {
      await api.request('/auth/verification-email', body({ email: email.trim() }), false)
      setMessage(
        'If your account is eligible, a new verification email has been queued. Use the latest token.'
      )
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy('')
    }
  }

  async function handleSignOut() {
    try {
      await logout()
      navigate('/sign-in')
    } catch (err) {
      setError(errorMessage(err))
    }
  }

  return (
    <AuthLayout>
      <div className="auth-emblem">
        <ShieldCheck size={25} />
      </div>
      <p className="eyebrow">ONE LAST DETAIL</p>
      <h2>Make it official.</h2>
      <p className="auth-description">
        Enter the verification token from your email to unlock your club’s workspace.
      </p>

      <div className="alert" style={{ background: '#232921', borderColor: '#4e5843', color: '#c4ceb8' }}>
        <Info size={17} style={{ color: '#d8c08b' }} />
        <span>
          <strong>Development Note:</strong> Email delivery is set to local file mode. Check{' '}
          <code>backend/var/mail/</code> or database logs for your generated token.
        </span>
      </div>

      {error && <Alert>{error}</Alert>}
      {message && <Alert success>{message}</Alert>}

      <form onSubmit={handleVerify}>
        <Field
          label="Verification token"
          autoComplete="off"
          placeholder="Paste your 64-character verification token"
          required
          minLength={32}
          maxLength={256}
          value={token}
          onChange={(e) => setToken(e.target.value)}
        />
        <Submit busy={busy === 'verify'}>Verify my email</Submit>
      </form>

      <div className="secondary-form">
        <p>Need another verification email?</p>
        <form onSubmit={handleResend}>
          <Field
            label="Email address"
            type="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
          <button disabled={!!busy} className="button secondary full" type="submit">
            {busy === 'resend' ? 'Sending…' : 'Resend verification email'}
          </button>
        </form>
      </div>

      {user ? (
        <button className="back-link" onClick={handleSignOut} type="button">
          <ArrowLeft size={14} />
          Sign out
        </button>
      ) : (
        <Link className="back-link" to="/sign-in">
          <ArrowLeft size={14} />
          Back to sign in
        </Link>
      )}
    </AuthLayout>
  )
}

export function PasswordRecovery({ reset = false, invitation = false }: { reset?: boolean; invitation?: boolean }) {
  const navigate = useNavigate()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')
    setMessage('')
    const data = new FormData(event.currentTarget)

    if (reset && data.get('password') !== data.get('confirm')) {
      setError('Your passwords don’t match.')
      return
    }

    setBusy(true)
    try {
      if (reset) {
        await api.request(
          invitation ? '/auth/accept-invitation' : '/auth/reset-password',
          body({
            token: String(data.get('token') || '').trim(),
            new_password: String(data.get('password') || ''),
          }),
          false
        )
        api.clearSession()
        navigate('/sign-in', {
          state: { message: 'Password updated successfully. Please sign in with your new password.' },
          replace: true,
        })
      } else {
        await api.request(
          '/auth/forgot-password',
          body({ email: String(data.get('email') || '').trim() }),
          false
        )
        setMessage(
          'If your account is eligible, a reset email has been queued. Check your local mail files or inbox for the token.'
        )
      }
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <AuthLayout>
      <Link to="/sign-in" className="back-link">
        <ArrowLeft size={14} />
        Back to sign in
      </Link>
      <p className="eyebrow">A FRESH START</p>
      <h2>{invitation ? 'Set up your staff account.' : reset ? 'A stronger password.' : 'Let’s get you back in.'}</h2>
      <p className="auth-description">
        {reset
          ? invitation ? 'Enter the token from your invitation email and choose your password. This also verifies your email.' : 'Enter your reset token and choose a new password. All sessions will be signed out.'
          : 'Enter your account email and we’ll send instructions to reset your password.'}
      </p>

      {reset && (
        <div className="alert" style={{ background: '#232921', borderColor: '#4e5843', color: '#c4ceb8' }}>
          <Info size={17} style={{ color: '#d8c08b' }} />
          <span>
            <strong>Development Note:</strong> Reset tokens are saved to <code>backend/var/mail/</code> in file mode.
          </span>
        </div>
      )}

      {error && <Alert>{error}</Alert>}
      {message && <Alert success>{message}</Alert>}

      <form onSubmit={submit}>
        {reset ? (
          <>
            <Field
              label={invitation ? 'Invitation token' : 'Reset token'}
              name="token"
              placeholder="Paste token from email"
              required
              minLength={32}
              maxLength={256}
              autoComplete="off"
            />
            <Field
              label="New password"
              name="password"
              type="password"
              required
              minLength={12}
              maxLength={128}
              autoComplete="new-password"
              hint="Use at least 12 characters."
            />
            <Field
              label="Confirm password"
              name="confirm"
              type="password"
              required
              minLength={12}
              maxLength={128}
              autoComplete="new-password"
            />
          </>
        ) : (
          <Field
            label="Email address"
            name="email"
            type="email"
            placeholder="you@yourclub.com"
            autoComplete="email"
            required
            maxLength={254}
          />
        )}
        <Submit busy={busy}>{reset ? 'Set new password' : 'Send reset instructions'}</Submit>
      </form>

      {!reset && (
        <Link to="/reset-password" className="back-link">
          Already have a reset token?
          <ArrowRight size={14} />
        </Link>
      )}
    </AuthLayout>
  )
}

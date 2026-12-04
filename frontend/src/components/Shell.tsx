import {
  ArrowUpRight,
  BarChart3,
  Building2,
  Check,
  ChevronDown,
  CircleHelp,
  Clock,
  CreditCard,
  Dumbbell,
  LayoutGrid,
  History,
  LogOut,
  Menu,
  Receipt,
  Settings2,
  Shield,
  Sparkles,
  UserCheck,
  UserRound,
  Users,
  X,
} from 'lucide-react'
import { useEffect, useRef, useState } from 'react'
import { Link, NavLink, Outlet, useLocation } from 'react-router'
import { Alert, Brand, Dialog } from './ui'
import { useAuth } from '../context/AuthContext'
import { useClubs } from '../context/ClubContext'
import { errorMessage } from '../lib/api'

export default function Shell() {
  const { user, logout } = useAuth()
  const { clubs, selected, select } = useClubs()
  const location = useLocation()
  const [mobile, setMobile] = useState(false)
  const [help, setHelp] = useState(false)
  const [logoutDialog, setLogoutDialog] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [switcherOpen, setSwitcherOpen] = useState(false)
  const switcherRef = useRef<HTMLDivElement>(null)

  useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (switcherRef.current && !switcherRef.current.contains(event.target as Node)) {
        setSwitcherOpen(false)
      }
    }
    document.addEventListener('mousedown', handleClickOutside)
    return () => document.removeEventListener('mousedown', handleClickOutside)
  }, [])

  const current = location.pathname === '/members'
    ? 'Members'
    : location.pathname === '/plans'
      ? 'Membership plans'
      : location.pathname === '/payments'
        ? 'Payments & Fees'
        : location.pathname === '/attendance'
          ? 'Attendance'
          : location.pathname === '/staff'
            ? 'Staff & Trainers'
            : location.pathname === '/workouts'
              ? 'Workouts & Plans'
              : location.pathname === '/reports'
                ? 'Reports & Analytics'
              : location.pathname.startsWith('/clubs/')
              ? 'Club settings'
          : location.pathname === '/clubs'
            ? 'My clubs'
            : location.pathname === '/profile'
              ? 'My account'
              : location.pathname.startsWith('/admin')
                ? 'Platform admin'
                : 'Overview'

  const initials = user
    ? user.full_name
        .split(' ')
        .filter(Boolean)
        .slice(0, 2)
        .map((s) => s[0])
        .join('')
        .toUpperCase()
    : 'U'

  async function handleLogout() {
    setBusy(true)
    setError('')
    try {
      await logout()
      setLogoutDialog(false)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  const nav = (
    <>
      <div className="sidebar-brand">
        <Brand />
      </div>
      <div className="workspace-label">YOUR WORKSPACE</div>
      <nav className="nav-list" aria-label="Main navigation">
        <NavLink end to="/" onClick={() => setMobile(false)}>
          <LayoutGrid size={19} />
          Overview
        </NavLink>
        <NavLink end to="/clubs" onClick={() => setMobile(false)}>
          <Building2 size={19} />
          My clubs
        </NavLink>
        <NavLink to="/members" onClick={() => setMobile(false)}>
          <Users size={19} />
          Members
        </NavLink>
        <NavLink to="/plans" onClick={() => setMobile(false)}>
          <CreditCard size={19} />
          Membership plans
        </NavLink>
        <NavLink to="/payments" onClick={() => setMobile(false)}>
          <Receipt size={19} />
          Payments & Fees
        </NavLink>
        <NavLink to="/attendance" onClick={() => setMobile(false)}>
          <Clock size={19} />
          Attendance
        </NavLink>
        <NavLink to="/staff" onClick={() => setMobile(false)}>
          <UserCheck size={19} />
          Staff & Trainers
        </NavLink>
        <NavLink to="/workouts" onClick={() => setMobile(false)}>
          <Dumbbell size={19} />
          Workouts
        </NavLink>
        <NavLink to="/reports" onClick={() => setMobile(false)}>
          <BarChart3 size={19} />
          Reports & Analytics
        </NavLink>
        {selected && (
          <NavLink to={`/clubs/${selected.gym.id}`} onClick={() => setMobile(false)}>
            <Settings2 size={19} />
            Club settings
          </NavLink>
        )}
        <NavLink to="/profile" onClick={() => setMobile(false)}>
          <UserRound size={19} />
          My account
        </NavLink>
        {user?.is_platform_admin && (
          <>
            <div className="workspace-label admin-label">PLATFORM</div>
            <NavLink end to="/admin" onClick={() => setMobile(false)}>
              <Shield size={19} />
              Administration
            </NavLink>
            <NavLink to="/admin/audit" onClick={() => setMobile(false)}><History size={19} />Audit history</NavLink>
          </>
        )}
      </nav>
      <div className="sidebar-bottom">
        <div className="sidebar-quote">
          <Sparkles size={19} />
          <p>
            Great clubs start
            <br />
            with great care.
          </p>
          <span>MAKE EVERY DETAIL COUNT</span>
        </div>
        <button
          className="nav-help"
          type="button"
          onClick={() => {
            setMobile(false)
            setHelp(true)
          }}
        >
          <CircleHelp size={18} />
          Workspace guide
          <ArrowUpRight size={14} />
        </button>
        <button
          className="sidebar-user"
          type="button"
          onClick={() => {
            setMobile(false)
            setError('')
            setLogoutDialog(true)
          }}
        >
          <span className="avatar">{initials}</span>
          <span>
            <strong>{user?.full_name}</strong>
            <small>{user?.is_platform_admin ? 'Platform administrator' : 'Club workspace'}</small>
          </span>
          <LogOut size={16} />
        </button>
      </div>
    </>
  )

  return (
    <div className="app-layout">
      <a className="skip-link" href="#main-content">
        Skip to content
      </a>
      <aside className="sidebar">{nav}</aside>

      {mobile && (
        <dialog
          className="mobile-nav"
          ref={(node) => {
            if (node && !node.open) node.showModal()
          }}
          onCancel={() => setMobile(false)}
        >
          <button
            aria-label="Close menu"
            className="icon-button mobile-close"
            type="button"
            onClick={() => setMobile(false)}
          >
            <X size={22} />
          </button>
          {nav}
        </dialog>
      )}

      <div className="app-main">
        <header className="topbar">
          <div className="breadcrumb">
            <button
              className="icon-button menu-button"
              aria-label="Open navigation"
              type="button"
              onClick={() => setMobile(true)}
            >
              <Menu size={21} />
            </button>
            <span>Workspace</span>
            <span className="breadcrumb-slash">/</span>
            <strong>{current}</strong>
          </div>
          <div className="topbar-right">
            <div className="club-switcher-wrap" ref={switcherRef} style={{ position: 'relative' }}>
              <button
                type="button"
                className="club-switcher"
                onClick={() => setSwitcherOpen((v) => !v)}
                aria-expanded={switcherOpen}
                aria-haspopup="listbox"
                title="Switch active club workspace"
                style={{
                  background: 'none',
                  border: 'none',
                  cursor: 'pointer',
                  textAlign: 'left',
                }}
              >
                <span className="tiny-club">
                  <Building2 size={15} />
                </span>
                <span>{selected?.gym.name || 'Your clubs'}</span>
                <ChevronDown
                  size={14}
                  style={{
                    transform: switcherOpen ? 'rotate(180deg)' : 'none',
                    transition: 'transform 0.15s ease',
                  }}
                />
              </button>

              {switcherOpen && (
                <div
                  className="club-switcher-dropdown"
                  style={{
                    position: 'absolute',
                    top: 'calc(100% + 8px)',
                    right: 0,
                    width: '280px',
                    background: '#1b1f1c',
                    border: '1px solid rgba(212, 175, 55, 0.25)',
                    borderRadius: '12px',
                    boxShadow: '0 12px 32px rgba(0, 0, 0, 0.55)',
                    zIndex: 1000,
                    overflow: 'hidden',
                    backdropFilter: 'blur(16px)',
                  }}
                >
                  <div
                    style={{
                      padding: '10px 14px',
                      borderBottom: '1px solid rgba(255, 255, 255, 0.08)',
                      fontSize: '0.72rem',
                      fontWeight: 600,
                      textTransform: 'uppercase',
                      letterSpacing: '0.06em',
                      color: '#94a3b8',
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                    }}
                  >
                    <span>CLUBS WORKSPACE</span>
                    <span style={{ color: '#d4af37' }}>{clubs.length} Clubs</span>
                  </div>

                  <div
                    style={{
                      maxHeight: '240px',
                      overflowY: 'auto',
                      scrollbarWidth: 'none',
                    }}
                  >
                    {clubs.map((c) => {
                      const isSelected = selected?.gym.id === c.gym.id
                      return (
                        <button
                          key={c.gym.id}
                          type="button"
                          onClick={() => {
                            select(c.gym.id)
                            setSwitcherOpen(false)
                          }}
                          style={{
                            width: '100%',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'space-between',
                            padding: '10px 14px',
                            background: isSelected ? 'rgba(212, 175, 55, 0.1)' : 'transparent',
                            border: 'none',
                            borderBottom: '1px solid rgba(255, 255, 255, 0.04)',
                            textAlign: 'left',
                            cursor: 'pointer',
                            color: isSelected ? '#f8fafc' : '#cbd5e1',
                            transition: 'background 0.12s ease',
                          }}
                        >
                          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', minWidth: 0 }}>
                            <div
                              style={{
                                width: '28px',
                                height: '28px',
                                borderRadius: '6px',
                                background: isSelected ? 'rgba(212, 175, 55, 0.2)' : 'rgba(255, 255, 255, 0.05)',
                                color: isSelected ? '#d4af37' : '#94a3b8',
                                display: 'flex',
                                alignItems: 'center',
                                justifyContent: 'center',
                                fontSize: '0.82rem',
                                fontWeight: 700,
                                flexShrink: 0,
                              }}
                            >
                              {c.gym.name.charAt(0).toUpperCase()}
                            </div>
                            <div style={{ minWidth: 0 }}>
                              <strong
                                style={{
                                  display: 'block',
                                  fontSize: '0.84rem',
                                  color: isSelected ? '#d4af37' : '#f8fafc',
                                  whiteSpace: 'nowrap',
                                  overflow: 'hidden',
                                  textOverflow: 'ellipsis',
                                }}
                              >
                                {c.gym.name}
                              </strong>
                              <span style={{ fontSize: '0.72rem', color: '#94a3b8', textTransform: 'capitalize' }}>
                                {c.role} · #{String(c.gym.id).padStart(4, '0')}
                              </span>
                            </div>
                          </div>

                          {isSelected && <Check size={16} style={{ color: '#d4af37', flexShrink: 0 }} />}
                        </button>
                      )
                    })}
                  </div>

                  <div
                    style={{
                      padding: '8px 14px',
                      background: 'rgba(0, 0, 0, 0.25)',
                      borderTop: '1px solid rgba(255, 255, 255, 0.08)',
                      textAlign: 'center',
                    }}
                  >
                    <Link
                      to="/clubs"
                      onClick={() => setSwitcherOpen(false)}
                      style={{
                        fontSize: '0.78rem',
                        color: '#d4af37',
                        textDecoration: 'none',
                        fontWeight: 600,
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '4px',
                      }}
                    >
                      <span>Manage all clubs & add new</span>
                      <ArrowUpRight size={13} />
                    </Link>
                  </div>
                </div>
              )}
            </div>
            <span className="topbar-line" />
            <Link className="avatar" to="/profile" aria-label="View your account">
              {initials}
            </Link>
          </div>
        </header>

        <main id="main-content" className="page-content" key={location.pathname}>
          <Outlet />
        </main>

        <footer className="workspace-footer">
          <span>
            AURUM CLUB<span className="footer-dot">·</span>Thoughtfully built. Purposefully managed.
          </span>
          <span>YOUR CLUB. YOUR STANDARD.</span>
        </footer>
      </div>

      {help && (
        <Dialog title="Make yourself at home." onClose={() => setHelp(false)}>
          <p className="muted">Everything you need to manage your club’s identity and access.</p>
          <ul className="guide-list">
            <li>
              <Building2 size={19} />
              <span>
                <strong>Find your club</strong>Switch between the clubs linked to your account.
              </span>
            </li>
            <li>
              <Settings2 size={19} />
              <span>
                <strong>Make it yours</strong>Club owners can update the name, contact details and
                logo URL.
              </span>
            </li>
            <li>
              <Shield size={19} />
              <span>
                <strong>Stay in control</strong>Manage your account and sign out of other sessions
                from My account.
              </span>
            </li>
          </ul>
          <button className="button primary full" type="button" onClick={() => setHelp(false)}>
            Got it
            <ArrowUpRight size={16} />
          </button>
        </Dialog>
      )}

      {logoutDialog && (
        <Dialog title="Sign out" onClose={() => !busy && setLogoutDialog(false)}>
          <p className="muted">Sign out of this workspace on this tab?</p>
          {error && <Alert>{error}</Alert>}
          <div className="dialog-actions">
            <button
              disabled={busy}
              className="button secondary"
              type="button"
              onClick={() => setLogoutDialog(false)}
            >
              Stay here
            </button>
            <button
              disabled={busy}
              className="button primary"
              type="button"
              onClick={handleLogout}
            >
              {busy ? 'Signing out…' : 'Sign out'}
              <LogOut size={16} />
            </button>
          </div>
        </Dialog>
      )}
    </div>
  )
}

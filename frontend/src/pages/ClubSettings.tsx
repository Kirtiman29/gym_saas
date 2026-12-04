import {
  ArrowLeft,
  ArrowUpRight,
  Building2,
  Check,
  Info,
  LoaderCircle,
  LockKeyhole,
  Save,
} from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Link, useParams } from 'react-router'
import { Alert, Field, PageTitle, Spinner, Status } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type { Gym, GymUpdate } from '../lib/types'

export default function ClubSettings() {
  const { id } = useParams()
  const { clubs, loading: clubsLoading, error: clubsError, reload } = useClubs()
  const membership = clubs.find((c) => c.gym.id === Number(id))
  const [gym, setGym] = useState<Gym | null>(null)
  const [form, setForm] = useState<GymUpdate | null>(null)
  const [loading, setLoading] = useState(true)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    if (clubsLoading) return
    let alive = true
    setLoading(true)
    setError('')

    // If gym is already known to be suspended/inactive from membership list,
    // we show the restricted message immediately rather than failing with 403.
    if (membership && membership.gym.status !== 'active') {
      setGym(membership.gym)
      setLoading(false)
      return
    }

    api
      .request<Gym>(`/gyms/${id}`)
      .then((data) => {
        if (alive) {
          setGym(data)
          setForm({
            name: data.name,
            address: data.address,
            phone: data.phone,
            email: data.email,
            logo_url: data.logo_url,
          })
        }
      })
      .catch((err) => {
        if (alive) {
          // If 403 returned because gym was suspended/inactive
          if (membership) {
            setGym(membership.gym)
          } else {
            setError(errorMessage(err))
          }
        }
      })
      .finally(() => {
        if (alive) setLoading(false)
      })

    return () => {
      alive = false
    }
  }, [id, clubsLoading, membership, attempt])

  const canEdit = membership?.role === 'owner'

  function update(key: keyof GymUpdate, value: string) {
    setForm((old) => (old ? { ...old, [key]: value } : old))
    setSuccess('')
  }

  async function save(event: FormEvent) {
    event.preventDefault()
    if (!form) return
    setBusy(true)
    setError('')
    setSuccess('')

    const payload = {
      name: form.name.trim(),
      address: form.address?.trim() || null,
      phone: form.phone?.trim() || null,
      email: form.email?.trim() || null,
      logo_url: form.logo_url?.trim() || null,
    }

    try {
      const updated = await api.request<Gym>(`/gyms/${id}`, {
        method: 'PATCH',
        body: JSON.stringify(payload),
      })
      setGym(updated)
      setSuccess('Your club details have been saved successfully.')
      await reload()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  if (loading || clubsLoading) {
    return <Spinner label="Getting club details…" />
  }

  return (
    <>
      <Link className="back-link" to="/clubs">
        <ArrowLeft size={14} />
        All clubs
      </Link>

      <PageTitle
        eyebrow="THE DETAILS MAKE THE DIFFERENCE"
        title={gym?.name || 'Club details'}
        description="A familiar identity. A lasting impression."
        action={gym ? <Status value={gym.status} /> : undefined}
      />

      {clubsError && <Alert>{clubsError}</Alert>}
      {error && <Alert>{error}</Alert>}

      {!gym ? (
        <button
          className="button secondary"
          type="button"
          onClick={() => setAttempt((v) => v + 1)}
        >
          Try again
        </button>
      ) : gym.status !== 'active' ? (
        <section className="panel access-notice">
          <LockKeyhole size={32} />
          <h2>This club is currently {gym.status}.</h2>
          <p className="muted">
            Club details and settings are unavailable while access is restricted by platform administration.
            Please contact the platform administrator to reactivate this club.
          </p>
          <Link to="/clubs" className="button secondary">
            Back to my clubs
          </Link>
        </section>
      ) : (
        <div className="settings-layout">
          <section className="panel settings-form-panel">
            <div className="panel-heading">
              <div>
                <p className="eyebrow">CLUB PROFILE & SETTINGS</p>
                <h2>{canEdit ? 'Make it unmistakably yours.' : 'Club details overview.'}</h2>
              </div>
              <Building2 size={22} />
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
                <strong>Note:</strong> Direct file uploads for logos and creating secondary gyms will be
                supported in upcoming backend modules. For now, specify an image URL for the logo.
              </span>
            </div>

            {success && <Alert success>{success}</Alert>}

            {!canEdit && (
              <p className="notice-inline">
                <LockKeyhole size={16} />
                You have read-only access (role: {membership?.role || 'member'}). Only club owners can update these settings.
              </p>
            )}

            {form && (
              <form onSubmit={save}>
                <fieldset disabled={!canEdit || busy}>
                  <Field
                    label="Club name"
                    value={form.name}
                    required
                    maxLength={150}
                    onChange={(e) => update('name', e.target.value)}
                    autoComplete="organization"
                  />
                  <div className="form-grid">
                    <Field
                      label="Contact email"
                      type="email"
                      value={form.email || ''}
                      maxLength={254}
                      placeholder="hello@yourclub.com"
                      onChange={(e) => update('email', e.target.value)}
                    />
                    <Field
                      label="Phone number"
                      type="tel"
                      value={form.phone || ''}
                      maxLength={20}
                      placeholder="Your club’s phone number"
                      onChange={(e) => update('phone', e.target.value)}
                    />
                  </div>
                  <div className="field">
                    <label htmlFor="club-address">Club address</label>
                    <textarea
                      id="club-address"
                      rows={3}
                      value={form.address || ''}
                      maxLength={2000}
                      placeholder="Street, city and postal code"
                      onChange={(e) => update('address', e.target.value)}
                    />
                  </div>
                  <Field
                    label="Logo image URL"
                    type="url"
                    value={form.logo_url || ''}
                    maxLength={2048}
                    placeholder="https://yourwebsite.com/logo.png"
                    hint="Enter a valid HTTPS image link for your club's logo."
                    onChange={(e) => update('logo_url', e.target.value)}
                  />
                </fieldset>

                {canEdit && (
                  <div className="form-save-row">
                    <span className="subtle">Changes will immediately reflect across your club.</span>
                    <button className="button primary" disabled={busy} type="submit">
                      {busy ? (
                        <>
                          <LoaderCircle className="spin" size={17} />
                          Saving…
                        </>
                      ) : (
                        <>
                          <Save size={17} />
                          Save changes
                        </>
                      )}
                    </button>
                  </div>
                )}
              </form>
            )}
          </section>

          <aside>
            <div className="club-preview">
              <div className="preview-topline">
                <span>YOUR CLUB IDENTITY</span>
                <ArrowUpRight size={18} />
              </div>
              {gym.logo_url ? (
                <img
                  className="club-logo"
                  src={gym.logo_url}
                  alt={`${gym.name} logo`}
                  referrerPolicy="no-referrer"
                  onError={(e) => {
                    e.currentTarget.style.display = 'none'
                  }}
                />
              ) : (
                <div className="preview-monogram">{gym.name.charAt(0)}</div>
              )}
              <h2>{gym.name}</h2>
              <p>{gym.address || 'Your club. Your standard.'}</p>
              <div className="preview-bottom">
                <Status value={gym.status} />
                <span>#{String(gym.id).padStart(4, '0')}</span>
              </div>
            </div>

            <div className="settings-note">
              <Check size={17} />
              <p>
                Your role is <strong>{membership?.role || 'member'}</strong>. You are authorized to access this club workspace.
              </p>
            </div>
          </aside>
        </div>
      )}
    </>
  )
}

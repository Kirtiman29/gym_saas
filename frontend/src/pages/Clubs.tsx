import { ArrowUpRight, Building2, Check, MapPin, Search, AlertTriangle } from 'lucide-react'
import { useState } from 'react'
import { Link } from 'react-router'
import { useClubs } from '../context/ClubContext'
import { Alert, EmptyState, PageTitle, Spinner, Status } from '../components/ui'

export default function Clubs() {
  const { clubs, selected, select, loading, error, reload } = useClubs()
  const [query, setQuery] = useState('')

  const visible = clubs.filter((c) =>
    c.gym.name.toLowerCase().includes(query.toLowerCase())
  )

  return (
    <>
      <PageTitle
        eyebrow="YOUR PEOPLE. YOUR PLACES."
        title="A place for every ambition."
        description="All the gyms and clubs linked to your account."
      />

      {loading ? (
        <Spinner />
      ) : error ? (
        <>
          <Alert>{error}</Alert>
          <button className="button secondary" onClick={() => void reload()} type="button">
            Try again
          </button>
        </>
      ) : (
        <>
          <div className="list-toolbar">
            <h2>
              My clubs <span className="count-pill">{clubs.length}</span>
            </h2>
            <div className="search-field">
              <Search size={17} />
              <input
                aria-label="Search your clubs"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Find a club…"
              />
            </div>
          </div>

          {visible.length ? (
            <div className="clubs-grid">
              {visible.map(({ gym, role }) => {
                const isSelected = selected?.gym.id === gym.id
                const isRestricted = gym.status !== 'active'

                return (
                  <article
                    className={`panel club-card ${isSelected ? 'selected-club' : ''}`}
                    key={gym.id}
                  >
                    <div className="club-card-art">
                      <span className="club-watermark">{gym.name.charAt(0)}</span>
                      <Building2 size={48} />
                      <Status value={gym.status} />
                    </div>

                    <div className="club-card-body">
                      <span className="eyebrow">CLUB #{String(gym.id).padStart(4, '0')}</span>
                      <h2>{gym.name}</h2>
                      <p className="muted club-address">
                        <MapPin size={16} />
                        {gym.address || 'Address not yet added'}
                      </p>

                      <div className="club-card-role">
                        <span className="role-chip">{role}</span>
                        {isSelected && (
                          <span className="selected-label">
                            <Check size={14} />
                            Selected workspace
                          </span>
                        )}
                      </div>

                      {isRestricted && (
                        <div
                          style={{
                            display: 'flex',
                            alignItems: 'center',
                            gap: '8px',
                            color: '#e0ae9b',
                            fontSize: '11px',
                            marginBottom: '15px',
                          }}
                        >
                          <AlertTriangle size={15} />
                          <span>This club is {gym.status}. Details are restricted.</span>
                        </div>
                      )}

                      <div className="club-card-actions">
                        <button
                          className="button secondary"
                          disabled={isSelected}
                          type="button"
                          onClick={() => select(gym.id)}
                        >
                          {isSelected ? 'Selected' : 'Select workspace'}
                        </button>
                        <Link
                          className="circle-link"
                          to={`/clubs/${gym.id}`}
                          aria-label={`View ${gym.name}`}
                          onClick={() => select(gym.id)}
                        >
                          <ArrowUpRight size={20} />
                        </Link>
                      </div>
                    </div>
                  </article>
                )
              })}
            </div>
          ) : (
            <div className="panel">
              <EmptyState
                title={query ? 'No clubs found.' : 'No clubs registered yet.'}
              >
                {query
                  ? 'Try another name or clear your search query.'
                  : 'There are no clubs linked to your account yet.'}
              </EmptyState>
            </div>
          )}
        </>
      )}
    </>
  )
}

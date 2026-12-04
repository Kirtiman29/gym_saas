import { ArrowLeft, ArrowRight, CalendarDays, CreditCard, LoaderCircle, LockKeyhole, Pencil, Plus, Power, Search } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router'
import { Alert, Dialog, EmptyState, Field, PageTitle, Spinner, Status } from '../components/ui'
import { useClubs } from '../context/ClubContext'
import { api, errorMessage } from '../lib/api'
import type { Membership, MembershipPlan, PlanList } from '../lib/types'

const PAGE_SIZE = 9
const presets = [
  {label: 'Monthly', value: 'monthly', months: 1},
  {label: 'Quarterly', value: 'quarterly', months: 3},
  {label: 'Half-yearly', value: 'half-yearly', months: 6},
  {label: 'Yearly', value: 'yearly', months: 12},
]
const money = new Intl.NumberFormat('en-IN', {style: 'currency', currency: 'INR', maximumFractionDigits: 2})
function duration(plan: Pick<MembershipPlan, 'duration_value' | 'duration_unit'>) {
  return `${plan.duration_value} ${plan.duration_unit === 'months' ? 'calendar month' : 'day'}${plan.duration_value === 1 ? '' : 's'}`
}

function PlanEditor({gymId, plan, onClose, onSaved}: {
  gymId: number; plan: MembershipPlan | null; onClose: () => void; onSaved: () => void
}) {
  const [name, setName] = useState(plan?.name || '')
  const [price, setPrice] = useState(plan?.price || '')
  const [description, setDescription] = useState(plan?.description || '')
  const [preset, setPreset] = useState(plan ? (plan.duration_unit === 'months' ? presets.find(p => p.months === plan.duration_value)?.value || 'custom' : 'custom') : 'monthly')
  const [unit, setUnit] = useState<'days' | 'months'>(plan?.duration_unit || 'months')
  const [value, setValue] = useState(String(plan?.duration_value || 1))
  const [active, setActive] = useState(plan?.is_active ?? true)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  async function submit(event: FormEvent) {
    event.preventDefault(); setError('')
    if (!name.trim()) {setError('Enter a plan name.'); return}
    const chosen = presets.find(p => p.value === preset)
    const duration_unit = chosen ? 'months' : unit
    const duration_value = chosen ? chosen.months : Number(value)
    if (!Number.isInteger(duration_value) || duration_value < 1 || duration_value > (duration_unit === 'months' ? 120 : 3650)) {
      setError('Choose 1–120 calendar months or 1–3,650 days.'); return
    }
    if (!/^\d+(\.\d{1,2})?$/.test(price) || Number(price) > 99999999.99) {
      setError('Enter an INR price from 0 to 99,999,999.99 with up to two decimal places.'); return
    }
    setBusy(true)
    try {
      await api.request<MembershipPlan>(`/gyms/${gymId}/plans${plan ? `/${plan.id}` : ''}`, {
        method: plan ? 'PATCH' : 'POST',
        body: JSON.stringify({name: name.trim(), description: description.trim() || null, price,
          duration_unit, duration_value, is_active: active}),
      })
      onSaved()
    } catch(err) {setError(errorMessage(err))} finally {setBusy(false)}
  }

  return <Dialog title={plan ? 'Edit membership plan' : 'Create membership plan'} onClose={() => !busy && onClose()}>
    <p className="muted plan-editor-intro">Set the price and validity for this gym’s membership package.</p>
    {error && <Alert>{error}</Alert>}
    <form onSubmit={submit}>
      <fieldset disabled={busy}>
        <Field label="Plan name" required maxLength={100} placeholder="e.g. Monthly Fitness" value={name} onChange={e => setName(e.target.value)}/>
        <div className="form-grid">
          <Field label="Price (INR)" type="number" min="0" max="99999999.99" step="0.01" required placeholder="1500.00" value={price} onChange={e => setPrice(e.target.value)}/>
          <div className="field"><label htmlFor="plan-preset">Duration</label><select id="plan-preset" value={preset} onChange={e => setPreset(e.target.value)}>{presets.map(p => <option key={p.value} value={p.value}>{p.label}</option>)}<option value="custom">Custom duration</option></select></div>
        </div>
        {preset === 'custom' && <div className="form-grid">
          <Field label="Duration value" type="number" min={1} max={unit === 'months' ? 120 : 3650} step={1} required value={value} onChange={e => setValue(e.target.value)}/>
          <div className="field"><label htmlFor="plan-unit">Duration unit</label><select id="plan-unit" value={unit} onChange={e => setUnit(e.target.value as 'days' | 'months')}><option value="days">Days</option><option value="months">Calendar months</option></select></div>
        </div>}
        <p className="plan-duration-note">Monthly presets use calendar months, not fixed 30-day periods. Choose custom days for a fixed-day plan.</p>
        <div className="field"><label htmlFor="plan-description">Description · optional</label><textarea id="plan-description" rows={3} maxLength={2000} value={description} onChange={e => setDescription(e.target.value)} placeholder="What does this plan include?"/></div>
        <label className="plan-active-control"><input type="checkbox" checked={active} onChange={e => setActive(e.target.checked)}/><span>Keep this plan active</span></label>
      </fieldset>
      <div className="dialog-actions"><button type="button" className="button secondary" disabled={busy} onClick={onClose}>Cancel</button><button className="button primary" disabled={busy}>{busy && <LoaderCircle size={16} className="spin"/>}{busy ? 'Saving…' : plan ? 'Save changes' : 'Create plan'}</button></div>
    </form>
  </Dialog>
}

function GymPlans({membership}: {membership: Membership}) {
  const {gym, role} = membership
  const owner = role === 'owner'
  const [result, setResult] = useState<PlanList | null>(null)
  const [draftQuery, setDraftQuery] = useState('')
  const [query, setQuery] = useState('')
  const [status, setStatus] = useState('all')
  const [page, setPage] = useState(0)
  const [revision, setRevision] = useState(0)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [editor, setEditor] = useState<{plan: MembershipPlan | null} | null>(null)
  const [pending, setPending] = useState<MembershipPlan | null>(null)
  const [busy, setBusy] = useState(false)
  const [dialogError, setDialogError] = useState('')
  useEffect(() => {
    let alive = true
    setLoading(true); setError('')
    const params = new URLSearchParams({offset: String(page * PAGE_SIZE), limit: String(PAGE_SIZE), q: query})
    if(status !== 'all') params.set('is_active', String(status === 'active'))
    api.request<PlanList>(`/gyms/${gym.id}/plans?${params}`).then(data => {
      if (!alive) return
      if(page > 0 && data.items.length === 0) {setPage(p => p - 1); return}
      setResult(data)
    }).catch(err => {if(alive) setError(errorMessage(err))}).finally(() => {if(alive) setLoading(false)})
    return () => {alive = false}
  }, [gym.id, query, status, page, revision])

  async function toggleStatus() {
    if (!pending) return
    setBusy(true); setDialogError('')
    try {
      await api.request(`/gyms/${gym.id}/plans/${pending.id}`, {method: 'PATCH', body: JSON.stringify({is_active: !pending.is_active})})
      setSuccess(`${pending.name} is now ${pending.is_active ? 'inactive' : 'active'}.`)
      setPending(null); setRevision(v => v + 1)
    } catch(err) {setDialogError(errorMessage(err))} finally {setBusy(false)}
  }

  return <>
    <PageTitle eyebrow="MEMBERSHIP PLANS" title="A plan for every ambition." description={`${gym.name} · Your membership packages, pricing and validity.`}
      action={owner && <button className="button primary" onClick={() => {setSuccess(''); setEditor({plan: null})}}><Plus size={17}/>Create plan</button>}/>
    <div className="plan-intro"><CreditCard size={22}/><p>Build packages that fit your members. Prices are in INR; validity can be set in calendar months or days.</p><Link to="/clubs" className="text-link">Switch club<ArrowRight size={15}/></Link></div>
    {!owner && <p className="notice-inline"><LockKeyhole size={16}/>You can view this gym’s plans. Only owners can create or change them.</p>}
    {success && <Alert success>{success}</Alert>}
    <div className="list-toolbar plan-toolbar">
      <h2>Plan catalogue{result && !loading && !error && <span className="count-pill">{result.total}</span>}</h2>
      <div className="plan-filters"><form className="search-field" onSubmit={e => {e.preventDefault(); setPage(0); setQuery(draftQuery.trim())}}><Search size={17}/><input aria-label="Search membership plans" value={draftQuery} maxLength={100} onChange={e => setDraftQuery(e.target.value)} placeholder="Find a plan…"/><button type="submit" className="icon-button" aria-label="Search plans"><ArrowRight size={16}/></button></form>
      <select aria-label="Filter plans by status" value={status} onChange={e => {setPage(0); setStatus(e.target.value)}}><option value="all">All plans</option><option value="active">Active</option><option value="inactive">Inactive</option></select></div>
    </div>
    {loading ? <Spinner label="Loading membership plans…"/> : error ? <><Alert>{error}</Alert><button className="button secondary" onClick={() => setRevision(v => v + 1)}>Try again</button></> : !result?.items.length ?
      <section className="panel"><EmptyState title={query || status !== 'all' ? 'No matching plans.' : 'Your first plan starts here.'} action={query || status !== 'all' ? <button className="button secondary" onClick={() => {setDraftQuery(''); setQuery(''); setStatus('all'); setPage(0)}}>Clear filters</button> : owner ? <button className="button primary" onClick={() => setEditor({plan: null})}><Plus size={16}/>Create your first plan</button> : undefined}>{query || status !== 'all' ? 'Try another name or status filter.' : 'Create a membership package with a price and a duration for your gym.'}</EmptyState></section> :
      <><section className="plans-grid">{result.items.map(plan => <article className="panel plan-card" key={plan.id}><div className="plan-card-top"><span className="shortcut-icon"><CreditCard size={20}/></span><Status value={plan.is_active ? 'active' : 'inactive'}/></div><h2>{plan.name}</h2><p className="plan-price">{money.format(Number(plan.price))}<small>INR · per membership</small></p><p className="plan-validity"><CalendarDays size={16}/>{duration(plan)}</p><p className="plan-description">{plan.description || 'No description added.'}</p><div className="plan-card-actions">{owner ? <><button className="button secondary small" onClick={() => {setSuccess(''); setEditor({plan})}} aria-label={`Edit ${plan.name}`}><Pencil size={14}/>Edit plan</button><button className="plan-status-button" onClick={() => {setDialogError(''); setPending(plan)}} aria-label={`${plan.is_active ? 'Deactivate' : 'Activate'} ${plan.name}`}><Power size={14}/>{plan.is_active ? 'Deactivate' : 'Activate'}</button></> : <span className="subtle">View-only access</span>}</div></article>)}</section>
      <div className="table-footer plan-pagination"><span>Showing {page * PAGE_SIZE + 1}–{page * PAGE_SIZE + result.items.length} of {result.total} plans</span><div><button className="icon-button" aria-label="Previous plans page" disabled={page === 0} onClick={() => setPage(p => p - 1)}><ArrowLeft size={17}/></button><button className="icon-button" aria-label="Next plans page" disabled={(page + 1) * PAGE_SIZE >= result.total} onClick={() => setPage(p => p + 1)}><ArrowRight size={17}/></button></div></div></>}
    {editor && <PlanEditor gymId={gym.id} plan={editor.plan} onClose={() => setEditor(null)} onSaved={() => {setSuccess(editor.plan ? 'Plan updated successfully.' : 'Membership plan created.'); setEditor(null); setPage(0); setRevision(v => v + 1)}}/>}
    {pending && <Dialog title={pending.is_active ? 'Deactivate this plan?' : 'Activate this plan?'} onClose={() => !busy && setPending(null)}><p className="muted">{pending.is_active ? `${pending.name} will remain in your catalogue as inactive. You can reactivate it later.` : `${pending.name} will be marked active in this gym’s catalogue.`}</p>{dialogError && <Alert>{dialogError}</Alert>}<div className="dialog-actions"><button disabled={busy} className="button secondary" onClick={() => setPending(null)}>Cancel</button><button disabled={busy} className="button primary" onClick={() => void toggleStatus()}>{busy ? 'Saving…' : pending.is_active ? 'Deactivate plan' : 'Activate plan'}</button></div></Dialog>}
  </>
}

export default function Plans() {
  const {selected, loading, error, reload} = useClubs()
  if(loading) return <Spinner/>
  if(error) return <><Alert>{error}</Alert><button className="button secondary" onClick={() => void reload()}>Try again</button></>
  if(!selected) return <section className="panel"><EmptyState title="Select your gym first." action={<Link to="/clubs" className="button secondary">View my clubs</Link>}>Membership plans belong to a gym. No gym is currently linked to this account.</EmptyState></section>
  if(selected.gym.status !== 'active') return <section className="panel access-notice"><LockKeyhole size={30}/><h2>This gym is {selected.gym.status}.</h2><p className="muted">Plans are unavailable while gym access is restricted.</p><Link to="/clubs" className="button secondary">Switch club</Link></section>
  return <GymPlans key={`${selected.gym.id}:${selected.role}`} membership={selected}/>
}

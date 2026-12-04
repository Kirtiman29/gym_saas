import { ArrowUpRight, Check, Eye, EyeOff, LoaderCircle, ShieldCheck, X } from 'lucide-react'
import { useId, useState } from 'react'
import type { InputHTMLAttributes, ReactNode } from 'react'
import { Link } from 'react-router'

export function Brand({compact = false}: {compact?: boolean}) {
  return <Link to="/" className="brand" aria-label="Aurum Club home"><span className="brand-mark">A<span /></span>{!compact && <span>AURUM<span className="brand-sub">C L U B</span></span>}</Link>
}
export function Spinner({label = 'Loading your workspace…'}: {label?: string}) {
  return <div className="loading-state" role="status"><LoaderCircle className="spin" size={24}/><span>{label}</span></div>
}
export function Alert({children, success = false}: {children: ReactNode; success?: boolean}) {
  return <div className={`alert ${success ? 'success' : ''}`} role={success ? 'status' : 'alert'}>{success ? <Check size={17}/> : <ShieldCheck size={17}/>}<span>{children}</span></div>
}
export function Field({label, hint, className = '', ...props}: InputHTMLAttributes<HTMLInputElement> & {label: string; hint?: string}) {
  const id = useId()
  const [visible, setVisible] = useState(false)
  const secret = props.type === 'password'
  return <div className={`field ${className}`}><label htmlFor={id}>{label}</label><div className="input-wrap"><input {...props} id={id} aria-describedby={hint ? `${id}-hint` : undefined} type={secret && visible ? 'text' : props.type}/>{secret && <button type="button" className="password-toggle" aria-label={visible ? 'Hide password' : 'Show password'} onClick={() => setVisible(!visible)}>{visible ? <EyeOff size={17}/> : <Eye size={17}/>}</button>}</div>{hint && <small id={`${id}-hint`}>{hint}</small>}</div>
}
export function Status({value}: {value: string}) {
  return <span className={`status status-${value}`}><span/>{value.replaceAll('_', ' ')}</span>
}
export function PageTitle({eyebrow, title, description, action}: {eyebrow: string; title: string; description: string; action?: ReactNode}) {
  return <div className="page-heading"><div><p className="eyebrow">{eyebrow}</p><h1>{title}</h1><p className="muted">{description}</p></div>{action}</div>
}
export function EmptyState({title, children, action}: {title: string; children: ReactNode; action?: ReactNode}) {
  return <div className="empty-state"><div className="empty-emblem"><span>A</span></div><h2>{title}</h2><p className="muted">{children}</p>{action}</div>
}
export function ActionLink({to, children}: {to: string; children: ReactNode}) {
  return <Link to={to} className="text-link">{children}<ArrowUpRight size={16}/></Link>
}
export function Dialog({title, children, onClose, className = ''}: {title: string; children: ReactNode; onClose: () => void; className?: string}) {
  const titleId = useId()
  // Native dialog provides focus containment, Escape dismissal and top-layer rendering.
  return <dialog className={`dialog ${className}`.trim()} aria-labelledby={titleId} ref={node => {if (node && !node.open) node.showModal()}} onCancel={event => {event.preventDefault(); onClose()}} onClick={event => {if(event.target === event.currentTarget) onClose()}}><div className="dialog-top"><h2 id={titleId}>{title}</h2><button type="button" className="icon-button" onClick={onClose} aria-label="Close dialog"><X size={20}/></button></div>{children}</dialog>
}

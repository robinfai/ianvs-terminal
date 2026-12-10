import {
  useEffect,
  useId,
  useRef,
  useState,
  type ButtonHTMLAttributes,
  type InputHTMLAttributes,
  type ReactNode,
  type SelectHTMLAttributes,
  type TextareaHTMLAttributes,
} from 'react'
import { IconCheck, IconCopy } from './Icons'

export function Spinner({ label = '正在加载' }: { label?: string }) {
  return (
    <span className="spinner" role="status" aria-label={label}>
      <span className="spinner__ring" aria-hidden="true" />
    </span>
  )
}

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'ghost' | 'danger'
  size?: 'md' | 'sm'
  busy?: boolean
  icon?: ReactNode
}

export function Button({
  variant = 'secondary',
  size = 'md',
  busy = false,
  icon,
  children,
  className = '',
  disabled,
  type = 'button',
  ...rest
}: ButtonProps) {
  return (
    <button
      type={type}
      className={`button button--${variant} ${size === 'sm' ? 'button--sm' : ''} ${className}`.trim()}
      disabled={disabled || busy}
      aria-busy={busy || undefined}
      {...rest}
    >
      {busy ? <Spinner label="正在处理" /> : icon}
      {children}
    </button>
  )
}

interface FieldBaseProps {
  label: string
  hint?: string
  error?: string
  required?: boolean
  children: (id: string, describedBy: string | undefined) => ReactNode
}

function FieldBase({ label, hint, error, required, children }: FieldBaseProps) {
  const id = useId()
  const hintId = hint ? `${id}-hint` : undefined
  const errorId = error ? `${id}-error` : undefined
  const describedBy = [hintId, errorId].filter(Boolean).join(' ') || undefined
  return (
    <div className={`field ${error ? 'field--error' : ''}`}>
      <label className="field__label" htmlFor={id}>
        {label}
        {required ? (
          <>
            {' '}
            <span aria-hidden="true" className="field__required">
              *
            </span>
            <span className="sr-only">（必填）</span>
          </>
        ) : null}
      </label>
      {children(id, describedBy)}
      {hint ? (
        <p id={hintId} className="field__hint">
          {hint}
        </p>
      ) : null}
      {error ? (
        <p id={errorId} className="field__error" role="alert">
          {error}
        </p>
      ) : null}
    </div>
  )
}

type TextFieldProps = Omit<InputHTMLAttributes<HTMLInputElement>, 'children'> & {
  label: string
  hint?: string
  error?: string
  mono?: boolean
}

export function TextField({ label, hint, error, required, mono = false, className = '', ...inputProps }: TextFieldProps) {
  return (
    <FieldBase label={label} hint={hint} error={error} required={required}>
      {(id, describedBy) => (
        <input
          id={id}
          className={`input ${mono ? 'input--mono' : ''} ${className}`.trim()}
          aria-invalid={error ? true : undefined}
          aria-describedby={describedBy}
          required={required}
          {...inputProps}
        />
      )}
    </FieldBase>
  )
}

type TextAreaFieldProps = Omit<TextareaHTMLAttributes<HTMLTextAreaElement>, 'children'> & {
  label: string
  hint?: string
  error?: string
  mono?: boolean
}

export function TextAreaField({
  label,
  hint,
  error,
  required,
  mono = false,
  ...textareaProps
}: TextAreaFieldProps) {
  return (
    <FieldBase label={label} hint={hint} error={error} required={required}>
      {(id, describedBy) => (
        <textarea
          id={id}
          className={`input ${mono ? 'input--mono' : ''}`}
          aria-invalid={error ? true : undefined}
          aria-describedby={describedBy}
          required={required}
          {...textareaProps}
        />
      )}
    </FieldBase>
  )
}

type SelectFieldProps = Omit<SelectHTMLAttributes<HTMLSelectElement>, 'children'> & {
  label: string
  hint?: string
  error?: string
  children: ReactNode
}

export function SelectField({ label, hint, error, required, children, ...selectProps }: SelectFieldProps) {
  return (
    <FieldBase label={label} hint={hint} error={error} required={required}>
      {(id, describedBy) => (
        <select
          id={id}
          className="input"
          aria-invalid={error ? true : undefined}
          aria-describedby={describedBy}
          required={required}
          {...selectProps}
        >
          {children}
        </select>
      )}
    </FieldBase>
  )
}

export function CheckboxField({
  label,
  hint,
  checked,
  onChange,
  disabled,
}: {
  label: string
  hint?: string
  checked: boolean
  onChange: (checked: boolean) => void
  disabled?: boolean
}) {
  const id = useId()
  return (
    <div className="checkbox-field">
      <input
        id={id}
        type="checkbox"
        checked={checked}
        disabled={disabled}
        onChange={(event) => onChange(event.target.checked)}
      />
      <label htmlFor={id}>
        <span>{label}</span>
        {hint ? <span className="checkbox-field__hint">{hint}</span> : null}
      </label>
    </div>
  )
}

export function Switch({
  checked,
  onChange,
  label,
  hint,
  disabled,
  danger,
}: {
  checked: boolean
  onChange: (checked: boolean) => void
  label: string
  hint?: string
  disabled?: boolean
  danger?: boolean
}) {
  const id = useId()
  return (
    <div className="switch-field">
      <button
        id={id}
        type="button"
        role="switch"
        aria-checked={checked}
        disabled={disabled}
        className={`switch-track ${checked ? 'switch-track--on' : ''} ${danger && checked ? 'switch-track--danger' : ''}`.trim()}
        onClick={() => onChange(!checked)}
      >
        <span className="switch-thumb" aria-hidden="true" />
      </button>
      <label className="switch-label" htmlFor={id}>
        <span className="switch-label__text">{label}</span>
        {hint ? <span className="switch-label__hint">{hint}</span> : null}
      </label>
    </div>
  )
}

export function Badge({
  tone = 'neutral',
  dot = false,
  children,
}: {
  tone?: 'neutral' | 'success' | 'warning' | 'error' | 'info'
  dot?: boolean
  children: ReactNode
}) {
  return (
    <span className={`badge badge--${tone}`}>
      {dot ? <span className="badge__dot" aria-hidden="true" /> : null}
      {children}
    </span>
  )
}

export function Card({
  title,
  subtitle,
  actions,
  children,
  className = '',
  noPadding = false,
}: {
  title?: ReactNode
  subtitle?: ReactNode
  actions?: ReactNode
  children: ReactNode
  className?: string
  noPadding?: boolean
}) {
  return (
    <section className={`card ${className}`.trim()}>
      {title || actions ? (
        <header className="card__header">
          <div className="card__heading">
            {title ? <h2 className="card__title">{title}</h2> : null}
            {subtitle ? <p className="card__subtitle">{subtitle}</p> : null}
          </div>
          {actions ? <div className="card__actions">{actions}</div> : null}
        </header>
      ) : null}
      <div className={noPadding ? 'card__body card__body--flush' : 'card__body'}>{children}</div>
    </section>
  )
}

export function StatCard({
  label,
  value,
  detail,
  icon,
  tone = 'neutral',
  progress,
}: {
  label: string
  value: ReactNode
  detail?: ReactNode
  icon?: ReactNode
  tone?: 'neutral' | 'info' | 'success' | 'warning' | 'error'
  progress?: number
}) {
  const clamped = progress === undefined ? undefined : Math.max(0, Math.min(100, progress))
  return (
    <div className={`stat-card stat-card--${tone}`}>
      <div className="stat-card__top">
        <span className="stat-card__label">{label}</span>
        {icon ? <span className="stat-card__icon" aria-hidden="true">{icon}</span> : null}
      </div>
      <div className="stat-card__value">{value}</div>
      {clamped !== undefined ? <ProgressBar value={clamped} tone={clamped >= 90 ? 'error' : clamped >= 75 ? 'warning' : 'info'} /> : null}
      {detail ? <div className="stat-card__detail">{detail}</div> : null}
    </div>
  )
}

export function ProgressBar({
  value,
  tone = 'info',
}: {
  value: number
  tone?: 'info' | 'success' | 'warning' | 'error'
}) {
  const pct = Math.max(0, Math.min(100, Number.isFinite(value) ? value : 0))
  return (
    <div className="progress-track" role="progressbar" aria-valuenow={Math.round(pct)} aria-valuemin={0} aria-valuemax={100}>
      <div className={`progress-fill progress-fill--${tone}`} style={{ width: `${pct}%` }} />
    </div>
  )
}

export function SegmentedMeter({
  segments,
}: {
  segments: { value: number; tone: 'primary' | 'success' | 'warning' | 'muted' }[]
}) {
  const total = segments.reduce((sum, s) => sum + Math.max(0, s.value), 0)
  return (
    <div className="seg-meter" aria-hidden="true">
      {segments.map((seg, i) => {
        const pct = total > 0 ? (Math.max(0, seg.value) / total) * 100 : 0
        if (pct <= 0) return null
        return <i key={i} className={`seg-meter__seg seg-meter__seg--${seg.tone}`} style={{ width: `${pct}%` }} />
      })}
    </div>
  )
}

export function Sparkline({
  values,
  tone = 'primary',
  width = 84,
  height = 22,
}: {
  values: number[]
  tone?: 'primary' | 'success' | 'warning'
  width?: number
  height?: number
}) {
  if (values.length < 2) return null
  const max = Math.max(...values)
  const min = Math.min(...values)
  const span = max - min || 1
  const points = values
    .map((v, i) => {
      const x = (i / (values.length - 1)) * (width - 4) + 2
      const y = height - 3 - ((v - min) / span) * (height - 6)
      return `${x.toFixed(1)},${y.toFixed(1)}`
    })
    .join(' ')
  return (
    <svg className={`sparkline sparkline--${tone}`} viewBox={`0 0 ${width} ${height}`} width={width} height={height} aria-hidden="true">
      <polyline fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" points={points} />
    </svg>
  )
}

export function CopyButton({ value, label = '复制' }: { value: string; label?: string }) {
  const [copied, setCopied] = useState(false)
  const timer = useRef<number | undefined>(undefined)

  useEffect(() => () => window.clearTimeout(timer.current), [])

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(value)
      setCopied(true)
      window.clearTimeout(timer.current)
      timer.current = window.setTimeout(() => setCopied(false), 1800)
    } catch {
      // Clipboard API unavailable in restricted contexts; ignore silently.
    }
  }

  return (
    <button
      type="button"
      className="copy-button"
      onClick={() => void copy()}
      aria-label={copied ? '已复制' : label}
      title={copied ? '已复制' : label}
    >
      {copied ? <IconCheck size={14} /> : <IconCopy size={14} />}
      <span>{copied ? '已复制' : label}</span>
    </button>
  )
}

export function Notice({
  tone = 'info',
  children,
  role,
}: {
  tone?: 'info' | 'success' | 'warning' | 'error'
  children: ReactNode
  role?: 'status' | 'alert'
}) {
  return (
    <div className={`notice notice--${tone}`} role={role}>
      {children}
    </div>
  )
}

export function EmptyState({
  title,
  description,
  icon,
  action,
}: {
  title: string
  description?: string
  icon?: ReactNode
  action?: ReactNode
}) {
  return (
    <div className="empty-state">
      {icon ? <div className="empty-state__icon" aria-hidden="true">{icon}</div> : null}
      <p className="empty-state__title">{title}</p>
      {description ? <p className="empty-state__description">{description}</p> : null}
      {action ? <div className="empty-state__action">{action}</div> : null}
    </div>
  )
}

const FOCUSABLE_SELECTOR =
  'button:not(:disabled), [href], input:not(:disabled), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex="-1"])'
const dialogStack: string[] = []

export function Dialog({
  open,
  title,
  onClose,
  children,
  footer,
  size = 'md',
}: {
  open: boolean
  title: string
  onClose: () => void
  children: ReactNode
  footer?: ReactNode
  size?: 'sm' | 'md' | 'lg'
}) {
  const dialogRef = useRef<HTMLDivElement>(null)
  const previouslyFocused = useRef<HTMLElement | null>(null)
  const titleId = useId()
  const closeRef = useRef(onClose)
  closeRef.current = onClose

  useEffect(() => {
    if (!open) return
    previouslyFocused.current = document.activeElement as HTMLElement | null
    const dialog = dialogRef.current
    dialogStack.push(titleId)
    const first =
      dialog?.querySelector<HTMLElement>('[data-dialog-initial-focus]') ??
      dialog?.querySelector<HTMLElement>(FOCUSABLE_SELECTOR)
    ;(first ?? dialog)?.focus()

    const handleKeyDown = (event: KeyboardEvent) => {
      if (dialogStack[dialogStack.length - 1] !== titleId) return
      if (event.key === 'Escape') {
        event.preventDefault()
        closeRef.current()
        return
      }
      if (event.key !== 'Tab' || !dialog) return
      const focusable = Array.from(dialog.querySelectorAll<HTMLElement>(FOCUSABLE_SELECTOR)).filter(
        (el) => el.getClientRects().length > 0 && el.tabIndex >= 0,
      )
      if (focusable.length === 0) {
        event.preventDefault()
        dialog.focus()
        return
      }
      if (!dialog.contains(document.activeElement)) {
        event.preventDefault()
        focusable[0].focus()
        return
      }
      const firstEl = focusable[0]
      const lastEl = focusable[focusable.length - 1]
      if (event.shiftKey && document.activeElement === firstEl) {
        event.preventDefault()
        lastEl.focus()
      } else if (!event.shiftKey && document.activeElement === lastEl) {
        event.preventDefault()
        firstEl.focus()
      }
    }
    document.addEventListener('keydown', handleKeyDown)
    return () => {
      document.removeEventListener('keydown', handleKeyDown)
      const index = dialogStack.indexOf(titleId)
      if (index !== -1) dialogStack.splice(index, 1)
      if (previouslyFocused.current?.isConnected) previouslyFocused.current.focus()
    }
  }, [open, titleId])

  if (!open) return null

  return (
    <div className="dialog-backdrop" onMouseDown={onClose}>
      <div
        className={`dialog dialog--${size}`}
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
        tabIndex={-1}
        ref={dialogRef}
        onMouseDown={(event) => event.stopPropagation()}
      >
        <header className="dialog__header">
          <h2 id={titleId} className="dialog__title">
            {title}
          </h2>
          <button type="button" className="icon-button" aria-label={`关闭${title}`} onClick={onClose}>
            ✕
          </button>
        </header>
        <div className="dialog__body">{children}</div>
        {footer ? <footer className="dialog__footer">{footer}</footer> : null}
      </div>
    </div>
  )
}

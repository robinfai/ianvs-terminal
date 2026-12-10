import { useEffect, useMemo, useState } from 'react'
import type { DataApiClient } from '../../api/client'
import { Button, CopyButton, EmptyState, Notice, Spinner } from '../../components/ui'
import { IconClipboard, IconRefresh, IconSearch } from '../../components/Icons'
import { adminError, date, number, points, shortId, type Audit, type Page } from './types'

const ACTION_LABELS: Record<string, string> = {
  'gateway.update': '网关配置更新',
  'user.policy': '用户策略更新',
  'user.credit': '长期额度调整',
}

type ActionFilter = 'all' | 'gateway.update' | 'user.policy' | 'user.credit'

export function AuditPanel({ client }: { client: DataApiClient }) {
  const [items, setItems] = useState<Audit[]>([])
  const [nextCursor, setNextCursor] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [actionFilter, setActionFilter] = useState<ActionFilter>('all')
  const [keyword, setKeyword] = useState('')

  const load = async (before = '') => {
    setBusy(true)
    setError('')
    try {
      const page = await client.admin<Page<Audit>>('audit', { query: { before } })
      setItems((prev) => (before ? [...prev, ...page.data] : page.data))
      setNextCursor(page.next_cursor)
    } catch (e) {
      setError(adminError(e))
    } finally {
      setBusy(false)
    }
  }

  useEffect(() => {
    void load()
  }, [client])

  const visibleItems = useMemo(() => {
    const q = keyword.trim().toLowerCase()
    return items.filter((entry) => {
      if (actionFilter !== 'all' && entry.action !== actionFilter) return false
      if (!q) return true
      return (
        entry.reason.toLowerCase().includes(q) ||
        entry.target.toLowerCase().includes(q) ||
        entry.actor_id.toLowerCase().includes(q) ||
        entry.action.toLowerCase().includes(q)
      )
    })
  }, [items, actionFilter, keyword])

  return (
    <div className="stack">
      <div className="row-between">
        <div className="filter-pills" role="group" aria-label="按操作类型筛选审计记录">
          {(
            [
              ['all', `全部 ${items.length}`],
              ['gateway.update', '网关配置'],
              ['user.policy', '用户策略'],
              ['user.credit', '额度调整'],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              className="filter-pill"
              aria-pressed={actionFilter === id}
              onClick={() => setActionFilter(id)}
            >
              {label}
            </button>
          ))}
        </div>

        <div className="row">
          <div className="search-input-wrap" style={{ minWidth: '13.5rem' }}>
            <span className="search-input-wrap__icon" aria-hidden="true">
              <IconSearch size={14} />
            </span>
            <label htmlFor="audit-search-input" className="sr-only">
              筛选审计记录
            </label>
            <input
              id="audit-search-input"
              type="search"
              className="input"
              value={keyword}
              onChange={(e) => setKeyword(e.target.value)}
              placeholder="筛选原因 / 对象 / 操作人…"
            />
          </div>
          <Button size="sm" variant="secondary" icon={<IconRefresh size={13} />} busy={busy} onClick={() => void load()}>
            刷新
          </Button>
        </div>
      </div>

      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}

      {busy && !items.length ? (
        <div className="empty-state">
          <Spinner label="正在加载管理审计" />
          <span className="secondary">正在加载管理审计记录…</span>
        </div>
      ) : null}

      {!busy && !visibleItems.length ? (
        <EmptyState
          icon={<IconClipboard size={18} />}
          title={items.length ? '当前筛选无匹配记录' : '暂无管理操作记录'}
          description={items.length ? '尝试清空搜索词或切换操作类型。' : undefined}
        />
      ) : null}

      {visibleItems.length > 0 ? (
        <div className="audit-stream">
          {visibleItems.map((entry) => {
            const diffLines = extractDiffLines(entry)
            return (
              <article key={entry.id} className="audit-row">
                <div className="audit-row__head">
                  <div className="row">
                    <strong>{ACTION_LABELS[entry.action] ?? entry.action}</strong>
                    <span className="text-xs muted">
                      操作人 <span className="mono">{shortId(entry.actor_id)}</span> → 对象{' '}
                      <span className="mono">{shortId(entry.target)}</span>
                    </span>
                    {entry.target !== 'gateway' ? <CopyButton value={entry.target} label="复制对象" /> : null}
                  </div>
                  <span className="text-xs muted mono">{date(entry.created_at)}</span>
                </div>

                <p className="audit-row__reason">{entry.reason}</p>

                {diffLines.length > 0 ? (
                  <div className="diff-box">
                    {diffLines.map((line, idx) => (
                      <div key={idx} className={`diff-line diff-line--${line.kind}`}>
                        {line.kind === 'del' ? '- ' : line.kind === 'add' ? '+ ' : '· '}
                        {line.text}
                      </div>
                    ))}
                  </div>
                ) : null}

                {entry.details != null ? (
                  <details className="collapsible-box">
                    <summary className="collapsible-box__summary">
                      <span>展开脱敏 JSON 快照</span>
                      <span className="mono text-xs muted">#{entry.id.slice(0, 8)}</span>
                    </summary>
                    <div className="collapsible-box__content">
                      <pre className="admin-json">{JSON.stringify(entry.details, null, 2)}</pre>
                    </div>
                  </details>
                ) : null}
              </article>
            )
          })}
        </div>
      ) : null}

      {nextCursor ? (
        <div className="row" style={{ justifyContent: 'center' }}>
          <Button size="sm" variant="secondary" busy={busy} onClick={() => void load(nextCursor)}>
            加载更多审计记录
          </Button>
        </div>
      ) : null}
    </div>
  )
}

function extractDiffLines(entry: Audit): { kind: 'del' | 'add' | 'info'; text: string }[] {
  if (!entry.details || typeof entry.details !== 'object') return []
  const d = entry.details as Record<string, unknown>
  const lines: { kind: 'del' | 'add' | 'info'; text: string }[] = []

  if (entry.action === 'user.credit') {
    const pts = typeof d.points === 'number' ? d.points : null
    const before = typeof d.before_nano_usd === 'number' ? d.before_nano_usd : null
    const after = typeof d.after_nano_usd === 'number' ? d.after_nano_usd : null
    if (before !== null) lines.push({ kind: 'del', text: `wallet.balance: ${points(before)} 点` })
    if (after !== null) {
      const delta = pts !== null ? ` (${pts > 0 ? '+' : ''}${number(pts)})` : ''
      lines.push({ kind: 'add', text: `wallet.balance: ${points(after)} 点${delta}` })
    }
  } else if (entry.action === 'user.policy') {
    const before = (d.before ?? {}) as Record<string, unknown>
    const after = (d.after ?? {}) as Record<string, unknown>
    const keys = new Set([...Object.keys(before), ...Object.keys(after)])
    for (const k of keys) {
      if (JSON.stringify(before[k]) !== JSON.stringify(after[k])) {
        lines.push({ kind: 'del', text: `${k}: ${formatVal(before[k])}` })
        lines.push({ kind: 'add', text: `${k}: ${formatVal(after[k])}` })
      }
    }
    if (lines.length === 0 && typeof d.revision === 'number') {
      lines.push({ kind: 'info', text: `revision: v${d.previous_revision ?? '?'} → v${d.revision}` })
    }
  } else if (entry.action === 'gateway.update') {
    if (typeof d.previous_revision === 'number' && typeof d.revision === 'number') {
      lines.push({ kind: 'del', text: `gateway.revision: v${d.previous_revision}` })
      lines.push({
        kind: 'add',
        text: `gateway.revision: v${d.revision} · default=${String(d.default_model ?? '—')} · daily=${typeof d.daily_quota_points === 'number' ? number(d.daily_quota_points) : '—'} 点`,
      })
    }
  }

  return lines
}

function formatVal(v: unknown): string {
  if (v === undefined || v === null) return 'inherit (default)'
  if (Array.isArray(v)) return `[${v.join(', ')}]`
  return String(v)
}

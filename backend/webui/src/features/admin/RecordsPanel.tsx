import { useEffect, useMemo, useState, type FormEvent } from 'react'
import type { DataApiClient } from '../../api/client'
import {
  Button,
  Card,
  CopyButton,
  Dialog,
  EmptyState,
  Notice,
  SelectField,
  Sparkline,
  Spinner,
  TextField,
} from '../../components/ui'
import { IconActivity, IconDownload, IconRefresh, IconSearch } from '../../components/Icons'
import {
  adminError,
  date,
  number,
  points,
  shortId,
  usdFromNano,
  type Gateway,
  type RecordRow,
  type Records,
  type Summary,
} from './types'

const utcDayOffset = (daysBack: number) =>
  new Date(Date.now() - daysBack * 86_400_000).toISOString().slice(0, 10)

const STATUS_META: Record<string, { label: string; cls: string }> = {
  settled: { label: 'settled', cls: 'status-dot-label--success' },
  pending: { label: 'pending', cls: 'status-dot-label--warning' },
  refunded: { label: 'refunded', cls: '' },
}

export function RecordsPanel({
  client,
  gateway,
  userID,
  onClearUserFilter,
}: {
  client: DataApiClient
  gateway: Gateway
  userID: string
  onClearUserFilter?: () => void
}) {
  const defaultFilters = (uid = userID) => ({
    from: utcDayOffset(6),
    to: utcDayOffset(0),
    user_id: uid,
    model: '',
    provider_id: '',
    status: '',
  })

  const [filters, setFilters] = useState(() => defaultFilters(userID))
  const [applied, setApplied] = useState(() => defaultFilters(userID))
  const [data, setData] = useState<RecordRow[]>([])
  const [summary, setSummary] = useState<Summary | null>(null)
  const [nextCursor, setNextCursor] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [inspecting, setInspecting] = useState<RecordRow | null>(null)

  const load = async (before = '') => {
    setBusy(true)
    setError('')
    try {
      const result = await client.admin<Records>('requests', { query: { ...applied, before } })
      setData((prev) => (before ? [...prev, ...result.data] : result.data))
      setSummary(result.summary)
      setNextCursor(result.next_cursor)
    } catch (e) {
      setError(adminError(e))
      if (!before) {
        setData([])
        setSummary(null)
        setNextCursor('')
      }
    } finally {
      setBusy(false)
    }
  }

  useEffect(() => {
    void load()
  }, [applied])

  const sparkSeries = useMemo(() => {
    if (data.length < 2) return []
    const buckets = new Map<string, number>()
    for (const row of data) {
      const day = row.entry.created_at.slice(0, 10)
      buckets.set(day, (buckets.get(day) ?? 0) + 1)
    }
    const keys = Array.from(buckets.keys()).sort()
    if (keys.length < 2) return [0, data.length]
    return keys.map((k) => buckets.get(k) ?? 0)
  }, [data])

  const applyRangePreset = (daysBack: number) => {
    const next = { ...filters, from: utcDayOffset(daysBack), to: utcDayOffset(0) }
    setFilters(next)
    setApplied(next)
  }

  const handleReset = () => {
    const clean = defaultFilters('')
    setFilters(clean)
    setApplied(clean)
    onClearUserFilter?.()
  }

  const handleSubmit = (event: FormEvent) => {
    event.preventDefault()
    setApplied({ ...filters, user_id: filters.user_id.trim() })
  }

  const exportCSV = () => {
    const escape = (value: string | number) =>
      '"' + String(value).replace(/^[=+@-]/, "'$&").replace(/"/g, '""') + '"'
    const rows: (string | number)[][] = [
      [
        '请求 ID',
        '用户 ID',
        '用户名',
        '时间',
        'Provider',
        '模型',
        '状态',
        '输入 token',
        '缓存 token',
        '输出 token',
        '扣费点数',
        '费率版本',
      ],
    ]
    for (const { entry: e, user_id, username } of data) {
      rows.push([
        e.id,
        user_id,
        username,
        e.created_at,
        e.provider_id || e.provider,
        e.model,
        e.status,
        e.usage.input_tokens,
        e.usage.cached_input_tokens,
        e.usage.output_tokens,
        e.usage.spent_nano_usd / 2000,
        e.pricing_snapshot.version ?? '',
      ])
    }
    const url = URL.createObjectURL(
      new Blob(['\ufeff' + rows.map((row) => row.map(escape).join(',')).join('\r\n')], {
        type: 'text/csv;charset=utf-8',
      }),
    )
    const a = document.createElement('a')
    a.href = url
    a.download = `trail-ai-usage-${applied.from}-${applied.to}.csv`
    a.click()
    setTimeout(() => URL.revokeObjectURL(url), 1000)
  }

  const totalInput = summary ? summary.input_tokens + summary.cached_input_tokens : 0
  const cacheHitRate =
    summary && totalInput > 0 ? Math.round((summary.cached_input_tokens / totalInput) * 100) : 0

  return (
    <div className="stack">
      <div className="row-between">
        <div className="filter-pills" role="group" aria-label="快捷 UTC 日期范围">
          {[
            { label: '今天 UTC', days: 0 },
            { label: '近 7 天 UTC', days: 6 },
            { label: '近 30 天 UTC', days: 29 },
            { label: '近 90 天 UTC', days: 89 },
          ].map((preset) => {
            const active =
              applied.from === utcDayOffset(preset.days) && applied.to === utcDayOffset(0)
            return (
              <button
                key={preset.label}
                type="button"
                className="filter-pill"
                aria-pressed={active}
                onClick={() => applyRangePreset(preset.days)}
              >
                {preset.label}
              </button>
            )
          })}
        </div>

        <div className="row">
          <Button size="sm" variant="secondary" icon={<IconRefresh size={13} />} disabled={busy} onClick={() => void load()}>
            刷新
          </Button>
          <Button
            size="sm"
            variant="secondary"
            icon={<IconDownload size={13} />}
            disabled={!data.length}
            onClick={exportCSV}
          >
            导出 {data.length} 条 CSV
          </Button>
        </div>
      </div>

      {/* Stripe Hairline Summary Strip with Real Data Sparkline */}
      {summary ? (
        <section className="ledger-kpi-strip" aria-label="筛选区间汇总">
          <div className="ledger-kpi">
            <div className="ledger-kpi__top">
              <span className="ledger-kpi__label">区间总请求</span>
              {sparkSeries.length >= 2 ? <Sparkline values={sparkSeries} /> : null}
            </div>
            <strong className="ledger-kpi__value">{number(summary.requests)}</strong>
            <span className="ledger-kpi__sub mono">
              {applied.from} → {applied.to}
            </span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">累计已扣额度</span>
            <strong className="ledger-kpi__value">{points(summary.spent_nano_usd)} 点</strong>
            <span className="ledger-kpi__sub">约 {usdFromNano(summary.spent_nano_usd)}</span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">待结算预占</span>
            <strong className="ledger-kpi__value">{points(summary.pending_reserved_nano_usd)} 点</strong>
            <span className="ledger-kpi__sub">
              {usdFromNano(summary.pending_reserved_nano_usd)} · pending 非退款
            </span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">Token 吞吐</span>
            <strong className="ledger-kpi__value">
              {number(summary.input_tokens + summary.cached_input_tokens + summary.output_tokens)}
            </strong>
            <span className="ledger-kpi__sub">
              缓存命中 {cacheHitRate}% · 输出 {number(summary.output_tokens)}
            </span>
          </div>
        </section>
      ) : null}

      {/* Compact Filter Card */}
      <Card title="精确筛选" subtitle="每次最多查询 90 天 UTC；列表按时间倒序每页 50 条。">
        <form className="stack" onSubmit={handleSubmit}>
          <div className="filter-6-grid">
            <TextField
              label="开始日期（UTC）"
              type="date"
              value={filters.from}
              onChange={(e) => setFilters({ ...filters, from: e.target.value })}
            />
            <TextField
              label="结束日期（UTC）"
              type="date"
              value={filters.to}
              onChange={(e) => setFilters({ ...filters, to: e.target.value })}
            />
            <TextField
              label="用户 ID（留空查全站）"
              mono
              value={filters.user_id}
              placeholder="UUID"
              onChange={(e) => setFilters({ ...filters, user_id: e.target.value })}
            />
            <SelectField
              label="模型"
              value={filters.model}
              onChange={(e) => setFilters({ ...filters, model: e.target.value })}
            >
              <option value="">全部模型</option>
              {Object.keys(gateway.models).map((id) => (
                <option key={id} value={id}>
                  {id}
                </option>
              ))}
            </SelectField>
            <SelectField
              label="Provider"
              value={filters.provider_id}
              onChange={(e) => setFilters({ ...filters, provider_id: e.target.value })}
            >
              <option value="">全部</option>
              {Object.entries(gateway.providers).map(([id, p]) => (
                <option key={id} value={id}>
                  {p.name || id}
                </option>
              ))}
            </SelectField>
            <SelectField
              label="结算状态"
              value={filters.status}
              onChange={(e) => setFilters({ ...filters, status: e.target.value })}
            >
              <option value="">全部</option>
              <option value="settled">已结算 (settled)</option>
              <option value="pending">待结算预占 (pending)</option>
              <option value="refunded">已释放预占 (refunded)</option>
            </SelectField>
          </div>
          <div className="row">
            <Button type="submit" size="sm" variant="primary" icon={<IconSearch size={13} />} busy={busy}>
              查询
            </Button>
            <Button size="sm" variant="ghost" disabled={busy} onClick={handleReset}>
              重置条件
            </Button>
          </div>
        </form>
      </Card>

      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}

      {/* Ledger Table */}
      <Card
        title={`请求账本明细（已加载 ${data.length} 条）`}
        noPadding
        actions={busy ? <Spinner label="正在加载使用记录" /> : null}
      >
        {!data.length && !busy && !error ? (
          <EmptyState
            icon={<IconActivity size={18} />}
            title="该筛选范围内暂无使用记录"
            description="尝试扩大 UTC 日期范围或重置筛选条件。"
          />
        ) : (
          <div className="table-wrapper">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">时间</th>
                  <th scope="col">用户</th>
                  <th scope="col">模型 / Provider</th>
                  <th scope="col">状态</th>
                  <th scope="col" className="data-table__num">输入 / 缓存 / 输出</th>
                  <th scope="col" className="data-table__num">结算点数</th>
                  <th scope="col" className="data-table__num">快照</th>
                </tr>
              </thead>
              <tbody>
                {data.map((row) => {
                  const e = row.entry
                  const status = STATUS_META[e.status] ?? { label: e.status, cls: '' }
                  return (
                    <tr key={`${row.user_id}-${e.id}`}>
                      <td className="mono text-xs" style={{ whiteSpace: 'nowrap' }}>
                        {date(e.created_at)}
                      </td>
                      <td>
                        <strong>{row.username ? `@${row.username}` : shortId(row.user_id)}</strong>
                      </td>
                      <td>
                        <span className="mono">{e.model}</span>{' '}
                        <span className="text-xs muted">{e.provider_id || e.provider}</span>
                      </td>
                      <td>
                        <span className={`status-dot-label ${status.cls}`}>{status.label}</span>
                      </td>
                      <td className="data-table__num mono text-xs">
                        {number(e.usage.input_tokens)} / {number(e.usage.cached_input_tokens)} /{' '}
                        {number(e.usage.output_tokens)}
                      </td>
                      <td className="data-table__num mono">
                        <strong>{points(e.usage.spent_nano_usd)} 点</strong>
                        {e.status === 'pending' && e.reserved_nano_usd > 0 ? (
                          <div className="text-xs muted">预占 {points(e.reserved_nano_usd)}</div>
                        ) : null}
                      </td>
                      <td className="data-table__num">
                        <button type="button" className="btn-link" onClick={() => setInspecting(row)}>
                          详情
                        </button>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {nextCursor ? (
        <div className="row" style={{ justifyContent: 'center' }}>
          <Button size="sm" variant="secondary" busy={busy} onClick={() => void load(nextCursor)}>
            加载更多记录
          </Button>
        </div>
      ) : null}

      <Dialog
        open={Boolean(inspecting)}
        size="md"
        title="请求与固化费率快照"
        onClose={() => setInspecting(null)}
        footer={
          <Button data-dialog-initial-focus onClick={() => setInspecting(null)}>
            关闭
          </Button>
        }
      >
        {inspecting ? (
          <div className="stack">
            <dl className="kv-list">
              <div className="kv">
                <dt>请求 ID</dt>
                <dd className="row">
                  <span className="code-chip break-word">{inspecting.entry.id}</span>
                  <CopyButton value={inspecting.entry.id} label="复制" />
                </dd>
              </div>
              <div className="kv">
                <dt>用户</dt>
                <dd className="row">
                  <strong>{inspecting.username ? `@${inspecting.username}` : '未知'}</strong>
                  <span className="code-chip">{shortId(inspecting.user_id)}</span>
                </dd>
              </div>
              <div className="kv">
                <dt>模型路由</dt>
                <dd className="mono">
                  {inspecting.entry.model} → {inspecting.entry.upstream_model}（
                  {inspecting.entry.provider_id || inspecting.entry.provider}）
                </dd>
              </div>
              <div className="kv">
                <dt>创建时间</dt>
                <dd className="mono">{date(inspecting.entry.created_at)}</dd>
              </div>
              {inspecting.entry.settled_at ? (
                <div className="kv">
                  <dt>结算时间</dt>
                  <dd className="mono">{date(inspecting.entry.settled_at)}</dd>
                </div>
              ) : null}
              <div className="kv">
                <dt>费用结算</dt>
                <dd className="mono">
                  已扣 <strong>{points(inspecting.entry.usage.spent_nano_usd)} 点</strong>（
                  {usdFromNano(inspecting.entry.usage.spent_nano_usd)}）
                  {inspecting.entry.reserved_nano_usd > 0
                    ? ` · 预占 ${points(inspecting.entry.reserved_nano_usd)} 点`
                    : ''}
                </dd>
              </div>
            </dl>
            <div className="preset-preview">
              <div className="row-between">
                <strong>费率快照（$/1M token）</strong>
                <span className="code-chip">{inspecting.entry.pricing_snapshot.version || '未标记'}</span>
              </div>
              <span className="mono text-xs">
                输入 ${inspecting.entry.pricing_snapshot.input_nano_usd_per_token / 1000} · 缓存 $
                {inspecting.entry.pricing_snapshot.cached_input_nano_usd_per_token / 1000} · 输出 $
                {inspecting.entry.pricing_snapshot.output_nano_usd_per_token / 1000}
              </span>
            </div>
          </div>
        ) : null}
      </Dialog>
    </div>
  )
}

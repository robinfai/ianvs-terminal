import { useEffect, useMemo, useRef, useState, type FormEvent } from 'react'
import type { DataApiClient } from '../../api/client'
import {
  Badge,
  Button,
  Card,
  CopyButton,
  Dialog,
  EmptyState,
  Notice,
  SegmentedMeter,
  Spinner,
  Switch,
  TextField,
} from '../../components/ui'
import { IconRefresh, IconSearch, IconUsers } from '../../components/Icons'
import {
  RATE_LIMIT_FIELDS,
  adminError,
  date,
  number,
  points,
  shortId,
  usdFromNano,
  type Gateway,
  type Page,
  type Policy,
  type User,
  type UserDetail,
} from './types'

export { adminError }

type UserFilter = 'all' | 'active' | 'disabled' | 'admin'

export function UsersPanel({
  client,
  gateway,
  viewRecords,
  onPolicySaved,
}: {
  client: DataApiClient
  gateway: Gateway
  viewRecords: (id: string) => void
  onPolicySaved?: () => void
}) {
  const [queryInput, setQueryInput] = useState('')
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState<UserFilter>('all')
  const [users, setUsers] = useState<User[]>([])
  const [nextCursor, setNextCursor] = useState('')
  const [selectedId, setSelectedId] = useState('')
  const [detail, setDetail] = useState<UserDetail | null>(null)
  const [listLoading, setListLoading] = useState(false)
  const [detailLoading, setDetailLoading] = useState(false)
  const [error, setError] = useState('')
  const sequence = useRef(0)

  const loadUsers = async (after = '', autoSelect = false) => {
    setListLoading(true)
    setError('')
    try {
      const page = await client.admin<Page<User>>('users', { query: { q: search, after } })
      setUsers((prev) => (after ? [...prev, ...page.data] : page.data))
      setNextCursor(page.next_cursor)
      if (autoSelect && !after && page.data.length > 0 && !selectedId) {
        void openUser(page.data[0].id)
      }
    } catch (e) {
      setError(adminError(e))
    } finally {
      setListLoading(false)
    }
  }

  const openUser = async (id: string) => {
    const current = ++sequence.current
    setSelectedId(id)
    setDetailLoading(true)
    setError('')
    try {
      const value = await client.admin<UserDetail>(`users/${id}`)
      if (current === sequence.current) setDetail(value)
    } catch (e) {
      if (current === sequence.current) {
        setDetail(null)
        setError(adminError(e))
      }
    } finally {
      if (current === sequence.current) setDetailLoading(false)
    }
  }

  useEffect(() => {
    void loadUsers('', true)
  }, [search])

  const filteredUsers = useMemo(
    () =>
      users.filter((u) => {
        if (statusFilter === 'active') return !u.ai_disabled
        if (statusFilter === 'disabled') return u.ai_disabled
        if (statusFilter === 'admin') return u.is_admin
        return true
      }),
    [users, statusFilter],
  )

  const handleSearchSubmit = (e: FormEvent) => {
    e.preventDefault()
    setSearch(queryInput.trim())
  }

  const handleUpdatedDetail = (next: UserDetail) => {
    setDetail(next)
    setUsers((prev) =>
      prev.map((u) => (u.id === next.id ? { ...u, ai_disabled: Boolean(next.policy.disabled) } : u)),
    )
    onPolicySaved?.()
  }

  return (
    <div className="stack">
      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}

      <div className="admin-master-detail">
        <aside className="user-directory" aria-label="用户目录">
          <div className="user-directory__controls">
            <form className="search-box" onSubmit={handleSearchSubmit}>
              <div className="search-input-wrap">
                <span className="search-input-wrap__icon" aria-hidden="true">
                  <IconSearch size={14} />
                </span>
                <label htmlFor="admin-user-search" className="sr-only">
                  搜索用户名
                </label>
                <input
                  id="admin-user-search"
                  type="search"
                  className="input"
                  value={queryInput}
                  onChange={(e) => setQueryInput(e.target.value)}
                  placeholder="搜索用户名…"
                />
              </div>
              <Button
                size="sm"
                variant="secondary"
                aria-label="刷新用户列表"
                title="刷新用户列表"
                disabled={listLoading}
                onClick={() => void loadUsers()}
              >
                <IconRefresh size={13} />
              </Button>
            </form>

            <div className="filter-pills" role="group" aria-label="按状态筛选用户">
              {(
                [
                  ['all', `全部 ${users.length}`],
                  ['active', '可用'],
                  ['disabled', '已禁用'],
                  ['admin', '管理员'],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  className="filter-pill"
                  aria-pressed={statusFilter === id}
                  onClick={() => setStatusFilter(id)}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          <div className="user-list" role="list">
            {filteredUsers.map((u) => (
              <button
                key={u.id}
                type="button"
                role="listitem"
                className="user-row"
                aria-current={selectedId === u.id ? 'true' : undefined}
                onClick={() => void openUser(u.id)}
              >
                <span className="user-row__body">
                  <span className="user-row__name">@{u.username}</span>
                  <span className="user-row__sub">
                    {u.is_admin ? '管理员' : '普通用户'} · {shortId(u.id)}
                  </span>
                </span>
                <span
                  className={`status-dot-label ${u.ai_disabled ? 'status-dot-label--warning' : 'status-dot-label--success'}`}
                >
                  {u.ai_disabled ? '禁用' : '正常'}
                </span>
              </button>
            ))}

            {!filteredUsers.length && !listLoading ? (
              <EmptyState
                icon={<IconUsers size={16} />}
                title="没有匹配用户"
                description={search ? `未找到 "${search}"` : undefined}
              />
            ) : null}

            {listLoading ? (
              <div className="empty-state">
                <Spinner label="正在加载用户列表" />
              </div>
            ) : null}
          </div>

          {nextCursor ? (
            <div className="user-directory__footer">
              <Button size="sm" variant="ghost" disabled={listLoading} onClick={() => void loadUsers(nextCursor)}>
                加载更多
              </Button>
            </div>
          ) : null}
        </aside>

        <div className="stack">
          {detailLoading && !detail ? (
            <Card>
              <div className="empty-state">
                <Spinner label="正在加载用户详情" />
                <p className="secondary">正在读取用户额度与策略…</p>
              </div>
            </Card>
          ) : detail ? (
            <UserEditor
              key={`${detail.id}-${detail.revision}`}
              value={detail}
              gateway={gateway}
              client={client}
              loading={detailLoading}
              updated={handleUpdatedDetail}
              refresh={() => void openUser(detail.id)}
              viewRecords={() => viewRecords(detail.id)}
            />
          ) : (
            <Card>
              <EmptyState
                icon={<IconUsers size={20} />}
                title="选择一个用户管理额度"
                description="在左侧目录选择用户查看余额、限流覆盖与长期额度调整。"
              />
            </Card>
          )}
        </div>
      </div>
    </div>
  )
}

function UserEditor({
  value,
  gateway,
  client,
  loading,
  updated,
  refresh,
  viewRecords,
}: {
  value: UserDetail
  gateway: Gateway
  client: DataApiClient
  loading: boolean
  updated: (u: UserDetail) => void
  refresh: () => void
  viewRecords: () => void
}) {
  const [rates, setRates] = useState<Record<string, string>>(() =>
    Object.fromEntries(
      RATE_LIMIT_FIELDS.map(({ key }) => [key, value.policy[key] == null ? '' : String(value.policy[key])]),
    ),
  )
  const [dailyPoints, setDailyPoints] = useState(
    value.policy.daily_budget_nano_usd == null ? '' : String(value.policy.daily_budget_nano_usd / 2000),
  )
  const [dailyRequests, setDailyRequests] = useState(
    value.policy.daily_requests == null ? '' : String(value.policy.daily_requests),
  )
  const [disabled, setDisabled] = useState(value.policy.disabled ?? false)
  const [restricted, setRestricted] = useState(value.policy.allowed_models != null)
  const [allowed, setAllowed] = useState<string[]>(value.policy.allowed_models ?? [])
  const [policyReason, setPolicyReason] = useState('')

  const [creditAmount, setCreditAmount] = useState('')
  const [creditReason, setCreditReason] = useState('')
  const [confirmCreditOpen, setConfirmCreditOpen] = useState(false)

  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const creditOperation = useRef<{ signature: string; id: string } | null>(null)

  const rateErrors = useMemo(() => {
    const errors: Record<string, string> = {}
    for (const field of RATE_LIMIT_FIELDS) {
      const raw = rates[field.key]
      if (raw === '') continue
      const parsed = Number(raw)
      if (!Number.isSafeInteger(parsed) || parsed < 1 || parsed > field.max) {
        errors[field.key] = `1–${number(field.max)}`
      }
    }
    return errors
  }, [rates])

  const hasInvalidRates = Object.keys(rateErrors).length > 0

  const nextPolicyPayload: Policy = useMemo(
    () => ({
      ...value.policy,
      ...Object.fromEntries(
        RATE_LIMIT_FIELDS.map(({ key }) => [key, rates[key] === '' ? null : Number(rates[key])]),
      ),
      disabled,
      daily_budget_nano_usd: dailyPoints === '' ? null : Math.round(Number(dailyPoints) * 2000),
      daily_requests: dailyRequests === '' ? null : Number(dailyRequests),
      allowed_models: restricted ? allowed : null,
    }),
    [value.policy, rates, disabled, dailyPoints, dailyRequests, restricted, allowed],
  )

  const hasCustomOverrides = Boolean(
    disabled ||
      restricted ||
      dailyPoints !== '' ||
      dailyRequests !== '' ||
      RATE_LIMIT_FIELDS.some(({ key }) => rates[key] !== ''),
  )

  const resetPolicyToDefaults = () => {
    setDisabled(false)
    setRestricted(false)
    setAllowed([])
    setDailyPoints('')
    setDailyRequests('')
    setRates(Object.fromEntries(RATE_LIMIT_FIELDS.map(({ key }) => [key, ''])))
  }

  const savePolicy = async (event: FormEvent) => {
    event.preventDefault()
    if (busy || hasInvalidRates || policyReason.trim().length < 3) return
    setBusy(true)
    setError('')
    setSuccess('')
    try {
      const response = await client.admin<UserDetail>(`users/${value.id}/policy`, {
        method: 'PUT',
        body: {
          revision: value.revision,
          reason: policyReason.trim(),
          policy: nextPolicyPayload,
        },
      })
      updated(response)
      setPolicyReason('')
      setSuccess('用户额度与限流策略已保存并生效。')
    } catch (e) {
      setError(adminError(e))
    } finally {
      setBusy(false)
    }
  }

  const parsedCreditPoints = Number(creditAmount)
  const validCreditPoints =
    creditAmount.trim() !== '' &&
    Number.isSafeInteger(parsedCreditPoints) &&
    parsedCreditPoints !== 0 &&
    parsedCreditPoints >= -1_000_000_000 &&
    parsedCreditPoints <= 1_000_000_000

  const currentBalanceNano = value.wallet.balance_nano_usd
  const reservedNano = value.wallet.reserved_nano_usd
  const availWalletNano = Math.max(0, currentBalanceNano - reservedNano)
  const nextBalanceNano = validCreditPoints ? currentBalanceNano + parsedCreditPoints * 2000 : currentBalanceNano
  const wouldOverdraw = validCreditPoints && nextBalanceNano < reservedNano

  const executeCredit = async () => {
    if (busy || !validCreditPoints || wouldOverdraw || creditReason.trim().length < 3) return
    setBusy(true)
    setError('')
    setSuccess('')
    setConfirmCreditOpen(false)
    const signature = `${value.id}:${creditAmount}:${creditReason.trim()}`
    if (creditOperation.current?.signature !== signature) {
      creditOperation.current = { signature, id: crypto.randomUUID() }
    }
    try {
      await client.admin(`users/${value.id}/credits`, {
        method: 'POST',
        body: {
          operation_id: creditOperation.current.id,
          points: parsedCreditPoints,
          reason: creditReason.trim(),
        },
      })
      setSuccess(`长期额度调整（${parsedCreditPoints > 0 ? '+' : ''}${number(parsedCreditPoints)} 点）已到账并记录审计。`)
      setCreditAmount('')
      setCreditReason('')
      creditOperation.current = null
      const fresh = await client.admin<UserDetail>(`users/${value.id}`)
      updated(fresh)
    } catch (e) {
      setError(adminError(e))
    } finally {
      setBusy(false)
    }
  }

  const dailyUsedNano = Math.max(0, value.daily_budget_nano_usd - value.daily_remaining_nano_usd)
  const dailyPct =
    value.daily_budget_nano_usd > 0 ? Math.min(100, Math.round((dailyUsedNano / value.daily_budget_nano_usd) * 100)) : 0
  const reqPct =
    value.daily_requests > 0 ? Math.min(100, Math.round((value.requests_today / value.daily_requests) * 100)) : 0

  return (
    <div className="stack">
      <div className="user-header-bar">
        <div className="stack-sm">
          <div className="row">
            <h2 style={{ fontSize: '1.1rem' }}>@{value.username}</h2>
            <Badge tone={value.policy.disabled ? 'warning' : 'success'}>
              {value.policy.disabled ? 'AI 已禁用' : 'AI 正常'}
            </Badge>
            <span className="code-chip">v{value.revision}</span>
          </div>
          <div className="row">
            <span className="text-xs muted mono">{value.id}</span>
            <CopyButton value={value.id} label="复制" />
          </div>
        </div>
        <div className="row">
          <Button size="sm" variant="secondary" busy={loading} onClick={refresh}>
            刷新
          </Button>
          <Button size="sm" variant="secondary" onClick={viewRecords}>
            查看调用记录 →
          </Button>
        </div>
      </div>

      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}
      {success ? (
        <Notice tone="success" role="status">
          {success}
        </Notice>
      ) : null}

      {/* Stripe Hairline Balance Sheet Strip */}
      <section className="ledger-kpi-strip ledger-kpi-strip--two" aria-label="用户额度与钱包概览">
        <div className="ledger-kpi">
          <div className="ledger-kpi__top">
            <span className="ledger-kpi__label">每日免费已用 / 总额</span>
            <span className="mono text-xs muted">{dailyPct}%</span>
          </div>
          <strong className="ledger-kpi__value">
            {points(dailyUsedNano)} / {points(value.daily_budget_nano_usd)} 点
          </strong>
          <SegmentedMeter
            segments={[
              { value: dailyUsedNano, tone: dailyPct >= 90 ? 'warning' : 'primary' },
              { value: value.daily_remaining_nano_usd, tone: 'muted' },
            ]}
          />
          <span className="ledger-kpi__sub">
            今日请求 {number(value.requests_today)} / {number(value.daily_requests)}（{reqPct}%）· 重置 {date(value.reset_at)}
          </span>
        </div>

        <div className="ledger-kpi">
          <div className="ledger-kpi__top">
            <span className="ledger-kpi__label">长期钱包（可用 / 预占）</span>
            <span className="mono text-xs muted">{usdFromNano(currentBalanceNano)}</span>
          </div>
          <strong className="ledger-kpi__value">{points(currentBalanceNano)} 点</strong>
          <SegmentedMeter
            segments={[
              { value: availWalletNano, tone: 'success' },
              { value: reservedNano, tone: 'warning' },
            ]}
          />
          <span className="ledger-kpi__sub">
            可用 {points(availWalletNano)} 点 · 预占 {points(reservedNano)} 点 · 累计消费 {points(value.wallet.spent_nano_usd)} 点
          </span>
        </div>
      </section>

      {/* Policy Card */}
      <Card
        title="额度与滚动限流覆盖"
        subtitle="留空继承全局默认；填 0 表示关闭免费额度或请求名额。"
        actions={
          <div className="row">
            <Badge tone={hasCustomOverrides ? 'info' : 'neutral'}>
              {hasCustomOverrides ? '已自定义覆盖' : '全部继承默认'}
            </Badge>
            {hasCustomOverrides ? (
              <button type="button" className="btn-link" onClick={resetPolicyToDefaults}>
                恢复默认
              </button>
            ) : null}
          </div>
        }
      >
        <form className="stack" onSubmit={(e) => void savePolicy(e)}>
          <div className="policy-section">
            <div className="row-between">
              <Switch
                checked={disabled}
                danger
                label="禁用此用户 AI 访问"
                hint="保存后立即拒绝新请求，进行中请求继续结算。"
                onChange={setDisabled}
              />
              <Switch
                checked={restricted}
                label="限制模型白名单"
                onChange={setRestricted}
              />
            </div>

            {restricted ? (
              <div className="stack-sm">
                <div className="model-pill-grid">
                  {Object.entries(gateway.models).map(([id, m]) => {
                    const checked = allowed.includes(id)
                    return (
                      <label key={id} className={`model-pill ${checked ? 'model-pill--checked' : ''}`}>
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={(e) =>
                            setAllowed((prev) =>
                              e.target.checked ? [...prev, id] : prev.filter((x) => x !== id),
                            )
                          }
                        />
                        <span className="mono">{id}</span>
                        {m.disabled ? <span className="text-xs muted">(停用)</span> : null}
                      </label>
                    )
                  })}
                </div>
                {allowed.length === 0 ? (
                  <p className="field__hint">白名单为空时将禁止该用户调用所有模型。</p>
                ) : null}
              </div>
            ) : null}
          </div>

          <div className="policy-section">
            <div className="form-grid">
              <TextField
                label="每日免费额度覆盖（点）"
                type="number"
                min="0"
                max="1000000000"
                step="1"
                value={dailyPoints}
                placeholder={`继承 ${number(gateway.daily_quota_points)}`}
                onChange={(e) => setDailyPoints(e.target.value)}
              />
              <TextField
                label="每日请求上限覆盖（次）"
                type="number"
                min="0"
                max="1000000"
                step="1"
                value={dailyRequests}
                placeholder={`继承 ${number(gateway.daily_requests)}`}
                onChange={(e) => setDailyRequests(e.target.value)}
              />
            </div>

            <div className="policy-section__head">
              <span className="policy-section__title">滚动窗口限流（跨模型共享，留空继承）</span>
            </div>
            <div className="rate-5-grid">
              {RATE_LIMIT_FIELDS.map(({ key, fallback, max }) => {
                const shortLabels: Record<string, string> = {
                  requests_per_second: '每秒请求 (RPS)',
                  requests_per_minute: '每分请求 (RPM)',
                  requests_per_hour: '每时请求 (RPH)',
                  tokens_per_minute: '每分 Token (TPM)',
                  tokens_per_hour: '每时 Token (TPH)',
                }
                return (
                  <TextField
                    key={key}
                    label={shortLabels[key] ?? key}
                    type="number"
                    min="1"
                    max={max}
                    step="1"
                    value={rates[key]}
                    placeholder={String(fallback)}
                    error={rateErrors[key]}
                    onChange={(e) => setRates((prev) => ({ ...prev, [key]: e.target.value }))}
                  />
                )
              })}
            </div>
          </div>

          <div className="policy-section">
            <div className="row-between">
              <div style={{ flex: 1, minWidth: '14rem' }}>
                <label htmlFor="policy-audit-reason" className="sr-only">
                  策略修改原因
                </label>
                <input
                  id="policy-audit-reason"
                  className="input"
                  value={policyReason}
                  maxLength={500}
                  placeholder="策略修改原因（必填 3–500 字，写入审计）"
                  onChange={(e) => setPolicyReason(e.target.value)}
                />
              </div>
              <Button
                type="submit"
                size="sm"
                variant="primary"
                busy={busy}
                disabled={hasInvalidRates || policyReason.trim().length < 3}
              >
                保存用户策略
              </Button>
            </div>
          </div>
        </form>
      </Card>

      {/* Credit Adjustment Card */}
      <Card
        title="人工调整长期额度"
        subtitle="按整数差额记账（正数充值、负数扣减），不改写历史消费，不可挪用预占余额。"
        actions={
          <div className="filter-pills">
            {[10000, 50000, 100000, -10000].map((preset) => (
              <button
                key={preset}
                type="button"
                className="filter-pill"
                onClick={() => setCreditAmount(String(preset))}
              >
                {preset > 0 ? `+${number(preset)}` : number(preset)}
              </button>
            ))}
          </div>
        }
      >
        <div className="stack">
          <div className="form-grid">
            <TextField
              label="调整点数（非零整数）"
              type="number"
              step="1"
              value={creditAmount}
              placeholder="例如 50000 或 -10000"
              error={
                creditAmount.trim() !== '' && !validCreditPoints
                  ? '请输入非零整数'
                  : wouldOverdraw
                    ? `超出可扣余额（上限 ${points(availWalletNano)} 点）`
                    : undefined
              }
              onChange={(e) => setCreditAmount(e.target.value)}
            />
            <TextField
              label="调整原因（3–500 字）"
              required
              value={creditReason}
              maxLength={500}
              placeholder="例如：故障补偿 / 活动赠礼"
              onChange={(e) => setCreditReason(e.target.value)}
            />
          </div>

          <div className="row-between">
            {validCreditPoints ? (
              <span className={`mono text-sm ${wouldOverdraw ? 'field__error' : ''}`}>
                {points(currentBalanceNano)} → <strong>{points(nextBalanceNano)} 点</strong>（
                {usdFromNano(nextBalanceNano)}）
              </span>
            ) : (
              <span className="text-xs muted">幂等操作 UUID 保护：网络中断重试不会重复入账。</span>
            )}
            <Button
              size="sm"
              variant="primary"
              disabled={busy || !validCreditPoints || wouldOverdraw || creditReason.trim().length < 3}
              onClick={() => setConfirmCreditOpen(true)}
            >
              核对并确认调整
            </Button>
          </div>
        </div>
      </Card>

      <Dialog
        open={confirmCreditOpen}
        size="sm"
        title="确认调整长期额度"
        onClose={() => {
          if (!busy) setConfirmCreditOpen(false)
        }}
        footer={
          <>
            <Button data-dialog-initial-focus onClick={() => setConfirmCreditOpen(false)} disabled={busy}>
              取消
            </Button>
            <Button variant="primary" busy={busy} onClick={() => void executeCredit()}>
              确认写入账本
            </Button>
          </>
        }
      >
        <dl className="kv-list">
          <div className="kv">
            <dt>目标用户</dt>
            <dd>
              <strong>@{value.username}</strong>
            </dd>
          </div>
          <div className="kv">
            <dt>调整差额</dt>
            <dd className="mono">
              <strong>
                {parsedCreditPoints > 0 ? '+' : ''}
                {number(parsedCreditPoints)} 点
              </strong>
            </dd>
          </div>
          <div className="kv">
            <dt>余额变化</dt>
            <dd className="mono">
              {points(currentBalanceNano)} → <strong>{points(nextBalanceNano)} 点</strong>
            </dd>
          </div>
          <div className="kv">
            <dt>操作原因</dt>
            <dd>{creditReason.trim()}</dd>
          </div>
        </dl>
      </Dialog>
    </div>
  )
}

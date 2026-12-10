export interface Price {
  version?: string
  input_nano_usd_per_token: number
  cached_input_nano_usd_per_token: number
  output_nano_usd_per_token: number
}

export interface Provider {
  proxy_url?: string
  proxy_username?: string
  proxy_password?: string
  has_proxy_password?: boolean
  name: string
  type: string
  endpoint: string
  api_key?: string
  has_key: boolean
  disabled: boolean
}

export interface Model {
  provider_id: string
  model: string
  disabled: boolean
  max_output_tokens: number
  pricing: Price
}

export interface Policy {
  requests_per_second?: number | null
  requests_per_minute?: number | null
  requests_per_hour?: number | null
  tokens_per_minute?: number | null
  tokens_per_hour?: number | null
  disabled?: boolean
  daily_budget_nano_usd?: number | null
  daily_requests?: number | null
  allowed_models: string[] | null
  pricing_overrides?: Record<string, Price>
}

export interface Gateway {
  revision: number
  providers: Record<string, Provider>
  models: Record<string, Model>
  default_model: string
  daily_quota_points: number
  daily_requests: number
  users: Record<string, Policy>
}

export interface User {
  id: string
  username: string
  created_at: string
  ai_disabled: boolean
  is_admin: boolean
}

export interface Usage {
  spent_nano_usd: number
  reserved_nano_usd: number
  input_tokens: number
  cached_input_tokens: number
  output_tokens: number
  settled_requests: number
  pending_requests: number
}

export interface UserDetail {
  id: string
  username: string
  revision: number
  policy: Policy
  daily_budget_nano_usd: number
  daily_remaining_nano_usd: number
  daily_requests: number
  requests_today: number
  wallet: {
    balance_nano_usd: number
    reserved_nano_usd: number
    spent_nano_usd: number
  }
  usage: Usage
  reset_at: string
}

export interface Entry {
  provider_id?: string
  id: string
  model: string
  provider: string
  upstream_model: string
  pricing_snapshot: Price
  reserved_nano_usd: number
  status: string
  usage: Usage
  created_at: string
  settled_at?: string
}

export interface RecordRow {
  user_id: string
  username: string
  entry: Entry
}

export interface Summary {
  requests: number
  spent_nano_usd: number
  pending_reserved_nano_usd: number
  input_tokens: number
  cached_input_tokens: number
  output_tokens: number
}

export interface Records {
  data: RecordRow[]
  next_cursor: string
  summary: Summary
}

export interface Audit {
  id: string
  actor_id: string
  action: string
  target: string
  reason: string
  created_at: string
  details?: unknown
}

export interface Page<T> {
  data: T[]
  next_cursor: string
}

export const RATE_LIMIT_FIELDS = [
  { key: 'requests_per_second', label: '每秒请求数 (RPS)', fallback: 5, max: 10000 },
  { key: 'requests_per_minute', label: '每分钟请求数 (RPM)', fallback: 50, max: 10000 },
  { key: 'requests_per_hour', label: '每小时请求数 (RPH)', fallback: 500, max: 10000 },
  { key: 'tokens_per_minute', label: '每分钟 Token (TPM)', fallback: 500000, max: 1000000000 },
  { key: 'tokens_per_hour', label: '每小时 Token (TPH)', fallback: 5000000, max: 1000000000 },
] as const

export type RateLimitKey = (typeof RATE_LIMIT_FIELDS)[number]['key']

export const points = (nano: number): string =>
  new Intl.NumberFormat('zh-CN', { maximumFractionDigits: 3 }).format(nano / 2000)

export const usdFromNano = (nano: number): string => {
  const dollars = nano / 1_000_000_000
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: dollars > 0 && dollars < 0.01 ? 4 : 2,
    maximumFractionDigits: dollars > 0 && dollars < 0.01 ? 4 : 2,
  }).format(dollars)
}

export const usdFromPoints = (pts: number): string => usdFromNano(pts * 2000)

export const number = (n: number): string => new Intl.NumberFormat('zh-CN').format(n)

export const date = (value: string): string =>
  new Date(value).toLocaleString('zh-CN', { hour12: false })

export const shortId = (id: string): string =>
  id.length > 14 ? `${id.slice(0, 8)}…${id.slice(-4)}` : id

function isApiError(e: unknown): e is Error & { status: number; code: string } {
  return (
    e instanceof Error &&
    e.name === 'ApiError' &&
    typeof (e as { status?: unknown }).status === 'number' &&
    typeof (e as { code?: unknown }).code === 'string'
  )
}

export function adminError(e: unknown): string {
  if (isApiError(e)) {
    if (e.code === 'revision_conflict') return '配置已被其他操作修改，请刷新详情后重试。'
    if (e.status === 403) return '当前账号没有管理权限。'
    if (e.status === 400 && e.code === 'secure_transport_required') return '管理接口要求 HTTPS 安全传输。'
    if (e.code === 'invalid_range') return '日期范围无效：请使用最多 90 天的 UTC 日期范围。'
    if (e.code === 'invalid_user') return '指定的用户 ID 不存在，请检查后重试。'
  }
  return '操作未完成。请检查输入、原因及余额；若刚调整额度时网络中断，请使用相同内容重试，不会重复到账。'
}

export function summarizeGatewayDiff(before: Gateway, after: Gateway): string[] {
  const changes: string[] = []
  if (before.default_model !== after.default_model) {
    changes.push(`默认模型：${before.default_model || '未设置'} → ${after.default_model}`)
  }
  if (before.daily_quota_points !== after.daily_quota_points) {
    changes.push(`默认每日免费额度：${number(before.daily_quota_points)} → ${number(after.daily_quota_points)} 点`)
  }
  if (before.daily_requests !== after.daily_requests) {
    changes.push(`默认每日请求上限：${number(before.daily_requests)} → ${number(after.daily_requests)}`)
  }

  const allProviderIds = new Set([...Object.keys(before.providers), ...Object.keys(after.providers)])
  for (const id of allProviderIds) {
    const prev = before.providers[id]
    const next = after.providers[id]
    if (!prev && next) changes.push(`新增 Provider：${id}`)
    else if (prev && !next) changes.push(`移除 Provider：${id}`)
    else if (prev && next && JSON.stringify(prev) !== JSON.stringify(next)) {
      changes.push(`更新 Provider：${next.name || id}`)
    }
  }

  const allModelIds = new Set([...Object.keys(before.models), ...Object.keys(after.models)])
  for (const id of allModelIds) {
    const prev = before.models[id]
    const next = after.models[id]
    if (!prev && next) changes.push(`新增模型：${id}`)
    else if (prev && !next) changes.push(`移除模型：${id}`)
    else if (prev && next && JSON.stringify(prev) !== JSON.stringify(next)) {
      changes.push(`更新模型配置：${id}`)
    }
  }

  return changes
}

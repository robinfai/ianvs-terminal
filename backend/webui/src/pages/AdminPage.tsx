import { useCallback, useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react'
import { useSession } from '../state/SessionContext'
import { Button, EmptyState, Notice, SegmentedMeter, Spinner } from '../components/ui'
import { IconRefresh, IconShield } from '../components/Icons'
import { GatewayEditor, type ProbeResult } from '../features/admin/GatewayEditor'
import { UsersPanel } from '../features/admin/UsersPanel'
import { RecordsPanel } from '../features/admin/RecordsPanel'
import { AuditPanel } from '../features/admin/AuditPanel'
import { adminError, number, usdFromPoints, type Gateway } from '../features/admin/types'

export type AdminTab = 'gateway' | 'users' | 'records' | 'audit'

const TABS: { id: AdminTab; label: string; title: string; subtitle: string }[] = [
  {
    id: 'gateway',
    label: '网关与模型',
    title: 'AI 网关与模型费率',
    subtitle: '管理全局免费配额、上游 Providers 与模型路由费率，保存后对新请求即时生效。',
  },
  {
    id: 'users',
    label: '用户与额度',
    title: '用户与额度管理',
    subtitle: '查看用户每日免费配额与长期钱包余额，配置策略覆盖、滚动限流与人工额度调整。',
  },
  {
    id: 'records',
    label: '使用记录',
    title: '使用记录与账本',
    subtitle: '按 UTC 日期范围汇总请求、扣点、待结算预占与 Token 吞吐，不包含对话正文。',
  },
  {
    id: 'audit',
    label: '管理审计',
    title: '管理审计日志',
    subtitle: '持久记录网关配置、用户策略与长期额度变更，凭据与代理密码永不写入审计。',
  },
]

export function AdminPage({
  activeTab,
  onTabChange,
}: {
  activeTab: AdminTab
  onTabChange: (tab: AdminTab) => void
}) {
  const { client, isAdmin } = useSession()
  const [gateway, setGateway] = useState<Gateway | null>(null)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState('')
  const [recordUser, setRecordUser] = useState('')
  const tabRefs = useRef<Record<string, HTMLButtonElement | null>>({})

  const loadGateway = useCallback(async () => {
    if (!client || !isAdmin) return
    setBusy(true)
    setError('')
    try {
      setGateway(await client.admin<Gateway>('gateway'))
    } catch (e) {
      setError(adminError(e))
    } finally {
      setBusy(false)
    }
  }, [client, isAdmin])

  useEffect(() => {
    void loadGateway()
  }, [loadGateway])

  const stats = useMemo(() => {
    if (!gateway) return null
    const providers = Object.entries(gateway.providers)
    const activeProviders = providers.filter(([, p]) => !p.disabled).length
    const models = Object.values(gateway.models)
    const activeModels = models.filter(
      (m) => !m.disabled && !gateway.providers[m.provider_id]?.disabled,
    ).length
    return {
      activeProviders,
      totalProviders: providers.length,
      providerNames: providers.map(([id]) => id).join(' · ') || '暂无',
      activeModels,
      totalModels: models.length,
      defaultModel: gateway.default_model || '未设置',
      dailyQuota: gateway.daily_quota_points,
      dailyRequests: gateway.daily_requests,
      revision: gateway.revision,
    }
  }, [gateway])

  const handleTabKeyDown = (event: KeyboardEvent<HTMLButtonElement>, index: number) => {
    let nextIndex = -1
    if (event.key === 'ArrowRight') nextIndex = (index + 1) % TABS.length
    else if (event.key === 'ArrowLeft') nextIndex = (index - 1 + TABS.length) % TABS.length
    else if (event.key === 'Home') nextIndex = 0
    else if (event.key === 'End') nextIndex = TABS.length - 1
    if (nextIndex !== -1) {
      event.preventDefault()
      const target = TABS[nextIndex]
      onTabChange(target.id)
      setMessage('')
      tabRefs.current[target.id]?.focus()
    }
  }

  if (!isAdmin || !client) {
    return (
      <EmptyState
        icon={<IconShield size={22} />}
        title="没有管理员权限"
        description="此管理端仅对服务器部署配置中指定的管理员开放。普通账户无法读取或修改网关配置及其他用户额度。"
      />
    )
  }

  const currentMeta = TABS.find((t) => t.id === activeTab) ?? TABS[0]

  return (
    <div className="page">
      <header className="page__header">
        <div className="page-heading">
          <h1 className="page__title">{currentMeta.title}</h1>
          <p className="page__subtitle">{currentMeta.subtitle}</p>
        </div>
        <div className="page__actions">
          {gateway ? <span className="code-chip">v{gateway.revision}</span> : null}
          <Button
            size="sm"
            variant="secondary"
            icon={<IconRefresh size={13} />}
            busy={busy}
            onClick={() => void loadGateway()}
          >
            刷新配置
          </Button>
        </div>
      </header>

      {/* Stripe Hairline KPI Strip on Gateway Overview */}
      {stats && activeTab === 'gateway' ? (
        <section className="ledger-kpi-strip" aria-label="网关实时概览">
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">上游 Providers</span>
            <strong className="ledger-kpi__value">
              {stats.activeProviders} / {stats.totalProviders} 正常
            </strong>
            <span className="ledger-kpi__sub mono">{stats.providerNames}</span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">可用路由模型</span>
            <strong className="ledger-kpi__value">
              {stats.activeModels} / {stats.totalModels}
            </strong>
            <SegmentedMeter
              segments={[
                { value: stats.activeModels, tone: 'primary' },
                { value: Math.max(0, stats.totalModels - stats.activeModels), tone: 'muted' },
              ]}
            />
            <span className="ledger-kpi__sub">默认 {stats.defaultModel}</span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">全局每日免费</span>
            <strong className="ledger-kpi__value">{number(stats.dailyQuota)} 点</strong>
            <span className="ledger-kpi__sub">
              {usdFromPoints(stats.dailyQuota)} / 日 · 限 {number(stats.dailyRequests)} 次
            </span>
          </div>
          <div className="ledger-kpi">
            <span className="ledger-kpi__label">配置版本</span>
            <strong className="ledger-kpi__value">v{stats.revision}</strong>
            <span className="ledger-kpi__sub">AES-256-GCM 加密持久化</span>
          </div>
        </section>
      ) : null}

      {/* Accessible Sub-module Tabs */}
      <div className="admin-tabs" role="tablist" aria-label="AI 网关管理模块">
        {TABS.map((t, index) => {
          const selected = activeTab === t.id
          return (
            <button
              key={t.id}
              ref={(el) => {
                tabRefs.current[t.id] = el
              }}
              id={`admin-tab-${t.id}`}
              type="button"
              role="tab"
              className="admin-tab"
              aria-selected={selected}
              aria-controls={`admin-panel-${t.id}`}
              tabIndex={selected ? 0 : -1}
              onKeyDown={(e) => handleTabKeyDown(e, index)}
              onClick={() => {
                onTabChange(t.id)
                setMessage('')
              }}
            >
              {t.label}
            </button>
          )
        })}
      </div>

      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}

      {message ? (
        <Notice tone="success" role="status">
          {message}
        </Notice>
      ) : null}

      {busy && !gateway ? (
        <div className="empty-state">
          <Spinner label="正在加载管理配置" />
          <p className="secondary" role="status">
            正在加载 AI 网关配置…
          </p>
        </div>
      ) : null}

      {gateway && activeTab === 'gateway' ? (
        <div id="admin-panel-gateway" role="tabpanel" aria-labelledby="admin-tab-gateway">
          <GatewayEditor
            key={gateway.revision}
            initial={gateway}
            busy={busy}
            save={async (g, reason) => {
              setBusy(true)
              setError('')
              setMessage('')
              try {
                const updated = await client.admin<Gateway>('gateway', {
                  method: 'PUT',
                  body: { gateway: g, reason },
                })
                setGateway(updated)
                setMessage(`配置已保存至版本 v${updated.revision}，新请求将立即使用新配置。`)
                return true
              } catch (e) {
                setError(adminError(e))
                return false
              } finally {
                setBusy(false)
              }
            }}
            test={async (id) =>
              client.admin<ProbeResult>(`providers/${encodeURIComponent(id)}/test`, {
                method: 'POST',
              })
            }
          />
        </div>
      ) : null}

      {gateway && activeTab === 'users' ? (
        <div id="admin-panel-users" role="tabpanel" aria-labelledby="admin-tab-users">
          <UsersPanel
            client={client}
            gateway={gateway}
            onPolicySaved={() => void loadGateway()}
            viewRecords={(id) => {
              setRecordUser(id)
              onTabChange('records')
            }}
          />
        </div>
      ) : null}

      {gateway && activeTab === 'records' ? (
        <div id="admin-panel-records" role="tabpanel" aria-labelledby="admin-tab-records">
          <RecordsPanel
            key={recordUser}
            client={client}
            gateway={gateway}
            userID={recordUser}
            onClearUserFilter={() => setRecordUser('')}
          />
        </div>
      ) : null}

      {activeTab === 'audit' ? (
        <div id="admin-panel-audit" role="tabpanel" aria-labelledby="admin-tab-audit">
          <AuditPanel client={client} />
        </div>
      ) : null}
    </div>
  )
}

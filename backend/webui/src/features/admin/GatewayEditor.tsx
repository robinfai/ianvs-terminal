import { useMemo, useState, type FormEvent } from 'react'
import {
  Badge,
  Button,
  Card,
  Dialog,
  EmptyState,
  Notice,
  SelectField,
  Switch,
  TextField,
} from '../../components/ui'
import { IconCpu, IconPlus, IconServer } from '../../components/Icons'
import { modelPresets, presetPrice, priceMultipliers } from './modelPresets'
import {
  number,
  summarizeGatewayDiff,
  usdFromPoints,
  type Gateway,
  type Model,
  type Provider,
} from './types'

export interface ProbeResult {
  ok: boolean
  status: number
  latency_ms: number
  message?: string
}

interface GatewayEditorProps {
  initial: Gateway
  busy: boolean
  save: (g: Gateway, reason: string) => Promise<boolean>
  test: (id: string) => Promise<ProbeResult>
}

export function GatewayEditor({ initial, save, test, busy }: GatewayEditorProps) {
  const [draft, setDraft] = useState<Gateway>(() => structuredClone(initial))
  const [expandedProviders, setExpandedProviders] = useState<Record<string, boolean>>(() => {
    const next: Record<string, boolean> = {}
    for (const [id, p] of Object.entries(initial.providers)) {
      if (!p.has_key) next[id] = true
    }
    return next
  })
  const [editingModelId, setEditingModelId] = useState<string | null>(null)
  const [probes, setProbes] = useState<Record<string, ProbeResult>>({})
  const [testingId, setTestingId] = useState<string | null>(null)
  const [saveReason, setSaveReason] = useState('')
  const [inlineNotice, setInlineNotice] = useState('')

  const [addProviderOpen, setAddProviderOpen] = useState(false)
  const [addModelOpen, setAddModelOpen] = useState(false)
  const [confirmRemove, setConfirmRemove] = useState<{ kind: 'provider' | 'model'; id: string; label: string } | null>(null)

  const changes = useMemo(() => summarizeGatewayDiff(initial, draft), [initial, draft])
  const dirty = changes.length > 0

  const providerEntries = Object.entries(draft.providers)
  const modelEntries = Object.entries(draft.models)

  const modelCountByProvider = useMemo(() => {
    const counts: Record<string, number> = {}
    for (const m of Object.values(draft.models)) {
      counts[m.provider_id] = (counts[m.provider_id] ?? 0) + 1
    }
    return counts
  }, [draft.models])

  const patchProvider = (id: string, patch: Partial<Provider>) => {
    setDraft((prev) => ({
      ...prev,
      providers: {
        ...prev.providers,
        [id]: { ...prev.providers[id], ...patch },
      },
    }))
  }

  const patchModel = (id: string, patch: Partial<Model>) => {
    setDraft((prev) => ({
      ...prev,
      models: {
        ...prev.models,
        [id]: { ...prev.models[id], ...patch },
      },
    }))
  }

  const handleProbe = async (id: string) => {
    setTestingId(id)
    try {
      const result = await test(id)
      setProbes((prev) => ({ ...prev, [id]: result }))
    } catch {
      setProbes((prev) => ({
        ...prev,
        [id]: { ok: false, status: 0, latency_ms: 0, message: '检测失败' },
      }))
    } finally {
      setTestingId(null)
    }
  }

  const handleDiscard = () => {
    setDraft(structuredClone(initial))
    setEditingModelId(null)
    setSaveReason('')
    setInlineNotice('')
  }

  const handleCommit = async (event: FormEvent) => {
    event.preventDefault()
    if (!dirty || saveReason.trim().length < 3 || busy) return
    const ok = await save(draft, saveReason.trim())
    if (ok) {
      setSaveReason('')
      setInlineNotice('')
    }
  }

  const defaultModelDisabled =
    draft.default_model &&
    (draft.models[draft.default_model]?.disabled ||
      draft.providers[draft.models[draft.default_model]?.provider_id]?.disabled)

  return (
    <div className="stack">
      <div className="ledger-gw-grid">
        {/* Left Primary Column: Defaults + Models Pricing Ledger */}
        <div className="stack">
          <Card
            title="全局默认设置"
            subtitle="未单独覆盖的用户自动继承；1 美元模型成本 = 500,000 点，UTC 每日 00:00 重置。"
          >
            <div className="stack">
              <div className="admin-form-grid">
                <SelectField
                  label="默认路由模型"
                  value={draft.default_model}
                  onChange={(e) => setDraft({ ...draft, default_model: e.target.value })}
                >
                  {modelEntries.map(([id, m]) => {
                    const provider = draft.providers[m.provider_id]
                    const inactive = m.disabled || provider?.disabled
                    return (
                      <option key={id} value={id}>
                        {id} · {provider?.name || m.provider_id}
                        {inactive ? '（已停用）' : ''}
                      </option>
                    )
                  })}
                </SelectField>
                <TextField
                  label={`每日免费额度（点 · ${usdFromPoints(draft.daily_quota_points)}）`}
                  type="number"
                  min="0"
                  max="1000000000"
                  step="1"
                  value={draft.daily_quota_points}
                  onChange={(e) =>
                    setDraft({ ...draft, daily_quota_points: Math.max(0, Number(e.target.value) || 0) })
                  }
                />
                <TextField
                  label="每日请求上限（次）"
                  type="number"
                  min="0"
                  max="1000000"
                  step="1"
                  value={draft.daily_requests}
                  onChange={(e) =>
                    setDraft({ ...draft, daily_requests: Math.max(0, Number(e.target.value) || 0) })
                  }
                />
              </div>
              {defaultModelDisabled ? (
                <Notice tone="warning">
                  当前默认模型 <strong>{draft.default_model}</strong> 或其所属 Provider 已停用，未指定模型的请求将被拒绝。
                </Notice>
              ) : null}
            </div>
          </Card>

          <Card
            title="模型路由与费率"
            subtitle="价格单位：美元 / 百万 token；请求结算按发起时的费率快照固化，不回写历史成本。"
            noPadding
            actions={
              <Button
                variant="primary"
                size="sm"
                icon={<IconPlus size={13} />}
                disabled={providerEntries.length === 0}
                onClick={() => setAddModelOpen(true)}
              >
                添加模型
              </Button>
            }
          >
            {modelEntries.length === 0 ? (
              <EmptyState
                icon={<IconCpu size={18} />}
                title="尚未添加任何模型"
                description="请先在右侧配置上游 Provider，再添加具体模型预设。"
              />
            ) : (
              <div className="table-wrapper">
                <table className="data-table">
                  <thead>
                    <tr>
                      <th scope="col">模型 / Provider</th>
                      <th scope="col" className="data-table__num">输入</th>
                      <th scope="col" className="data-table__num">缓存命中</th>
                      <th scope="col" className="data-table__num">输出</th>
                      <th scope="col" className="data-table__num">倍率</th>
                      <th scope="col" className="data-table__num">最大输出</th>
                      <th scope="col" className="data-table__num">状态</th>
                      <th scope="col" className="data-table__num">操作</th>
                    </tr>
                  </thead>
                  <tbody>
                    {modelEntries.map(([id, m]) => {
                      const provider = draft.providers[m.provider_id]
                      const isDefault = draft.default_model === id
                      const mult = priceMultipliers(m.pricing)
                      const providerDisabled = Boolean(provider?.disabled)

                      return (
                        <tr key={id}>
                          <td>
                            <div className="stack-sm">
                              <div className="row">
                                <strong className="mono">{id}</strong>
                                {isDefault ? <Badge tone="info">默认</Badge> : null}
                              </div>
                              <span className="text-xs muted">
                                {provider?.name || m.provider_id}
                                {providerDisabled ? ' · 上游已停用' : ''}
                              </span>
                            </div>
                          </td>
                          <td className="data-table__num mono">
                            ${formatRate(m.pricing.input_nano_usd_per_token / 1000)}
                          </td>
                          <td className="data-table__num mono">
                            ${formatRate(m.pricing.cached_input_nano_usd_per_token / 1000)}
                          </td>
                          <td className="data-table__num mono">
                            ${formatRate(m.pricing.output_nano_usd_per_token / 1000)}
                          </td>
                          <td className="data-table__num mono">
                            {formatMultiplier(mult.model)}×
                          </td>
                          <td className="data-table__num mono">{number(m.max_output_tokens)}</td>
                          <td className="data-table__num">
                            <button
                              type="button"
                              role="switch"
                              aria-checked={!m.disabled}
                              aria-label={`切换 ${id} 启用状态`}
                              className={`inline-switch ${!m.disabled ? 'inline-switch--on' : ''}`}
                              onClick={() => {
                                if (isDefault && !m.disabled) {
                                  setInlineNotice('当前为默认路由模型，请先切换默认模型后再停用。')
                                  return
                                }
                                setInlineNotice('')
                                patchModel(id, { disabled: !m.disabled })
                              }}
                            >
                              <span className="inline-switch__knob" aria-hidden="true" />
                            </button>
                          </td>
                          <td className="data-table__num" style={{ whiteSpace: 'nowrap' }}>
                            <button
                              type="button"
                              className="btn-link"
                              onClick={() => setEditingModelId(id)}
                            >
                              编辑
                            </button>
                            {!isDefault && !m.disabled && !providerDisabled ? (
                              <button
                                type="button"
                                className="btn-link"
                                onClick={() => setDraft({ ...draft, default_model: id })}
                              >
                                设为默认
                              </button>
                            ) : null}
                            <button
                              type="button"
                              className="btn-link btn-link--danger"
                              disabled={isDefault}
                              title={isDefault ? '默认模型无法移除，请先切换默认模型' : '移除模型'}
                              onClick={() => setConfirmRemove({ kind: 'model', id, label: id })}
                            >
                              移除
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

          {inlineNotice ? (
            <Notice tone="warning" role="status">
              {inlineNotice}
            </Notice>
          ) : null}
        </div>

        {/* Right Column: Upstream Providers Rail */}
        <aside className="stack" aria-label="上游 Providers">
          <Card
            title="上游 Providers"
            subtitle="API 密钥与代理密码永不回显"
            actions={
              <Button
                size="sm"
                variant="secondary"
                icon={<IconPlus size={13} />}
                onClick={() => setAddProviderOpen(true)}
              >
                添加
              </Button>
            }
          >
            {providerEntries.length === 0 ? (
              <EmptyState
                icon={<IconServer size={18} />}
                title="暂无 Provider"
                description="添加 DeepSeek 或 OpenAI-compatible 供应商。"
              />
            ) : (
              <div className="provider-list">
                {providerEntries.map(([id, p]) => {
                  const expanded = Boolean(expandedProviders[id])
                  const refCount = modelCountByProvider[id] ?? 0
                  const orig = initial.providers[id]
                  const endpointOrTypeChanged = Boolean(
                    orig && (orig.endpoint !== p.endpoint || orig.type !== p.type),
                  )
                  const proxyIdentityChanged = Boolean(
                    orig &&
                      orig.has_proxy_password &&
                      p.proxy_url &&
                      (orig.proxy_url !== p.proxy_url ||
                        (orig.proxy_username ?? '') !== (p.proxy_username ?? '')),
                  )
                  const probe = probes[id]
                  const isTesting = testingId === id
                  const barPct = probe ? Math.max(12, Math.min(100, Math.round(probe.latency_ms / 5))) : 0

                  return (
                    <article
                      key={id}
                      className={`provider-item ${p.disabled ? 'provider-item--disabled' : ''}`}
                    >
                      <div className="provider-item__top">
                        <div className="row">
                          <strong className="mono">{id}</strong>
                          <span className="text-xs muted">
                            {p.type === 'deepseek' ? 'DeepSeek' : 'OpenAI'}
                          </span>
                        </div>
                        <span
                          className={`status-dot-label ${p.disabled ? 'status-dot-label--warning' : 'status-dot-label--success'}`}
                        >
                          {p.disabled ? '已停用' : '运行中'}
                        </span>
                      </div>

                      <div className="provider-item__meta mono">{p.endpoint || '未设置端点'}</div>
                      <div className="provider-item__meta">
                        {p.api_key ? '待保存新密钥' : p.has_key ? '密钥已设置' : '待设置密钥'} ·{' '}
                        {p.proxy_url ? `代理 ${p.proxy_url}` : '直连上游'} · {refCount} 模型
                      </div>

                      <div className="latency-row">
                        <span className="mono muted">
                          {probe
                            ? probe.message
                              ? probe.message
                              : `/models ${probe.status || 'ERR'} · ${probe.latency_ms} ms`
                            : '/models 未检测'}
                        </span>
                        {probe ? (
                          <span className={`latency-bar ${probe.ok ? '' : 'latency-bar--err'}`}>
                            <i style={{ width: `${barPct}%` }} />
                          </span>
                        ) : (
                          <span style={{ flex: 1 }} />
                        )}
                        <button
                          type="button"
                          className="btn-link"
                          disabled={dirty || busy || Boolean(testingId) || !orig}
                          title={dirty || !orig ? '请先保存修改再检测连通性' : '探测 /models 连通性'}
                          onClick={() => void handleProbe(id)}
                        >
                          {isTesting ? '检测中…' : '检测'}
                        </button>
                        <button
                          type="button"
                          className="btn-link"
                          aria-expanded={expanded}
                          onClick={() =>
                            setExpandedProviders((prev) => ({ ...prev, [id]: !prev[id] }))
                          }
                        >
                          {expanded ? '收起' : '配置'}
                        </button>
                        <button
                          type="button"
                          className="btn-link btn-link--danger"
                          disabled={refCount > 0}
                          title={refCount > 0 ? `仍有 ${refCount} 个模型引用此 Provider` : '移除 Provider'}
                          onClick={() => setConfirmRemove({ kind: 'provider', id, label: p.name || id })}
                        >
                          移除
                        </button>
                      </div>

                      {expanded ? (
                        <div className="provider-editor-box">
                          <TextField
                            label="显示名称"
                            value={p.name}
                            onChange={(e) => patchProvider(id, { name: e.target.value })}
                          />
                          <SelectField
                            label="API 协议"
                            value={p.type}
                            onChange={(e) => patchProvider(id, { type: e.target.value })}
                          >
                            <option value="deepseek">DeepSeek</option>
                            <option value="openai">OpenAI / OpenAI Compatible</option>
                          </SelectField>
                          <TextField
                            label="HTTPS API 基础地址"
                            mono
                            value={p.endpoint}
                            placeholder="https://api.openai.com/v1"
                            onChange={(e) => patchProvider(id, { endpoint: e.target.value })}
                          />
                          <TextField
                            label="API 密钥"
                            type="password"
                            autoComplete="new-password"
                            value={p.api_key ?? ''}
                            placeholder={p.has_key ? '留空保留已加密密钥' : '输入上游 API 密钥'}
                            error={
                              endpointOrTypeChanged && !p.api_key
                                ? '变更端点或协议后需重新填写密钥'
                                : undefined
                            }
                            onChange={(e) => patchProvider(id, { api_key: e.target.value })}
                          />

                          <details className="collapsible-box" open={Boolean(p.proxy_url)}>
                            <summary className="collapsible-box__summary">
                              <span>HTTP / HTTPS 代理</span>
                              <span className="text-xs muted">{p.proxy_url ? '已启用' : '直连'}</span>
                            </summary>
                            <div className="collapsible-box__content">
                              <TextField
                                label="代理地址 (Origin)"
                                mono
                                value={p.proxy_url ?? ''}
                                placeholder="http://proxy.internal:3128"
                                onChange={(e) => patchProvider(id, { proxy_url: e.target.value })}
                              />
                              <TextField
                                label="代理用户名（可选）"
                                autoComplete="off"
                                value={p.proxy_username ?? ''}
                                onChange={(e) => patchProvider(id, { proxy_username: e.target.value })}
                              />
                              <TextField
                                label="代理密码"
                                type="password"
                                autoComplete="new-password"
                                value={p.proxy_password ?? ''}
                                placeholder={p.has_proxy_password ? '留空保留已有密码' : '无认证留空'}
                                error={
                                  proxyIdentityChanged && !p.proxy_password
                                    ? '修改代理地址或用户名时需重填密码'
                                    : undefined
                                }
                                onChange={(e) => patchProvider(id, { proxy_password: e.target.value })}
                              />
                            </div>
                          </details>

                          <Switch
                            checked={p.disabled}
                            danger
                            label="停用此 Provider 的全部模型"
                            onChange={(checked) => patchProvider(id, { disabled: checked })}
                          />
                        </div>
                      ) : null}
                    </article>
                  )
                })}
              </div>
            )}
          </Card>
        </aside>
      </div>

      {/* Bottom Commit Bar */}
      <form
        className={`ledger-commit-bar ${dirty ? 'ledger-commit-bar--dirty' : ''}`}
        onSubmit={(e) => void handleCommit(e)}
      >
        <div className="ledger-commit-bar__info">
          <strong>
            {dirty ? `待保存更改（${changes.length} 项）` : `配置已同步 · 版本 v${initial.revision}`}
          </strong>
          <span className="text-xs muted break-word">
            {dirty
              ? changes.join(' · ')
              : '修改全局默认配额、Provider 或模型状态后，填写审计原因保存即对新请求生效。'}
          </span>
        </div>
        <div className="ledger-commit-bar__actions">
          {dirty ? (
            <Button size="sm" variant="ghost" disabled={busy} onClick={handleDiscard}>
              放弃
            </Button>
          ) : null}
          <label htmlFor="gateway-audit-reason" className="sr-only">
            操作原因（3–500 字）
          </label>
          <input
            id="gateway-audit-reason"
            className="input ledger-commit-bar__reason"
            value={saveReason}
            maxLength={500}
            disabled={!dirty || busy}
            placeholder="填写审计原因（3–500 字，勿填密钥）"
            onChange={(e) => setSaveReason(e.target.value)}
          />
          <Button
            type="submit"
            size="sm"
            variant="primary"
            busy={busy}
            disabled={!dirty || saveReason.trim().length < 3}
          >
            保存并应用
          </Button>
        </div>
      </form>

      {/* Edit Model Dialog */}
      {editingModelId && draft.models[editingModelId] ? (
        <Dialog
          open
          size="md"
          title={`编辑模型 · ${editingModelId}`}
          onClose={() => setEditingModelId(null)}
          footer={
            <Button data-dialog-initial-focus variant="primary" onClick={() => setEditingModelId(null)}>
              完成编辑
            </Button>
          }
        >
          {(() => {
            const id = editingModelId
            const m = draft.models[id]
            const mult = priceMultipliers(m.pricing)
            return (
              <div className="stack">
                <div className="form-grid">
                  <SelectField
                    label="所属 Provider 与模型预设"
                    value={JSON.stringify([m.provider_id, m.model])}
                    onChange={(e) => {
                      const [providerId, modelId] = JSON.parse(e.target.value) as [string, string]
                      const pricing = presetPrice(draft.providers[providerId]?.type, modelId)
                      if (pricing) {
                        patchModel(id, {
                          provider_id: providerId,
                          model: modelId,
                          pricing,
                          disabled: true,
                        })
                      }
                    }}
                  >
                    {!modelPresets.some(
                      (preset) =>
                        preset.provider === draft.providers[m.provider_id]?.type &&
                        preset.id === m.model,
                    ) ? (
                      <option value={JSON.stringify([m.provider_id, m.model])}>
                        {m.model || '未设置模型'}（现有配置）
                      </option>
                    ) : null}
                    {providerEntries.map(([providerId, prov]) => (
                      <optgroup key={providerId} label={prov.name || providerId}>
                        {modelPresets
                          .filter((preset) => preset.provider === prov.type)
                          .map((preset) => (
                            <option key={preset.id} value={JSON.stringify([providerId, preset.id])}>
                              {preset.id} · {prov.name || providerId}
                            </option>
                          ))}
                      </optgroup>
                    ))}
                  </SelectField>
                  <TextField
                    label="最大输出 Token"
                    type="number"
                    min="1"
                    max="32768"
                    step="1"
                    value={m.max_output_tokens}
                    onChange={(e) => patchModel(id, { max_output_tokens: Number(e.target.value) || 1 })}
                  />
                  <TextField
                    label="费率版本标记"
                    value={m.pricing.version ?? ''}
                    placeholder="例如 deepseek-2026-11-02-peak"
                    onChange={(e) =>
                      patchModel(id, {
                        pricing: { ...m.pricing, version: e.target.value },
                      })
                    }
                  />
                  <RateInput
                    label="输入费率（$/1M token）"
                    rateNano={m.pricing.input_nano_usd_per_token}
                    onChange={(val) =>
                      patchModel(id, {
                        pricing: { ...m.pricing, input_nano_usd_per_token: val },
                      })
                    }
                  />
                  <RateInput
                    label="缓存命中（$/1M token）"
                    rateNano={m.pricing.cached_input_nano_usd_per_token}
                    onChange={(val) =>
                      patchModel(id, {
                        pricing: { ...m.pricing, cached_input_nano_usd_per_token: val },
                      })
                    }
                  />
                  <RateInput
                    label="输出费率（$/1M token）"
                    rateNano={m.pricing.output_nano_usd_per_token}
                    onChange={(val) =>
                      patchModel(id, {
                        pricing: { ...m.pricing, output_nano_usd_per_token: val },
                      })
                    }
                  />
                </div>
                <div className="preset-preview">
                  <div className="row-between">
                    <strong>计费倍率</strong>
                    <span className="text-xs secondary mono">
                      模型 {formatMultiplier(mult.model)}× · 输出{' '}
                      {mult.output != null ? `${formatMultiplier(mult.output)}×` : '—'} · 缓存{' '}
                      {mult.cached != null ? `${formatMultiplier(mult.cached)}×` : '—'}
                    </span>
                  </div>
                </div>
                <Switch
                  checked={!m.disabled}
                  label={m.disabled ? '当前已停用（点击启用模型）' : '模型已启用'}
                  hint="切换预设后会自动停用，确认计费与上游可用后再开启。"
                  onChange={(enabled) => patchModel(id, { disabled: !enabled })}
                />
              </div>
            )
          })()}
        </Dialog>
      ) : null}

      {/* Add Provider Dialog */}
      <AddProviderDialog
        open={addProviderOpen}
        existingIds={Object.keys(draft.providers)}
        onClose={() => setAddProviderOpen(false)}
        onAdd={(id, prov) => {
          setDraft((prev) => ({
            ...prev,
            providers: { ...prev.providers, [id]: prov },
          }))
          setExpandedProviders((prev) => ({ ...prev, [id]: true }))
          setAddProviderOpen(false)
        }}
      />

      {/* Add Model Dialog */}
      <AddModelDialog
        open={addModelOpen}
        providers={draft.providers}
        existingModelIds={Object.keys(draft.models)}
        onClose={() => setAddModelOpen(false)}
        onAdd={(modelId, mod) => {
          setDraft((prev) => ({
            ...prev,
            models: { ...prev.models, [modelId]: mod },
          }))
          setEditingModelId(modelId)
          setAddModelOpen(false)
        }}
      />

      {/* Confirm Remove Dialog */}
      <Dialog
        open={Boolean(confirmRemove)}
        size="sm"
        title={confirmRemove?.kind === 'provider' ? '移除 Provider？' : '移除模型？'}
        onClose={() => setConfirmRemove(null)}
        footer={
          <>
            <Button data-dialog-initial-focus onClick={() => setConfirmRemove(null)}>
              取消
            </Button>
            <Button
              variant="danger"
              onClick={() => {
                if (!confirmRemove) return
                if (confirmRemove.kind === 'provider') {
                  setDraft((prev) => {
                    const providers = { ...prev.providers }
                    delete providers[confirmRemove.id]
                    return { ...prev, providers }
                  })
                } else {
                  setDraft((prev) => {
                    const models = { ...prev.models }
                    delete models[confirmRemove.id]
                    return { ...prev, models }
                  })
                  if (editingModelId === confirmRemove.id) setEditingModelId(null)
                }
                setConfirmRemove(null)
              }}
            >
              确认移除
            </Button>
          </>
        }
      >
        <p>
          确定从草稿中移除{' '}
          <strong>
            {confirmRemove?.label} ({confirmRemove?.id})
          </strong>
          ？此变更将在底部点击「保存并应用」后提交到服务器。
        </p>
      </Dialog>
    </div>
  )
}

function formatRate(usdPerMillion: number): string {
  return Number(usdPerMillion.toFixed(4)).toString()
}

function formatMultiplier(value: number): string {
  return Number(value.toFixed(3)).toString()
}

function RateInput({
  label,
  rateNano,
  onChange,
}: {
  label: string
  rateNano: number
  onChange: (nano: number) => void
}) {
  return (
    <TextField
      label={label}
      type="number"
      step="0.001"
      min="0"
      value={rateNano / 1000}
      onChange={(e) => onChange(Math.max(0, Math.round((Number(e.target.value) || 0) * 1000)))}
    />
  )
}

function AddProviderDialog({
  open,
  existingIds,
  onClose,
  onAdd,
}: {
  open: boolean
  existingIds: string[]
  onClose: () => void
  onAdd: (id: string, provider: Provider) => void
}) {
  const [id, setId] = useState('')
  const [name, setName] = useState('')
  const [type, setType] = useState<'deepseek' | 'openai'>('openai')
  const [endpoint, setEndpoint] = useState('https://api.openai.com/v1')
  const [apiKey, setApiKey] = useState('')
  const [error, setError] = useState('')

  const handleTypeChange = (nextType: 'deepseek' | 'openai') => {
    setType(nextType)
    if (nextType === 'deepseek' && endpoint === 'https://api.openai.com/v1') {
      setEndpoint('https://api.deepseek.com')
    } else if (nextType === 'openai' && endpoint === 'https://api.deepseek.com') {
      setEndpoint('https://api.openai.com/v1')
    }
  }

  const handleSubmit = (event: FormEvent) => {
    event.preventDefault()
    const cleanId = id.trim()
    if (!/^[a-zA-Z0-9][a-zA-Z0-9._-]{0,63}$/.test(cleanId)) {
      setError('Provider ID 仅支持字母、数字开头及 . _ -（最多 64 字符）。')
      return
    }
    if (existingIds.includes(cleanId)) {
      setError(`Provider ID "${cleanId}" 已存在。`)
      return
    }
    if (!endpoint.trim().startsWith('https://')) {
      setError('API 基础地址必须使用 https:// 协议。')
      return
    }
    onAdd(cleanId, {
      name: name.trim() || cleanId,
      type,
      endpoint: endpoint.trim(),
      api_key: apiKey.trim(),
      has_key: Boolean(apiKey.trim()),
      disabled: false,
    })
    setId('')
    setName('')
    setApiKey('')
    setError('')
  }

  return (
    <Dialog
      open={open}
      size="md"
      title="添加上游 Provider"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>取消</Button>
          <Button type="submit" form="add-provider-form" variant="primary">
            添加到草稿
          </Button>
        </>
      }
    >
      <form id="add-provider-form" className="stack" onSubmit={handleSubmit}>
        <div className="form-grid">
          <TextField
            label="Provider ID"
            required
            mono
            value={id}
            placeholder="例如 openai-prod"
            onChange={(e) => {
              setId(e.target.value)
              setError('')
            }}
          />
          <TextField
            label="显示名称"
            value={name}
            placeholder="例如 OpenAI Official"
            onChange={(e) => setName(e.target.value)}
          />
          <SelectField
            label="API 协议"
            value={type}
            onChange={(e) => handleTypeChange(e.target.value as 'deepseek' | 'openai')}
          >
            <option value="openai">OpenAI / OpenAI Compatible</option>
            <option value="deepseek">DeepSeek</option>
          </SelectField>
          <TextField
            label="HTTPS API 基础地址"
            required
            mono
            value={endpoint}
            onChange={(e) => setEndpoint(e.target.value)}
          />
        </div>
        <TextField
          label="API 密钥"
          type="password"
          autoComplete="new-password"
          value={apiKey}
          placeholder="sk-..."
          hint="保存时 AES-256-GCM 加密持久化，永不回显。"
          onChange={(e) => setApiKey(e.target.value)}
        />
        {error ? (
          <Notice tone="error" role="alert">
            {error}
          </Notice>
        ) : null}
      </form>
    </Dialog>
  )
}

function AddModelDialog({
  open,
  providers,
  existingModelIds,
  onClose,
  onAdd,
}: {
  open: boolean
  providers: Record<string, Provider>
  existingModelIds: string[]
  onClose: () => void
  onAdd: (id: string, model: Model) => void
}) {
  const [selection, setSelection] = useState('')
  const [maxTokens, setMaxTokens] = useState(4096)
  const [error, setError] = useState('')

  const parsed = useMemo(() => {
    if (!selection) return null
    const [providerId, modelId] = JSON.parse(selection) as [string, string]
    const provider = providers[providerId]
    const pricing = presetPrice(provider?.type ?? '', modelId)
    return pricing ? { providerId, modelId, provider, pricing } : null
  }, [selection, providers])

  const handleSubmit = (event: FormEvent) => {
    event.preventDefault()
    if (!parsed || existingModelIds.includes(parsed.modelId)) {
      setError('请选择一个尚未添加的供应商及具体模型。')
      return
    }
    onAdd(parsed.modelId, {
      provider_id: parsed.providerId,
      model: parsed.modelId,
      disabled: true,
      max_output_tokens: Math.max(1, Math.min(32768, maxTokens || 4096)),
      pricing: parsed.pricing,
    })
    setSelection('')
    setMaxTokens(4096)
    setError('')
  }

  return (
    <Dialog
      open={open}
      size="md"
      title="添加模型预设"
      onClose={onClose}
      footer={
        <>
          <Button onClick={onClose}>取消</Button>
          <Button type="submit" form="add-model-form" variant="primary" disabled={!parsed}>
            添加到草稿（默认停用）
          </Button>
        </>
      }
    >
      <form id="add-model-form" className="stack" onSubmit={handleSubmit}>
        <SelectField
          label="选择 Provider 与具体模型"
          value={selection}
          onChange={(e) => {
            setSelection(e.target.value)
            setError('')
          }}
        >
          <option value="">请选择具体模型…</option>
          {Object.entries(providers).map(([providerId, prov]) => (
            <optgroup key={providerId} label={`${prov.name || providerId} (${prov.type})`}>
              {modelPresets
                .filter((preset) => preset.provider === prov.type)
                .map((preset) => (
                  <option
                    key={preset.id}
                    value={JSON.stringify([providerId, preset.id])}
                    disabled={existingModelIds.includes(preset.id)}
                  >
                    {preset.id}
                    {existingModelIds.includes(preset.id) ? '（已添加）' : ''}
                  </option>
                ))}
            </optgroup>
          ))}
        </SelectField>

        <TextField
          label="最大输出 Token 上限"
          type="number"
          min="1"
          max="32768"
          value={maxTokens}
          onChange={(e) => setMaxTokens(Number(e.target.value) || 4096)}
        />

        {parsed ? (
          <div className="preset-preview">
            <div className="row-between">
              <strong>预设费率（$/1M token）</strong>
              <span className="code-chip">{parsed.pricing.version}</span>
            </div>
            <span className="mono text-xs">
              输入 ${parsed.pricing.input_nano_usd_per_token / 1000} · 缓存 $
              {parsed.pricing.cached_input_nano_usd_per_token / 1000} · 输出 $
              {parsed.pricing.output_nano_usd_per_token / 1000}
            </span>
          </div>
        ) : null}

        {error ? (
          <Notice tone="error" role="alert">
            {error}
          </Notice>
        ) : null}
      </form>
    </Dialog>
  )
}

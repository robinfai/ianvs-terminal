import test from 'node:test'
import assert from 'node:assert/strict'
import {
  points,
  shortId,
  summarizeGatewayDiff,
  usdFromNano,
  type Gateway,
} from '../src/features/admin/types.ts'

const baseGateway: Gateway = {
  revision: 3,
  default_model: 'deepseek-flash',
  daily_quota_points: 500000,
  daily_requests: 100,
  providers: {
    deepseek: {
      name: 'DeepSeek Official',
      type: 'deepseek',
      endpoint: 'https://api.deepseek.com',
      has_key: true,
      disabled: false,
    },
  },
  models: {
    'deepseek-flash': {
      provider_id: 'deepseek',
      model: 'deepseek-flash',
      disabled: false,
      max_output_tokens: 4096,
      pricing: {
        version: 'deepseek-2026-11-02-peak',
        input_nano_usd_per_token: 300,
        cached_input_nano_usd_per_token: 6,
        output_nano_usd_per_token: 1200,
      },
    },
  },
  users: {},
}

test('summarizeGatewayDiff detects default, provider, and model changes cleanly', () => {
  assert.deepEqual(summarizeGatewayDiff(baseGateway, structuredClone(baseGateway)), [])

  const next = structuredClone(baseGateway)
  next.daily_quota_points = 750000
  next.providers.openai = {
    name: 'OpenAI',
    type: 'openai',
    endpoint: 'https://api.openai.com/v1',
    has_key: true,
    disabled: false,
  }
  next.models['deepseek-flash'].disabled = true

  const diff = summarizeGatewayDiff(baseGateway, next)
  assert.equal(diff.length, 3)
  assert.ok(diff.some((d) => d.includes('默认每日免费额度')))
  assert.ok(diff.some((d) => d.includes('新增 Provider：openai')))
  assert.ok(diff.some((d) => d.includes('更新模型配置：deepseek-flash')))
})

test('formatting helpers render points, USD, and compact IDs deterministically', () => {
  assert.equal(points(2000), '1')
  assert.equal(points(1000000000), '500,000')
  assert.equal(usdFromNano(1000000000), '$1.00')
  assert.equal(usdFromNano(2500000), '$0.0025')
  assert.equal(shortId('gateway'), 'gateway')
  assert.equal(shortId('12345678-1234-1234-1234-123456789012'), '12345678…9012')
})

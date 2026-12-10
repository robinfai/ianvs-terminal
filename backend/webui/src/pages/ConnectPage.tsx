import { useEffect, useState, type FormEvent } from 'react'
import { ApiError, DataApiClient } from '../api/client'
import { useSession } from '../state/SessionContext'
import { Button, Dialog, Notice, Spinner, TextField } from '../components/ui'
import { AppleSignIn } from '../components/AppleSignIn'
import type { AppleWebConfig, Mode } from '../types'

export function ConnectPage() {
  const session = useSession()
  const [mode, setMode] = useState<Mode | 'detecting' | 'error'>('detecting')
  const [error, setError] = useState<string | null>(null)
  const [appleWeb, setAppleWeb] = useState<AppleWebConfig | null>(null)
  const [googleClientId, setGoogleClientId] = useState('')
  const [allowRegistration, setAllowRegistration] = useState(false)
  const [passwordAuthEnabled, setPasswordAuthEnabled] = useState(false)

  const detect = async () => {
    setMode('detecting')
    setError(null)
    try {
      const health = await new DataApiClient({ baseUrl: session.baseUrl }).health()
      setMode(health.mode)
      setAppleWeb(health.apple_web ?? null)
      setGoogleClientId(health.google_web_client_id ?? '')
      setAllowRegistration(health.allow_registration !== false)
      setPasswordAuthEnabled(health.password_auth_enabled === true)
    } catch (err) {
      if (err instanceof ApiError && (err.status === 401 || err.status === 403)) setMode('local')
      else {
        setMode('error')
        setError('暂时无法连接此服务。请确认服务已启动，然后重试。')
      }
    }
  }

  useEffect(() => {
    void detect()
  }, [session.baseUrl])

  const hasOAuth = Boolean(appleWeb || googleClientId)

  return (
    <main className="connect" id="main-content" tabIndex={-1}>
      <div className="login-split">
        <div className="login-editorial">
          <h1 id="login-title">登录 Ianvs</h1>
          <p className="login-editorial__lead">
            管理 SSH 配置、同步文档、登录会话与 AI 网关策略。账号认证与数据主密钥严格分离，敏感凭据仅在浏览器按需加解密。
          </p>
          <div className="login-facts">
            <div className="login-facts__row">
              <span>服务模式</span>
              <strong>{mode === 'remote' ? '远程多用户服务' : mode === 'local' ? '本地 Sidecar' : '检测中…'}</strong>
            </div>
            <div className="login-facts__row">
              <span>敏感凭据加密</span>
              <strong>浏览器端 AES-256-GCM 按需解锁</strong>
            </div>
            <div className="login-facts__row">
              <span>管理权限</span>
              <strong>由服务端部署配置指定</strong>
            </div>
          </div>
        </div>

        <section className="terminal-login" aria-labelledby="login-title">
          <header className="terminal-login__bar">
            <strong>连接工作空间</strong>
            <span className={`status-dot-label ${mode === 'remote' ? 'status-dot-label--success' : mode === 'local' ? 'status-dot-label--info' : ''}`}>
              {mode === 'remote' ? '远程服务' : mode === 'local' ? '本地服务' : '连接检查'}
            </span>
          </header>
          <div className="terminal-login__body">
            {mode === 'detecting' ? (
              <div className="row">
                <Spinner label="正在连接服务" />
                <span className="secondary">正在检查服务…</span>
              </div>
            ) : null}

            {mode === 'remote' && hasOAuth ? (
              <AppleSignIn config={appleWeb} googleClientId={googleClientId} allowRegistration={allowRegistration} />
            ) : null}

            {mode === 'remote' && hasOAuth && passwordAuthEnabled ? (
              <div className="auth-divider">或使用账号密码登录</div>
            ) : null}

            {mode === 'remote' && passwordAuthEnabled ? (
              <PasswordAuthForm allowRegistration={allowRegistration} />
            ) : null}

            {mode === 'remote' && !hasOAuth && !passwordAuthEnabled ? (
              <Notice tone="error">此服务尚未配置 Apple 或 Google 登录。</Notice>
            ) : null}

            {mode === 'local' ? <LocalForm /> : null}

            {mode === 'error' ? (
              <div className="stack">
                <Notice tone="error" role="alert">
                  {error}
                </Notice>
                <Button onClick={() => void detect()}>重新连接</Button>
              </div>
            ) : null}

            <footer className="terminal-login__footer break-word">
              {new URL(session.baseUrl).hostname === 'api.terminal.ianvs.work'
                ? 'Trail 同步服务 · 登录不索取主密钥'
                : `${session.baseUrl} · 登录不索取主密钥`}
            </footer>
          </div>
        </section>
      </div>
    </main>
  )
}

function PasswordAuthForm({ allowRegistration }: { allowRegistration: boolean }) {
  const session = useSession()
  const [tab, setTab] = useState<'login' | 'register'>('login')
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [capacityOpen, setCapacityOpen] = useState(false)

  const executeAuth = async (replaceOldest = false) => {
    if (busy) return
    setBusy(true)
    setError(null)
    const api = new DataApiClient({ baseUrl: session.baseUrl })
    let operationId: string | undefined
    try {
      const prepared =
        tab === 'register'
          ? await api.beginRegister(username.trim(), password)
          : await api.beginLogin(username.trim(), password, replaceOldest)
      operationId = prepared.operation_id
      const result =
        tab === 'register'
          ? await api.completeRegister(operationId, 'Web 控制台')
          : await api.completeLogin(operationId, 'Web 控制台')
      await session.signIn(result.token, result.expires_at)
      setPassword('')
      setCapacityOpen(false)
    } catch (err) {
      if (err instanceof ApiError && err.code === 'auth_session_capacity') {
        setCapacityOpen(true)
        setError('该账户的有效登录会话已达 8 个上限。')
      } else if (err instanceof ApiError && err.status === 401) {
        setError('用户名或密码不正确。')
      } else if (err instanceof ApiError && err.code === 'username_taken') {
        setError('该用户名已被注册。')
      } else {
        setError(err instanceof ApiError ? err.message : '认证未完成，请检查网络后重试。')
      }
      if (operationId) {
        try {
          await api.cancelOperation(operationId)
        } catch {
          // Best-effort cleanup of abandoned auth operation.
        }
      }
    } finally {
      setBusy(false)
    }
  }

  const handleSubmit = (event: FormEvent) => {
    event.preventDefault()
    if (!username.trim() || !password) {
      setError('请输入用户名和密码。')
      return
    }
    void executeAuth(false)
  }

  return (
    <div className="stack">
      {allowRegistration ? (
        <div className="segmented" role="tablist" aria-label="账号认证方式">
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'login'}
            onClick={() => {
              setTab('login')
              setError(null)
            }}
          >
            登录
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'register'}
            onClick={() => {
              setTab('register')
              setError(null)
            }}
          >
            注册账户
          </button>
        </div>
      ) : null}

      <form className="terminal-form" onSubmit={handleSubmit}>
        <TextField
          label="用户名"
          value={username}
          onChange={(e) => setUsername(e.target.value)}
          autoComplete="username"
          required
          disabled={busy}
          placeholder="输入用户名"
        />
        <TextField
          label="密码"
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          autoComplete={tab === 'register' ? 'new-password' : 'current-password'}
          required
          disabled={busy}
          placeholder="输入密码"
        />
        {error ? (
          <Notice tone="error" role="alert">
            {error}
          </Notice>
        ) : null}
        <Button type="submit" variant="primary" busy={busy}>
          {tab === 'register' ? '创建账户并登录' : '登录账户'}
        </Button>
      </form>

      <Dialog
        open={capacityOpen}
        size="sm"
        title="登录名额已满"
        onClose={() => {
          if (!busy) setCapacityOpen(false)
        }}
        footer={
          <>
            <Button data-dialog-initial-focus onClick={() => setCapacityOpen(false)} disabled={busy}>
              取消
            </Button>
            <Button variant="primary" busy={busy} onClick={() => void executeAuth(true)}>
              退出最早会话并登录
            </Button>
          </>
        }
      >
        <p>当前账号已达到 8 个并发登录会话上限。继续登录将自动撤销最早创建的一个旧会话。</p>
      </Dialog>
    </div>
  )
}

function LocalForm() {
  const session = useSession()
  const [token, setToken] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError(null)
    try {
      await session.signIn(token.trim())
    } catch {
      setError('无法验证本地访问令牌，请确认令牌属于当前正在运行的本地服务。')
    } finally {
      setBusy(false)
    }
  }
  return (
    <form className="terminal-form" onSubmit={submit}>
      <p className="secondary text-sm">当前为本地 sidecar，使用启动期签发的本地访问令牌连接。</p>
      <TextField
        label="本地访问令牌"
        type="password"
        value={token}
        onChange={(e) => setToken(e.target.value)}
        required
        autoComplete="off"
        hint="43 字符访问令牌；这不是数据加密密钥。"
      />
      {error ? (
        <Notice tone="error" role="alert">
          {error}
        </Notice>
      ) : null}
      <Button type="submit" variant="primary" busy={busy}>
        连接本地服务
      </Button>
    </form>
  )
}

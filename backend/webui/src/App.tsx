import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react'
import { useSession } from './state/SessionContext'
import { ThemeSelect } from './state/ThemeContext'
import { Button, Dialog, Notice, Spinner } from './components/ui'
import {
  IconActivity,
  IconClipboard,
  IconCpu,
  IconHome,
  IconLogOut,
  IconShield,
  IconSync,
  IconTerminal,
  IconUsers,
} from './components/Icons'
import { ConnectPage } from './pages/ConnectPage'
import { ProfilesPage } from './pages/ProfilesPage'
import { SettingsPage } from './pages/SettingsPage'
import { OverviewPage } from './pages/OverviewPage'
import { SyncPage } from './pages/SyncPage'
import { AdminPage, type AdminTab } from './pages/AdminPage'

type View = 'overview' | 'profiles' | 'sync' | 'settings' | 'admin'

interface RouteState {
  view: View
  adminTab: AdminTab
}

const ADMIN_TABS: AdminTab[] = ['gateway', 'users', 'records', 'audit']

const WORKSPACE_NAV: { view: Exclude<View, 'admin'>; label: string; icon: ReactNode }[] = [
  { view: 'overview', label: '总览', icon: <IconHome size={15} /> },
  { view: 'profiles', label: 'SSH 配置', icon: <IconTerminal size={15} /> },
  { view: 'sync', label: '同步与换机', icon: <IconSync size={15} /> },
  { view: 'settings', label: '安全与会话', icon: <IconShield size={15} /> },
]

const ADMIN_NAV: { tab: AdminTab; label: string; icon: ReactNode }[] = [
  { tab: 'gateway', label: '网关与模型', icon: <IconCpu size={15} /> },
  { tab: 'users', label: '用户与额度', icon: <IconUsers size={15} /> },
  { tab: 'records', label: '使用记录', icon: <IconActivity size={15} /> },
  { tab: 'audit', label: '管理审计', icon: <IconClipboard size={15} /> },
]

function parseHash(locationHash = window.location.hash): RouteState {
  const clean = locationHash.replace(/^#\/?/, '')
  if (clean === 'admin') return { view: 'admin', adminTab: 'gateway' }
  if (clean.startsWith('admin/')) {
    const sub = clean.slice('admin/'.length) as AdminTab
    if (ADMIN_TABS.includes(sub)) return { view: 'admin', adminTab: sub }
    return { view: 'admin', adminTab: 'gateway' }
  }
  if (WORKSPACE_NAV.some((item) => item.view === clean)) {
    return { view: clean as Exclude<View, 'admin'>, adminTab: 'gateway' }
  }
  return { view: 'overview', adminTab: 'gateway' }
}

export function App() {
  const session = useSession()
  const [route, setRoute] = useState<RouteState>(() => parseHash())
  const [signOutOpen, setSignOutOpen] = useState(false)
  const [signOutBusy, setSignOutBusy] = useState(false)
  const [signOutError, setSignOutError] = useState<string | null>(null)

  useEffect(() => {
    const onHashChange = (event: HashChangeEvent) => {
      const hash = new URL(event.newURL).hash
      if (hash !== '#main-content') setRoute(parseHash(hash))
      requestAnimationFrame(() => {
        document.getElementById('main-content')?.focus({ preventScroll: true })
        window.scrollTo({ top: 0 })
      })
    }
    const skipLink = document.querySelector<HTMLAnchorElement>('a[href="#main-content"]')
    const skipToContent = (event: MouseEvent) => {
      event.preventDefault()
      document.getElementById('main-content')?.focus()
    }
    skipLink?.addEventListener('click', skipToContent)
    window.addEventListener('hashchange', onHashChange)
    return () => {
      window.removeEventListener('hashchange', onHashChange)
      skipLink?.removeEventListener('click', skipToContent)
    }
  }, [])

  const wasSignedIn = useRef(Boolean(session.user))
  const restoringInitialSession = useRef(session.restoring)
  useEffect(() => {
    if (session.user && !wasSignedIn.current && !restoringInitialSession.current) {
      const target = session.isAdmin ? '#/admin/gateway' : '#/overview'
      window.location.hash = target
      setRoute(parseHash(target))
    }
    wasSignedIn.current = Boolean(session.user)
    if (!session.restoring) restoringInitialSession.current = false
  }, [session.user, session.isAdmin, session.restoring])

  const selectAdminTab = useCallback((tab: AdminTab) => {
    const nextHash = `#/admin/${tab}`
    if (window.location.hash !== nextHash) {
      window.location.hash = nextHash
    }
    setRoute({ view: 'admin', adminTab: tab })
  }, [])

  const closeSignOut = useCallback(() => {
    if (!signOutBusy) setSignOutOpen(false)
  }, [signOutBusy])

  const handleSignOut = useCallback(async () => {
    if (signOutBusy) return
    setSignOutBusy(true)
    setSignOutError(null)
    try {
      if (session.client && session.mode === 'remote') await session.client.logout()
      session.signOut()
      setSignOutOpen(false)
    } catch {
      setSignOutError('服务端退出未确认，当前会话已保留。请重试；本次不会仅清除浏览器凭证。')
    } finally {
      setSignOutBusy(false)
    }
  }, [session, signOutBusy])

  if (session.restoring || !session.client || !session.mode || !session.user) {
    return (
      <>
        <header className="public-header">
          <span className="public-header__brand">
            <IconTerminal size={17} />
            Trail <span>Ianvs Console</span>
          </span>
          <ThemeSelect />
        </header>
        {session.restoring ? (
          <main className="connect" id="main-content" tabIndex={-1}>
            <div className="row">
              <Spinner label="正在恢复会话" />
              <span className="secondary">正在验证已保存的会话…</span>
            </div>
          </main>
        ) : (
          <ConnectPage />
        )}
      </>
    )
  }

  const crumbPath =
    route.view === 'admin'
      ? `trail / admin / ${route.adminTab}`
      : `trail / workspace / ${route.view}`

  return (
    <div className="app-shell">
      <aside className="sidebar" aria-label="控制台导航">
        <a
          className="brand"
          href={session.isAdmin ? '#/admin/gateway' : '#/overview'}
          aria-label="Trail 控制台首页"
        >
          <span className="brand__left">
            <IconTerminal size={16} />
            <span className="brand__name">Trail</span>
          </span>
          <span className="brand__role">{session.isAdmin ? 'Admin' : 'User'}</span>
        </a>

        <nav className="nav" aria-label="主导航">
          {session.isAdmin ? (
            <div className="nav-group">
              <span className="nav-group__label">AI 网关管理</span>
              {ADMIN_NAV.map((item) => (
                <a
                  key={item.tab}
                  className="nav__link"
                  href={`#/admin/${item.tab}`}
                  aria-current={route.view === 'admin' && route.adminTab === item.tab ? 'page' : undefined}
                >
                  {item.icon}
                  <span>{item.label}</span>
                </a>
              ))}
            </div>
          ) : null}

          <div className="nav-group">
            <span className="nav-group__label">个人工作空间</span>
            {WORKSPACE_NAV.map((item) => (
              <a
                key={item.view}
                className="nav__link"
                href={`#/${item.view}`}
                aria-current={route.view === item.view ? 'page' : undefined}
              >
                {item.icon}
                <span>{item.label}</span>
              </a>
            ))}
          </div>
        </nav>

        <div className="sidebar__footer">
          <span className="sidebar__user">@{session.user.username}</span>
          <span className="sidebar__endpoint break-word">
            {session.mode === 'local' ? 'local sidecar' : session.baseUrl}
          </span>
          <span>登录身份与数据密钥分离。</span>
        </div>
      </aside>

      <div className="workspace">
        <header className="topbar">
          <span className="topbar__crumb" aria-hidden="true">
            {crumbPath}
          </span>
          <div className="topbar__meta">
            <span className={`status-dot-label ${session.isAdmin ? 'status-dot-label--success' : 'status-dot-label--info'}`}>
              {session.isAdmin ? '管理员会话' : session.mode === 'local' ? '本地连接' : '远程会话'}
            </span>
            <span className={`status-dot-label ${session.key ? 'status-dot-label--success' : ''}`}>
              {session.key ? '密钥已暂存' : '凭据按需解锁'}
            </span>
            <ThemeSelect />
            <Button
              variant="ghost"
              size="sm"
              icon={<IconLogOut size={14} />}
              onClick={() => {
                setSignOutError(null)
                setSignOutOpen(true)
              }}
            >
              {session.mode === 'local' ? '断开连接' : '退出登录'}
            </Button>
          </div>
        </header>

        <main className="main" id="main-content" tabIndex={-1}>
          {route.view === 'overview' ? <OverviewPage /> : null}
          {route.view === 'profiles' ? <ProfilesPage /> : null}
          {route.view === 'sync' ? <SyncPage /> : null}
          {route.view === 'settings' ? <SettingsPage /> : null}
          {route.view === 'admin' ? <AdminPage activeTab={route.adminTab} onTabChange={selectAdminTab} /> : null}
        </main>
      </div>

      <Dialog
        open={signOutOpen}
        size="sm"
        title={session.mode === 'local' ? '断开本地服务连接？' : '退出当前会话？'}
        onClose={closeSignOut}
        footer={
          <>
            <Button data-dialog-initial-focus onClick={closeSignOut} disabled={signOutBusy}>
              取消
            </Button>
            <Button variant="danger" onClick={handleSignOut} busy={signOutBusy}>
              {signOutError ? '重试退出' : session.mode === 'local' ? '确认断开连接' : '确认退出登录'}
            </Button>
          </>
        }
      >
        <p>
          {session.mode === 'local'
            ? '断开会清除此浏览器的连接凭证和内存密钥，不会关闭本地服务或撤销其访问令牌。'
            : '退出会在服务端撤销当前会话，并清除此浏览器的登录凭证与内存密钥。其他会话不受影响。'}
        </p>
        <p className="secondary">已保存的配置不会删除。再次使用时需要重新连接或登录。</p>
        {signOutError ? (
          <Notice tone="error" role="alert">
            {signOutError}
          </Notice>
        ) : null}
      </Dialog>
    </div>
  )
}

import { ServerSnapshot } from '../components/ServerSnapshot'
import { useSession } from '../state/SessionContext'

export function OverviewPage() {
  const session = useSession()
  return (
    <div className="page">
      <header className="page__header">
        <div className="page-heading">
          <h1 className="page__title">配置有序，连接安心</h1>
          <p className="page__subtitle">
            查看服务器保存的配置元信息，在可信客户端继续你的工作。登录密码不能恢复主密钥。
          </p>
        </div>
        <div className="page__actions">
          <a className="button button--primary button--sm" href="#/profiles">
            管理 SSH 配置
          </a>
          <a className="button button--secondary button--sm" href="#/sync">
            换机与恢复指引
          </a>
        </div>
      </header>

      <section className="ledger-kpi-strip ledger-kpi-strip--three" aria-label="账户与安全概览">
        <div className="ledger-kpi">
          <span className="ledger-kpi__label">账户访问</span>
          <strong className="ledger-kpi__value">@{session.user?.username}</strong>
          <span className="ledger-kpi__sub">
            {session.mode === 'local' ? '本地服务连接' : '远程账户会话'}
          </span>
        </div>
        <div className="ledger-kpi">
          <span className="ledger-kpi__label">敏感凭据密钥</span>
          <strong className="ledger-kpi__value">{session.key ? '已暂存内存' : '按需解锁'}</strong>
          <span className="ledger-kpi__sub">
            {session.key ? '实际解密时校验；刷新或退出后清除' : 'SSH 密码与私钥由客户端加密，普通字段明文可见'}
          </span>
        </div>
        <div className="ledger-kpi">
          <span className="ledger-kpi__label">当前服务端点</span>
          <strong className="ledger-kpi__value mono" style={{ fontSize: '0.92rem' }}>
            {session.baseUrl}
          </strong>
          <span className="ledger-kpi__sub">固定连接当前站点；录制与布局不在本轮同步范围</span>
        </div>
      </section>

      <ServerSnapshot />
    </div>
  )
}

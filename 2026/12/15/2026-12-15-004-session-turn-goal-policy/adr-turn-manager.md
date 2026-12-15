# ADR 草稿 · 由 Session Turn Manager 统一轮次生命周期

- Status 为 proposed，待人工评审后纳入 ADR 索引
- Date 为 2026-12-16

## Context

同步与流式入口分别维护准备流程。旧实现用 Scope 判断是否跳过目标解析，用递归深度判断是否跳过历史。Scope 只表达目标视图，不证明上层正在持有租约。

## Options considered

共享 Begin 和 Close 会把资源释放责任留给两个入口。独立 Agent 包装器会改变装配与 CLI 获取手动压缩器的方式。选择在 Dispatcher 内通过 Within 回调统一准备和清理。

## Decision

Dispatcher 保留公开 API 和路由。internal/sessionturn 在顶层获取会话租约，依次完成解析、提交、目标绑定、历史准备和执行。嵌套只复用同一 Manager 的活跃绑定。父轮次关闭入口后等待已加入的子调用。受管流发送失败时取消内层并继续接收至退出。准备失败保留已经提交的目标事实。

## Consequences

同会话保持串行。自定义 Store 要支持同一调用链的 Lease 重入。若自定义生产者不响应取消，锁释放也会延迟。回执只覆盖目标批次，不能自动重放外部工具。

## Compliance

TestManagedEntryParity、TestManagedStreamCloseWaitsForProducer、TestLeaseOwnership、TestJoinChildBeforeUnlock、TestUncertainApplyDoesNotReplay 和 TestManagedHistorySyncStream 覆盖资源边界及历史恢复。

## References

[设计 §3](design.md) · vv/doc/domains/core/orchestration/design.md · vv/internal/sessionturn

## 复审补充

写工具、goal_progress 和 RunPlan 共享存活绑定校验。进入时核对目标、会话、Revision 与权限快照，检查父轮次取消状态，登记正在运行的子操作。裸 Scope 不再能取得写权限。详见[复审记录](review.md)。

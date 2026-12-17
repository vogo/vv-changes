# 两项 P0 重构复审与修复

2026-12-16 · vv 22adead 上的未提交重构 · [实施记录](implementation.md)

复审覆盖模型提案、原文依据、GoalStore、Turn、工具装配、Plan、流式取消及已有多入口测试。以下问题均在修复前用固定输入复现。内部 Go 调用可构造 Context，测试未证明外部 HTTP 或 MCP 请求能直接伪造 Context。

| 优先级 | 触发条件与旧结果 | 修复及用例 |
|---|---|---|
| P0 | 构造裸 Scope 或替换当前 Scope 可成功执行写工具和进度记录。持有已结束的 Context 仍能执行普通写工具 | JoinTool 核对存活绑定、Store、Scope 和权限快照。TestManagedWritesRequireLiveTurn |
| P0 | RunPlan 直接使用裸 Scope 或覆盖不同 SessionID，DAG 失败前计划已入树 | 先作为同 Manager 的嵌套调用进入，跨会话直接拒绝。TestPlanRejectsUnboundAndCrossSession |
| P0 | 父轮次已取消但尚未退出，WithoutCancel 派生的 Context 可继续发起子调用 | 绑定独立检查父轮次取消信号。TestDetachedContextCannotReenterCancelledTurn |
| P0 | replace 可混用用户给出的标题与其他 Objective，或附加用户未提出的条件。修改非焦点目标时可顺带移动焦点 | 缩小协议并核对交付物，拒绝隐式切换。TestClauseAuthority |
| P1 | A 和 AB 前缀重叠、英语撇号、另一分句的否定词误伤有效指令。逆序提案、切换后的旧焦点引用能通过 | 使用唯一完整分句的位置和批内焦点验证。TestClauseAuthority |
| P1 | 误将明确否定、假设或引用当作创建，代码和 URL 内的问号阻断正常请求 | 区分常见非指令表达和问号用途。TestCreationAndQuestions |

## 架构与边界

保留 Dispatcher 的公开入口，Manager 负责执行权和生命周期，binding 负责校验与等待，goalintent/evidence.go 负责分句定位。进度工具依然允许 active 只读工作记录进度，Inspect 禁止记录。未修改 vage、largemodel、存储格式和显式管理协议。

语言校验只覆盖有限句式。假 Caller 测试验证宿主如何处理给定的输出，无法估算真实模型误判率。取消只阻止新的受管操作，已经产生的外部副作用无法回滚。依赖外部凭据的集成场景未单独验证。

## 验证结果

- `go test -count=1 ./vv/... ./vage/... ./largemodel/...` 通过，132 个包输出 ok。
- `go test -race -count=1 ./vv/internal/... ./vv/dispatches ./vv/setup ./vv/compaction ./vv/sessionlogs ./vv/httpapis ./vv/mcps ./vage/session/tree ./largemodel/schema` 通过，10 个包输出 ok。
- FuzzProtocol 执行 121,518 次，无失败。流式关闭和跨会话计划拒绝用例各重复 10 次通过。
- vv 下 internal、dispatches、setup 的 go vet、golangci-lint 和 git diff --check 通过。

# 会话轮次与目标权限分阶段实施记录

2026-12-16 · [设计](design.md) · [意图 ADR 草稿](adr-goal-intent.md) · [轮次 ADR 草稿](adr-turn-manager.md)

## 分阶段交付

1. 在原 Dispatcher 上增加同步与流式对照测试，验证忙时不运行、失败后释放、下一轮可继续。原始四项行为见 [Go overlay](baseline_test.go.txt)，仅用于 vv 22adead。
2. 新增 vv/internal/goalintent。Resolver 不持有 Store。严格校验 envelope、操作字段、目标和完整分句。保留明确细化目标，拒绝无依据改写。进度工具独立解码。替换目标继承只读。
3. 新增 vv/internal/sessionturn。Dispatcher 在所有 Option 生效后构造 Manager，Run 与 RunStream 共用 withTurn。删除 goalTurn、goalRequest、prepareHistory 与 changesKey。保留公开 API、手动压缩入口、计划镜像、未受管路径和持久化格式。受管流在发送失败后等待内层生产者退出。
4. 同步 session、orchestration、cli、http-api、mcp 设计文档。按 vv/doc/architecture/adr/adr.md 的评审约定，两个决策先保存为本目录草稿。

## 与提案和旧行为的差异

- 单轮只读复制 Selected 与 GoalSpec，复用 Scope.ReadOnly 供 GoalSource、工具和 bindPlan 读取。没有新增第二个 CanWrite 判定。原始树以及后续请求不会继承这份临时副本。
- 模型响应采用内部 intent DTO 和按操作的精确字段表。quote 可省略，宿主仍要求唯一完整分句。原 TestGoalTurns 使用英文标题、中文别称和自由翻译的 Objective，现改为唯一标题与明确原文。无法核实的旧说法可能要求用户重新指定，不保证所有历史自然语言表达都能直接执行。
- 原有入口不保证传递稳定的 metadata.request_id。无目标变更的请求、工具副作用不去重。Apply 报错后按原键查询，读失败不重试。只管理 B 时，work=true 不能借此推进 A。
- 不改 vage 和 largemodel。仍需自定义 Store 遵循 Lease 重入契约，流生产者响应取消。没有引入新的持久化索引、全局指标或后台任务。

## 最终验证

在工作区根目录运行，最后两条静态检查在 vv 目录运行。

| 命令 | 结果 |
|---|---|
| `go test -count=1 ./vv/... ./vage/... ./largemodel/...` | 132 个包通过，零失败 |
| `go test -race -count=1 ./vv/internal/... ./vv/dispatches ./vv/setup ./vv/compaction ./vv/sessionlogs ./vv/httpapis ./vv/mcps ./vage/session/tree ./largemodel/schema` | 10 个包通过 |
| `go test -run='^$' -fuzz=FuzzProtocol -fuzztime=5s -parallel=2 ./vv/internal/goalintent` | 164,964 次执行，无失败 |
| `go test -count=10 ./vv/dispatches -run TestManagedStreamCloseWaitsForProducer` | 首事件前后取消均通过 |
| `go vet ./internal/... ./dispatches ./setup` | 通过 |
| `golangci-lint run ./internal/... ./dispatches ./setup` | 0 issues |

新增用例使用固定 Caller、内存和临时文件后端。没有单独进行真实模型的语言识别率评估或线上压测。Go 测试结果按输出为 ok 的包计数，不代表所有依赖外部条件的用例均执行。

后续权限检查、行为变化和最终验证见[代码复审记录](review.md)。

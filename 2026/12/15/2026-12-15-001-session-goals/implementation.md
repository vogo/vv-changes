# 会话目标管理实施记录

2026-12-15 · [需求](requirement.md) · [设计提案](design.md) · [配置和命令](https://github.com/vogo/vv/blob/main/doc/domains/core/session/goals.md)

## 本次交付

| 阶段 | 落地位置 | 核心验证 |
|---|---|---|
| P0.1 | vage/session/tree | 两种存储后端共享批量提交。旧树显式升级并保留文件备份。事务冲突、重复请求、满树回滚及跨实例锁见 TestGoalStore、TestUpgradeGoals、TestGoalDirectoryAndCapacity |
| P0.2 | vage/session/goal、vage/context、vv/dispatches | 从完整树生成目录和 Cursor 焦点，按版本排除过期计划。TestGoalTurns 覆盖普通请求、追问、两目标切换、临时查看、计划归属与复合变更 |
| P1.1 | vage/session/tree 的类型化命令、版本与证据 | TestGoalStore 覆盖任务恢复、旧证据失效、已完成项折叠和替换。TestGoalBudgetAndIsolation 覆盖当前约束必需、目录可裁剪和专业 Agent 视图 |
| P1.2 | vv/setup、dispatches、cli、httpapis、mcps | TestGoalsAcrossClients 跨入口读写，TestGoalReadOnly 检查只读工具，TestGoalDispatcherSession 检查 MCP 的 session_id。CLI 的 --goal 命令无需 LLM 初始化 |

## 对设计提案的细化

- tree.GoalStore 仅为同一个 SessionTreeStore 的可选扩展，具体实现为 MapTreeStore 和 FileTreeStore。树包统一执行事务与状态转换，session/goal 负责派生查询和请求快照。无第二个可写仓库。批量提交沿用已有更新事件，以最后一项为提示，消费者重读完整树。
- 受管模式用 goal_list、goal_progress 取代旧树写工具，管理命令由 CLI / HTTP 或本轮用户输入触发。模型无法自行设置 approved。现阶段完成验收由显式命令发起，按引用覆盖率校验或用户直接认可。证据内容不由框架自动鉴真。
- 常规自然语言使用一次额外的无工具解析调用，明确继续可以走确定性路径。解析失败拒绝该轮。模型仍可能误判模糊指代或否定句。结构化批量重试返回原回执，自然语言重复的已提交 request_id 返回冲突以避免重启工作。未提供稳定请求标识时无法跨请求去重。应用不保证外部操作恰好一次。
- 明确只读使用 read_only。文本识别仅作辅助。为隔离旧计划，受管模式不注入 WorkspaceSource 或 VectorRecallSource，不支持旧 vector_index 包装器。未提供跨进程中断恢复与目标绑定，受管模式拒绝同时启用 interrupt，关闭旧 checkpoint 恢复入口。
- P2 的并发推进、执行中抢占与外部补偿不在本次实现范围内。关闭开关不会将受管树恢复成旧树。旧版本工具不可写入受管目录。
- 本次沿用现有 Context Source、Dispatcher 和工具注册表扩展能力，未改 ReAct 循环，未新增未经评审的 ADR。模块规范和用户说明已同步。

## 验证记录

- 在 go.work 下运行 go test ./vage/... ./vv/...，117 个包通过。7 个相关包的 Goal 用例通过 -race，两个模块 golangci-lint 各 0 项，vage 474 个文件通过 Apache header 检查，vv 构建通过。
- 本地编译 CLI，临时项目中分进程创建、暂停、修订、取消、恢复。用模拟 OpenAI Chat 端点运行两次 -p，中间独立进程查询目标。首次解析后主请求带目标，第二次“继续”复用目标且不再调用解析器。
- 两处既有 CLI/MCP 取消测试补充返回错误断言。没有连接真实外部模型进行自然语言准确率、成本或延迟评测。

## v0.2.0 默认值更新

vv 的 Session、SessionTree、Goals 和 orchestrate.write_tree 默认开启。早期提案与首版实现中的默认关闭策略仅适用于升级前的版本。vv 依赖 [vage v0.14.1](https://github.com/vogo/vage/releases/tag/v0.14.1)。

- 保留 YAML 显式关闭和已有环境变量覆盖。关闭 Session 或树会连带关闭未配置的下级能力。已有 Interrupt 或树向量索引配置未显式开启 Goals 时，保留原模式。
- 旧树仍需显式升级。单次 Dispatcher 请求没有 SessionID 时使用独立 ID，跨轮恢复需指定同一 ID。低层 setup.New 未注入树存储时不强制装配隐式开启的 Goals。
- 复测配置保存再读取、单轮 ID 隔离、只指定数据目录时跨进程创建与列出目标。关闭 go.work 后通过依赖校验、43 个包测试与 lint。

# 多目标上下文压缩实施与验证记录

2026-12-15 · [需求](requirement.md) · [原设计](design.md) · 本地 go.work 联调

## 交付

- vage 提供 CompactionPolicy、完整轮次保护、受限分批摘要、目标事件版本、直接认可来源和可选 GoalSummarySource。原有 ConversationCompactor 与 GoalStore 入口保持可用。
- vv 在 Dispatcher 解析目标后协调历史。CLI、HTTP 和 MCP 经过同一 Dispatcher 的工作请求共享处理逻辑。独立管理命令只写树。只读查看不消费事件，正常超限仍可压缩。
- sessionlogs 按主会话轮次区分重复消息，compaction.json 记录覆盖清单、版本化事实、事件判断和成功位置。工具 goal_get 支持按目标与修订查阅。Primary 在模型边界控制窗口，只对尚未输出的模型调用做有界重试。
- 同步了 vage 的 memory、session 文档与 vv 的 session、cli、configuration 文档。修正原 CLI 文档“恢复只复用 ID”的过时描述。使用说明见 vv/doc/domains/core/session/compaction.md。

## 实施细化

| 主题 | 当前行为 |
|---|---|
| 配置 | 正常阈值采用已有模型窗口和预留。新增 goal_compaction_ratio、min_compaction_delta_ratio 默认 0.5 和 0.1。0 关闭提前触发，仅适用于前者 |
| 原始记录 | 复用 transcript 的内容地址与 checkpoint 出现位置。对旧格式只使用可恢复的未归属材料。覆盖记录使用消息键列表，成功位置和待处理事件独立。内存后端不跨进程 |
| 摘要 | 按 ID 与 Revision 分组。逐批传入已有事实和新增片段。一个作业最多处理 24 组、32 次调用、8 倍窗口估算输入、2 分钟，超出组数的原文留到后续。遇到不支持的媒体保留原文 |
| 召回 | 采用显式 goal://ID/Revision 引用。只读取一跳已完成目标的相关结果。没有独立的全局可写摘要，未归属历史在无选中目标时作为参考。暂不自动推断依赖 |
| 预算 | 受管模式的保护和裁剪分开。溢出时可缩小当次请求视图，不重放工具或更新原文。固定内容仍超窗时返回预算错误。手动模式也不提交无收益结果 |
| 留存与降级 | 文件后端每轮需要读取主 transcript，包含已外置工具结果。失效投影可从可用消息重建。调用方历史作为临时引用。模型与存储失败不改变目标事实。自定义后端需提供 Archive 能力 |

## 验证

| 主题 | 用例与结果 |
|---|---|
| A01–A05 | TestCompactionPolicy、TestCompactionEvents、TestRapidSwitchAndVersionedRecovery、TestWindowRetry、TestRetryFirstReadOnly 覆盖阈值含等号、双后端事件、100 次低水位切换、重复回执、手动与有界溢出重试 |
| A06–A09 | TestConversationCompactor_WithMaxInputTokens、TestCompactionPendingParallelTools、TestTurnArchiveRecovery、TestHandoffVersionIsolation、TestLongSessionResumeAfterThreeCompactions 覆盖分批、并行工具、修订、证据和版本隔离 |
| A10–A12 | TestRevisionConflictAndNoGain、TestFileSnapshotCAS、TestFailuresAndManual、TestManagedHistorySyncStream、TestCompactionRatios 覆盖冲突、取消、无效来源、失败、同步与流式组装及配置。现有跨客户端与权限测试随全量套件执行 |

回放中，A 经证据完成，B 依赖 A 并暂停，C 连续工作 100 轮，在第 33、66、100 轮手动压缩。三次作业分别处理 66、66、68 条消息，共调用模拟摘要模型 5 次。重开文件存储并恢复 B 后，组装结果包含 A 的 pgvector 结论和 report.md、B 的失败尝试及下一步，不含 C 的内容，也没有将证据完成标为用户直接认可。

两模块 make build 通过。去除构建工具产生的无关修改并补齐回放后，go test ./vage/... ./vv/... 共 117 个包通过，两个模块 golangci-lint 均为 0 项。9 个包通过 race 检查，vv 可在 go.work 中编译。

本次使用模拟 Caller 验证行为，没有执行真实模型三组成本、延迟和摘要保真率对照，也未对每个传输入口分别执行百轮回放。压缩参数仍为初始值。未修改 go.mod 或添加 sibling replace，独立发布 vv 前需先发布含新增 API 的 vage 并更新版本。

## 正式发布

2026-12-15 已完成发布。上节的 go.mod 说明为开发验证阶段的状态。发布阶段已将 vv 的 go.mod 和 go.sum 更新到 vage v0.15.0，未使用本地 replace。

| 模块 | 发布版本 | 合并记录 | 独立验证 |
|---|---|---|---|
| vage | [v0.15.0](https://github.com/vogo/vage/releases/tag/v0.15.0) | [PR #45](https://github.com/vogo/vage/pull/45)，f534437 | GOWORK=off 下 73 个包测试通过，GitHub Build 与 Release 工作流成功 |
| vv | [v0.3.0](https://github.com/vogo/vv/releases/tag/v0.3.0) | [PR #17](https://github.com/vogo/vv/pull/17)，22adead | GOWORK=off 下依赖校验、44 个包测试、编译及 lint 通过 |

两个 GitHub Release 均已正式发布，标签指向对应合并提交。[配置与升级说明](https://github.com/vogo/vv/blob/v0.3.0/doc/domains/core/session/compaction.md)随 vv 同步发布。

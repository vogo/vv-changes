# 压缩决策、执行与提交分离

## Status

草稿，待人工评审

## Date

2026-12-17

## Context

目标事件即使不足以触发摘要也需要消费。模型调用失败可能需要写入指纹，而快照写入失败时不得发布任何候选视图。原先这些路径交织在一个方法内，策略测试依赖模型和存储。

## Options considered

保留单个方法、拆分为内部阶段、为各阶段开放可替换接口。当前没有多实现需求，内部阶段足以单独验证关键规则。

## Decision

由 Coordinator 负责轮次编排和统一报告。决策仅读取本轮视图与配置，执行仅持有模型和调用预算，提交负责收益判断、版本检查与快照发布。沿用原有 Archive、Caller 和 Report 契约。

## Consequences

规划结果借用本轮消息，在现有 Lease 内同步使用。模型执行只生成候选摘要，任何部分成功都不能单独提交。即使无模型调用，也允许独立消费事件。存储失败优先返回，模型用量仍然可见。

## Compliance

TestPlannerBoundaries、TestExecutionDiscardsPartialGroups、TestCommitEventWithoutRetry、TestCommitConflictPreservesViewAndReportsUsage。

## References

vv/doc/domains/core/session/compaction.md

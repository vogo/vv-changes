# ADR 草稿 · 隔离目标提案与领域命令

- Status 为 proposed，待人工评审后纳入 ADR 索引
- Date 为 2026-12-16

## Context

自然语言、进度工具、计划镜像和显式管理写到同一份目标树。共用 tree.Change 作为模型协议时，领域字段扩展可能扩大模型可以提交的内容。

## Options considered

在 Resolver 中增加禁止字段能减少短期改动，但每次领域字段扩展都要复查各入口。把自然语言校验加入 GoalStore 会让框架依赖应用语义。选择在 vv 中按来源限定协议，保留存储的统一事务校验。

## Decision

internal/goalintent 严格解码提案，按操作检查字段和已有目标的原文依据，再构造 tree.Change。goal_progress 独立校验参数，owner 和 revision 由宿主绑定。显式管理命令继续走原批次接口。替换只读目标继承只读。单轮限制采用 Selected 的局部副本，避免修改树或改变 Inspect 语义。

## Consequences

新增命令需显式扩展操作表、Prompt、转换和测试。部分口语、同义改写、跨语言别名无法自动绑定，需要明确 ID 或管理命令。模型仍负责理解自由文本与提出新目标，协议校验不能证明所有意图都解析正确。

## Compliance

TestClosedProtocol、TestEvidenceAndRestrictions、TestCommitAndFailureBoundaries、TestProgressRejectsUnrelatedFields、TestEphemeralReadOnly 和 FuzzProtocol 验证字段范围、原文匹配、原子拒绝及权限继承。

## References

[设计 §2](design.md) · vv/doc/domains/core/session/goals.md · vv/internal/goalintent

## 复审补充

已有目标的操作依据按完整分句位置递增校验，明确切换后更新“当前”的解释。模型替换提案仅能使用原文交付物，不能携带额外约束与验收项。详见[复审记录](review.md)。

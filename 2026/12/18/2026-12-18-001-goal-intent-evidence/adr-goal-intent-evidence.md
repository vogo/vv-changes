# 目标意图证据由宿主逐项生成

## Status

草稿，待人工评审

## Date

2026-12-18

## Context

原先的匹配函数只返回下标，决策逻辑需要重新读取分句。单个下标无法说明目标是按 ID、标题还是当前焦点解析，也无法区分整条消息校验与完整分句匹配。

## Options considered

保留下标会继续让策略层处理原文。直接采信模型返回的位置无法验证操作对象。一次解析所有相对引用又会忽略批内焦点变化。

## Decision

语言规则集中识别消息范围的限制和具体分句。宿主基于逐步预演的目标视图生成 Evidence，授权时使用已核对的操作、目标及只读信号。每个已有目标的分句必须唯一且顺序递增。保留 create 的消息级校验与明确继续的确定性路径。

## Consequences

变更和证据同时返回或同时丢弃。引用只在内存中存在，不扩展模型协议和存储格式。支持的自然语言仍有限。消息级 create 检查不能证明每项交付条件都有逐字引用。

## Compliance

TestEvidenceLineage、TestMessageAndContinuationEvidence、TestRejectedEvidenceDoesNotCommitPrefix、TestIntentCorpus。

## References

vv/doc/domains/core/session/goals.md、vv/doc/domains/core/orchestration/design.md、vv/doc/domains/core/eval/design.md

# 统一受管轮次归档

## Status

草稿，待人工评审

## Date

2026-12-17

## Context

内存归档保留了文件归档过滤掉的 system 消息，后续消息键也不一致。

## Options considered

分别实现并比对，或统一提取函数。

## Decision

在 sessionlogs 共享轮次上下文、消息边界、过滤和键生成。

## Consequences

文件继续引用原始 ID，内存后端采用相同相对位置。未标识轮次的旧记录沿用历史规则。

## Compliance

TestArchiveTurnContract、TestTurnArchiveRecovery

## References

vv/doc/domains/core/session/compaction.md

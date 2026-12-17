# 统一批内目标预演

## Status

草稿，待人工评审

## Date

2026-12-17

## Context

无焦点时创建 A 再激活 B，手工推演曾将 B 当作当前目标。

## Options considered

分别维护焦点规则，或复用目标树状态转换。

## Decision

由 vage 按序预演普通目标操作，vv 按前序状态校验原文依据。

## Consequences

每个变更提案额外复制一次树。预演 ID 不进入正式请求，提交仍需版本和幂等检查。

## Compliance

TestNewFocusSurvivesActivation、TestGoalPreviewMatchesCommit

## References

vage/doc/domains/memory/session/session-design.md

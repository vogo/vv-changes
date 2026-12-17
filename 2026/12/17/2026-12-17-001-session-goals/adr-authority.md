# 按值冻结轮次权限

## Status

草稿，待人工评审

## Date

2026-12-17

## Context

只读工作允许记录进度，临时查看不允许。各调用点分别推断容易出现偏差。

## Options considered

各入口解释 Scope，或集中生成 Authority。

## Decision

受管工具和嵌套计划使用存活绑定内的 Authority。Scope 保留上下文展示职责。

## Consequences

权限模式与会话、目标、Revision 一起冻结。每次进入仍校验绑定，已发生的外部副作用无法回滚。

## Compliance

TestAuthorityModes、TestEphemeralReadOnly、TestManagedWritesRequireLiveTurn

## References

vv/doc/domains/core/orchestration/design.md

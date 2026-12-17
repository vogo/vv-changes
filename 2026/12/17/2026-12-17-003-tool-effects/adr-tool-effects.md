# 工具副作用声明与宿主授权

## Status

草稿，待人工评审

## Date

2026-12-17

## Context

目标门禁根据工具名和前缀推断执行权限。CLI 通过名称选择命令分类和文件编辑策略，另有外部工具可以提供 read_only 提示。同名替换、动态刷新和代理专属工具集使名称与实际行为可能脱节。

## Options considered

集中维护名称表仍需在注册之外重复配置。扩展 ToolDef 会让模型协议携带宿主权限信息。将声明与 handler 同时注册能保留模型协议，并让本地注册点决定能力。

## Decision

vage/tool 在本地注册项上保存 Effect。授权层用 BindEffect 取得声明并继续传递返回的 Context，分派时检查注册项身份。vv 的 ToolProfile 负责可见性，Authority、CLI 和 HITL 分别按声明处理轮次权限、确认和冻结。名称用于定位具体工具，会话确认同时要求 Effect 匹配。

## Consequences

已有 ToolRegistry 接口保持兼容。未声明和外部 MCP 工具按 Unknown 处理，受管轮次要求 Work，CLI 默认模式只允许单次确认。自定义装饰器需要透传 BindEffect、RegisterWithEffect 和调用 Context。声明依赖本地注册代码可信，不能隔离恶意本地 handler，直接调用 handler 也不会经过注册表。命令分类、路径护栏和进度工具自身的授权校验继续保留。

## Compliance

覆盖别名、伪造只读提示、同名重新注册、中间件改派、批量冲突、跨层转发、动态刷新、计划模式、代理独立的危险命令识别和会话许可隔离。

## References

- vage/doc/domains/capability/tooling/tooling-design.md
- vv/doc/domains/core/tools/design.md
- vv/doc/domains/core/cli/spec.md

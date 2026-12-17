# 会话目标与归档重构

2026-12-17，基于 vv d3f91d1、vage f534437。范围限于目标预演、归档转换与轮次权限。设计与取舍见 [预演](adr-preview.md)、[归档](adr-archive.md)、[权限](adr-authority.md) 三份 ADR 草稿。

## 回归与验证

- 原实现中 TestNewFocusSurvivesActivation 应要求澄清却返回 nil。修复后拒绝将新焦点误指向 B，明确指定 B 仍可提交。
- 同一 Checkpoint 含 user、system、assistant 时，原内存归档多出 system。共享契约测试覆盖旧前缀、同轮多次保存、过滤和消息键一致性。
- 临时只读轮次与后续正常轮次分别验证工具、嵌套调用与顶层 Authority 一致。非法模式默认拒绝。
- 工作区执行 `go test -count=1 ./vv/... ./vage/... ./largemodel/...`，132 个包报告 ok。
- 对 vv/internal/...、dispatches、setup、compaction、sessionlogs 和 vage/session/tree 执行 race 与 vet，通过。两个模块对相关包执行 golangci-lint 增量检查通过。

## 合并与独立构建

- [vage #46](https://github.com/vogo/vage/pull/46) 的 e1182c6 提供 PreviewGoals，独立 make build 与 GitHub Build 通过。
- [vv #18](https://github.com/vogo/vv/pull/18) 的 3169702 使用 Go 伪版本 v0.15.1-0.20261217150031-e1182c6880f5，无本地 replace。GOWORK=off 下 go mod verify 与 go test -count=1 ./... 通过，46 个包报告 ok。
- 本次未发布新标签。存储格式与显式目标管理协议保持兼容。

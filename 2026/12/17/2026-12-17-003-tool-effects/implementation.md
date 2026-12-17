# 工具声明与权限判定

基于 vage c8fd746、vv 62de825。设计见 [ADR 草稿](adr-tool-effects.md)。

## 行为与兼容

- 新增 Effect 注册、原子批量注册及绑定检查。替换旧注册项不会继承原声明。原 Register、Registration 和 ToolRegistry 仍可用。
- 本地查看、进度、文件编辑、Bash、委派、计划、网络读取、辅助状态读取、清单与记忆更新及其他写入分别声明。目标门禁只对本地查看免除轮次绑定，进度仍校验当前目标和 Revision。
- CLI 的 accept-edits 仅额外放行文件编辑。原实现会在模式判断前放行 Safe Bash，与 CLI-R5 冲突，本次按规范在 plan 拒绝。todo_write、memory_set 保持 CLI 免确认，受管只读目标仍不可更新。goal_list 和 goal_get 按本地查看处理。
- 对话框会话许可绑定名称与 Effect。外部 MCP 和未声明工具无法凭 read_only 或已授权的本地名称免确认。auto 的免交互规则仍保留。宿主显式调用 AddSessionAllowed 的兼容入口仍可预先授权具备本地声明的名称。

## 验证

- 工作区 go test -count=1 ./vv/... ./vage/... ./largemodel/...，132 个包通过。
- race 覆盖 vv 的 cli、setup、internal/sessionturn、dispatches、compaction、debugs 以及 vage 的 tool、tool/memory，8 个包通过。
- 相关包 go vet、两个仓库 golangci-lint 增量检查及 git diff --check 通过。

## 发布与合并

- [vage #47](https://github.com/vogo/vage/pull/47) 通过独立 make build 和 GitHub CI，合并提交为 93575ca。正式版 [v0.17.0](https://github.com/vogo/vage/releases/tag/v0.17.0) 标签指向该提交。
- [vv #21](https://github.com/vogo/vv/pull/21) 合并提交为 4173b29。go.mod 和 go.sum 使用 vage v0.17.0，未添加本地 replace。
- 关闭 go.work 后，vv 通过 go mod verify、46 个包全量测试、6 个包 race、相关包 go vet 和增量 lint。合并后通过 go list -m 再次确认依赖版本。

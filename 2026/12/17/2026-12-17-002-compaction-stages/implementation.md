# 压缩阶段拆分与验证

基于 vv e1c23c7 与 vage v0.16.0。范围为 vv/compaction、会话设计文档及测试。公开接口、快照格式、压缩阈值和模型预算不变。参见 [ADR 草稿](adr-compaction-stages.md)。

- plan.go 负责计量、触发条件、保护范围、分组与失败去重。分组和指纹计算共用一次候选遍历。
- summarize.go 在一次 job 内顺序执行，任一组失败都不返回部分摘要。
- commit.go 判断收益，验证树版本并提交快照。写入成功后更新本轮视图。
- coordinator.go 串联三个阶段，统一记录成功、跳过和失败的报告。

关闭 go.work 后执行以下检查，全部通过。

| 命令 | 结果 |
|---|---|
| `go test -count=1 ./...` | 46 个包通过 |
| `go test -race -count=1 ./compaction ./sessionlogs ./setup ./dispatches` | 4 个包通过 |
| `go vet ./compaction` | 通过 |
| `golangci-lint run ./compaction` | 0 issues |
| `git diff --check` | 通过 |

新用例覆盖分组上限、紧急与手动保护范围、失败指纹和事件共存、部分摘要失败、快照冲突与 Observer 用量。模型路径使用固定 Caller，不评估真实模型摘要质量。

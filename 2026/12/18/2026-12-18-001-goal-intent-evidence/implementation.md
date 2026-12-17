# 结构化意图证据与验证

基于 vv 4173b29、vage v0.17.0。[ADR 草稿](adr-goal-intent-evidence.md) 记录方案取舍。

- 语言识别与分句集中在 language.go。简单命令统一按前后缀表匹配，修订与替换核对交付内容。
- evidence.go 根据初始目录、批内焦点和本轮原文生成结构化证据。模型不能提交宿主证据。policy.go 消费证据生成变更，继续复用 vage 的预演与原子提交。
- 补充引用来源、分句位置、只读隔离、自动继续及失败批次不提交前缀的测试。原有歧义标题测试调整为从 Decide 入口验证。
- 对照原有自然语言边界，保留创建时的整条消息校验。既有文档已补充该路径与已有目标逐句核验的区别。

## 验证

在 vv 下关闭 go.work 执行，未更改任何模块依赖。

| 检查 | 结果 |
|---|---|
| `go test -count=1 ./...` | 46 个包通过 |
| `go test -race -count=1 ./internal/... ./dispatches ./setup ./httpapis ./mcps` | 6 个包通过 |
| `go vet ./internal/...`、`golangci-lint run ./internal/...`、`git diff --check` | 通过 |
| `go test -count=1 -v ./internal/goalintent -run '^TestIntentCorpus$'` | 误授权 0/14，误拒绝 0/12 |

以上指标基于固定 Proposal，不包含真实模型生成误差。此次未执行付费模型评测。

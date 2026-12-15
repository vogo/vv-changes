# 模型调用示例迁移

原 `vage/largemodel` 仅包含示例。删除该目录后，7 个 Caller 和 Request 示例归入 `largemodel/model`，1 个 WithExtraBody 示例归入 `largemodel/model/provider/openais`。故障转移和租户绑定示例归入 `vage/agent/taskagent`，分别命名为 `ExampleWithCaller_failover` 和 `ExampleWithCaller_tenantBinding`。

已同步 vage README、模型与服务文档以及 vv 预算相关注释。生产逻辑与模块依赖保持不变。

10 个示例均以 `-count=1` 单独验证通过。`go test ./largemodel/... ./vage/... ./vv/...` 通过，129 个包报告成功，部分结果来自 Go 测试缓存。

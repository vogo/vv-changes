# 会话轮次与目标变更权限设计

2026-12-15 · 评审稿 · 基线 vv 22adead、vage f534437、largemodel 6ffd0eb。本文 P0 指本次架构评审的两项优先改进。下文路径相对 workspace 根目录。本文保留实施前的方案，交付差异与最终验证见[实施记录](implementation.md)。

## 1. 结论与证据

先限定模型可以提出和提交的变更，再把一次 Turn 的准备与清理放入同一执行边界。保留 GoalStore 作为唯一目标写入点，保留 Dispatcher 作为公开 Agent。两个变化可分开交付。无需变更树格式、增加存储或发布 vage 新版本。

基于 [多目标需求](../2026-12-15-001-session-goals/requirement.md) R05–R11 和 [压缩实施记录](../2026-12-15-003-goal-aware-compaction/implementation.md)。本期不改压缩算法、并发调度、手动压缩、管理 API 或工具执行协议。

### 可复现的当前行为

在 vv 22adead 基线的工作区根目录执行 `sh changes/2026/12/15/2026-12-15-004-session-turn-goal-policy/check-baseline.sh`。脚本通过 Go overlay 将 [基线用例](baseline_test.go.txt) 临时加入 vv/dispatches。前三例用 MapTreeStore 持久化一个只读目标，再向真实 goalTurn 注入固定 Caller 输出。第四例隔离测试进程内调用。断言描述旧行为，修复后应改写为反向回归测试。

| 输入或前置条件 | 模型提案或操作 | 基线实测 | 期望 |
|---|---|---|---|
| 不要暂停当前任务 | pause 当前 ID | v1 → v2，paused | 维持 v1，不派发写操作 |
| 这个目标的状态如何？ | refine，objective=changed | v1 → v2，目标内容改变 | 仅查看，或拒绝矛盾提案 |
| 将当前目标换成整理报告 | replace，无 read_only | 原目标 superseded，新 Scope 可写 | 默认继承只读，显式管理才能放宽 |
| 另一个 Context 正持有同会话 Lease | 仅传同 ID 的 goal.Scope | goalTurn 返回成功 | 禁止凭 Scope 复用执行权 |

前三例验证宿主对错误或不完整提案的处理，无法推断线上模型发生率。第四例仅证明内部 helper 的前置校验不足，未证明外部请求可以构造 Go Context，也未证明后续 Apply 能越过存储锁。第三例的继承规则是建议新增的保守产品策略，原实现把替换视为新目标。

### 现状中的耦合

| 位置 | 当前行为 | 后果 |
|---|---|---|
| vv/dispatches/goals.go 22–94、131–183 | proposal 直接包含 []tree.Change，关键词判断、只读补丁、提交和 Scope 构造分散 | DisallowUnknownFields 认可所有领域字段。新增字段隐式扩展模型协议。整句匹配不能证明某个动作针对某个目标 |
| vv/dispatches/dispatch.go 366–438 | Run 与 RunStream 各维护准备顺序。goalTurn 按 Scope 跳过，prepareHistory 按 Depth 跳过 | 两个条件互不蕴含。带 Scope 的零深度请求仍可能准备历史，正深度无 Scope 请求仍可能解析目标 |
| vv/compaction/coordinator.go 273–330 | Prepare 生成 transcript Turn ID，注入两份 Turn、历史视图并重写请求 | 调用时机影响记录归属。重复 Prepare 可能创建第二个 occurrence |
| vv/setup/goals.go 15–94 | goal_progress 解码 tree.Change，另有 op、owner、revision 限制 | 工具可表达的字段比实际操作宽。只读工作允许进度记录，Inspect 禁止进度，二者需要分别建模 |
| vage/session/tree/goalstore.go 35–103、150–245 | Lease 可按 store、session、活跃状态重入。Apply 对克隆树顺序应用整个批次 | 已有并发和事务机制。应用层只决定允许提出哪些命令，无需复制状态机 |

## 2. P0-A　目标意图与变更权限

### 2.1 明确写入来源

| 来源 | 可请求能力 | 宿主决定的内容 |
|---|---|---|
| 自然语言 Resolver | 查看、继续、创建、选择、激活、暂停、恢复、取消、细化、替换 | 目标绑定、动作证据、只读下限、是否允许推进、Batch 版本和请求键 |
| Primary 的 goal_progress | progress、evidence、add_task、task、cursor | 从 Scope 获取当前目标和 Revision，验证任务归属。Inspect 禁写。只读 active 目标沿用现有内部进度记录例外 |
| plan_task | 绑定已生成的计划 | Dispatcher.bindPlan 校验 Scope.ReadOnly、焦点、Revision 和 writeTree。禁用镜像仍执行权限检查 |
| CLI --goal、HTTP goals/changes | 现有显式管理协议 | 沿用 tree.Batch、版本、回执与各入口既有访问控制。管理协议不提供给模型。MCP 自然语言走普通 Turn |

每个入口持有自己的输入类型。拒绝在模型 JSON 中加入 source、trusted、approved 等自证授权字段。工具注册 Schema 用于指导调用，服务端转换器独立执行校验。

### 2.2 接口与依赖

建议新增 vv/internal/goalintent，依赖 schema、model、vage/session/goal 和 tree。Resolver 看不到 Store，Policy 不调用模型或存储。模型的响应 envelope 保留 work、inspect、changes，单项按 op 严格解码。

```go
type Resolver interface {
    Resolve(context.Context, Input) (Proposal, error)
}
type Input struct {
    Latest string
    Directory string
}
type Proposal struct {
    Work bool
    Inspect string
    Changes []Intent
}
type Decision struct {
    Work bool
    Inspect string
    Changes []tree.Change
}
func Decide(t *tree.SessionTree, latest string, p Proposal) (Decision, error)
```

Intent 使用包内限定的按操作类型，或由私有 DTO 经构造函数生成。先从 json.RawMessage 提取 op，再按该操作的封闭字段集严格解码。检查精确键名、重复键、尾随 JSON、类型、必填值与空白 ID。拒绝 null 对象、未知操作和超限批次。Go 默认字段匹配忽略大小写，单靠 DisallowUnknownFields 不够。保留空对象表示只读追问。禁止把 DTO 经 JSON 再转成 tree.Change。

| op | 提案允许的业务字段（另含 op） | 转换约束 |
|---|---|---|
| create | title、objective、constraints、acceptance、select、read_only | 必须有标题，目标 ID 由树生成。只读文本优先。新目标和当前目标的工作归属必须明确 |
| select、resume、activate | id，activate 可带 select | 必须是本轮可解析的稳定目标 ID，不能按相似标题猜测 |
| pause、cancel | id | 每项单独验证肯定动作与目标绑定 |
| refine | id、objective、constraints、select、read_only | 只允许追加约束、收紧只读。修改 objective 需要明确修订依据。禁止 remove 和替换 acceptance |
| replace | id、title、objective、constraints、acceptance、select、read_only | 要求明确替换和新交付物，旧目标只读时强制新目标只读。旧验收条件不自动复制 |
| inspect | 属于外层 inspect，值为目标 ID | 与 work=true 或非空 changes 互斥。允许查看已结束目标，不移动焦点 |

新协议不暴露 revision、pending、steps、approved、status、criterion、ref、$new 等管理或内部字段。上述字段即使传 false、空数组或 null 也拒绝。create 的 read_only=false 可接受，refine、replace 的 false 拒绝。各项只填允许字段，未提供的 acceptance 保持 nil。按原顺序构造一个 Batch，Expected 固定为读入的树版本。不要给同批所有动作预填相同 Revision，前项可能合法提升它。由树校验每一步状态与最终不变量。

### 2.3 如何判断用户授权

字段白名单只能限制表达范围，无法阻止合法的 pause 指向错误目标。建议引入可逐项验证的证据。首版支持明确、有限的表达，无法确定时保留状态。

1. 仅使用最新用户原文和本轮目录。显式“继续”沿用确定性路径，有焦点则继续，只有一个 active 则选中，多个候选不猜测。空输入或无法提取文本时不生成变更。
2. 对 pause、cancel、replace、修改 objective、切换执行对象等动作，使提案附带原文短句 quote。宿主校验它在原文中唯一出现，并回到完整分句检查上下文，不能截取“不要暂停”里的“暂停”。quote 属于策略输入，不落入 Change。拒绝引用、假设、条件、询问和否定作用域内的动作。对“只读查看”“不要改代码”识别为权限收紧，不能一概删掉否定句。
3. 目标匹配优先精确 ID，其次唯一明确的目录名称或当前指代。模型仍须给出稳定 ID。多目标逐分句绑定，禁止借用相邻目标的动作。无可靠绑定、重名、目录截断导致歧义时不提交。对“说明先放着，只查数据库”保留现有测试的语义，第二项只有在能唯一绑定剩余工作对象且明确收窄范围时才允许，否则澄清。更新 fixture 提供足够的中文名称或 ID，单独测试未绑定版本。
4. refine.objective 仅从可核验的明确修订片段构造，例如“将 A 的范围缩小到数据库查询”。不能验证等义的自由改写时使用用户原句中的范围，保留原约束。现有 TestGoalTurns 明确允许改写 objective，直接禁用会破坏已有能力。
5. 将“继续工作”“只查看”“管理变更但不推进”分开。work 只是提案，合法的管理变更可以 work=false。纯状态问句不得改变树或获得可写 Scope。没有可执行焦点时保持只读。明确只读的单轮请求，即便没有 create/refine，也要限制本轮工具权限，不能偷偷永久改变目标。
6. 对已有只读目标的 replace 继承只读。无法区分替换和另起可写任务时澄清。独立新建目标保留自身权限。需要解除只读时使用已有显式管理路径。新的限制会增加部分澄清，应在发布说明列出。

自然语言无法完全靠关键词证明权限。第一版把可自动提交的高影响动作限定为可确定解析的句式，其他表达提示用户给出明确 ID 和动作。不要用第二次模型判断替代宿主校验。协议变更与 resolver prompt、fixture 同步发布。迁移期可先由宿主直接提取唯一分句，无法可靠提取时拒绝，禁止回退到宽协议。

### 2.4 失败语义

解析错误返回 ErrInvalidArgument，越权或语义矛盾返回 ErrTransition，目标不存在用 ErrNotFound，版本变化用 ErrConflict。歧义返回可识别的 clarification 错误，携带安全的操作名和候选 ID，不回显模型原文；入口显示具体缺失信息。整批都通过才调用一次 Apply，任何一项失败都不启动 Primary 或压缩。首版沿用现有错误通道，后续可将可澄清错误转为只读提示。goal_progress 使用独立 DTO，按 op 限定 reason、criterion/ref、title、id/status、id，禁止客户端指定 owner 或 revision。

## 3. P0-B　统一 Turn 生命周期

### 3.1 选择回调式 Manager

保留公开的 Dispatcher.Run、RunStream、RunPlan、WithGoals、WithCompaction、GoalCompactor。新增 vv/internal/sessionturn，依赖 goalintent 和 vage 现有接口。dispatches → sessionturn → goalintent，不允许 sessionturn 反向依赖 dispatches。压缩能力通过消费方接口注入，沿用 Coordinator.Prepare 的现有签名。Dispatcher.New 执行完全部 Option 后一次性装配 Manager，避免 Option 顺序影响绑定。CLI 的 GoalCompactor() 仍返回原实例。

```go
type HistoryPreparer interface {
    Prepare(context.Context, *schema.RunRequest, []string) (
        context.Context, *schema.RunRequest, error)
}
type Manager struct {
    store tree.GoalStore
    resolver goalintent.Resolver
    history HistoryPreparer
}
type Prepared struct {
    Request *schema.RunRequest
    Scope goal.Scope
    ChangedIDs []string
}
type Execute func(context.Context, Prepared) error

func (m *Manager) Within(ctx context.Context, req *schema.RunRequest,
    nested bool, run Execute) error
```

Within 负责 acquire 后立即 defer release，覆盖准备、执行和收尾。相比向调用者返回 Begin/Close，两个入口都无需管理资源归属。Prepared 仅在回调内有效。Scope 和 ChangedIDs 只读，构造时复制切片。适配 Agent/Tool 时由 Manager 注入 goal.WithScope，直接传 ChangedIDs 给 Prepare，移除 dispatches.changesKey。保留历史视图和 observer 在压缩包内，避免共享一个可变大对象。

```go
// Run 的核心，响应保持同步返回
var resp *schema.RunResponse
err := d.turns.Within(ctx, req, DepthFrom(ctx) > 0,
    func(ctx context.Context, p sessionturn.Prepared) error {
        var err error
        resp, err = d.execute(ctx, p.Request)
        return err
    })
return resp, err

// RunStream 的核心，仍然延迟到 producer 内准备
return schema.NewRunStream(ctx, agent.DefaultStreamBufferSize,
    func(ctx context.Context, send func(schema.Event) error) error {
        return d.turns.Within(ctx, req, DepthFrom(ctx) > 0,
            func(ctx context.Context, p sessionturn.Prepared) error {
                return d.executeStream(ctx, send, p.Request)
            })
    }), nil
```

execute 与 executeStream 共享 route 判断，保留各自传输、Fallback 和 finalize 逻辑。当前同步 fallbackRun 会添加一条提示，流式直接 relay，见 vv/dispatches/helpers.go 和 dispatch.go。此次不改变这项既有差异。RunPlan 继续在当前 Scope 中绑定计划，不再经过新的顶层 Turn。

### 3.2 状态与执行顺序

| 状态 | 动作 | 失败时 |
|---|---|---|
| 未受管 | 直接传原请求给执行回调 | 不生成 ID，不解析目标，不压缩 |
| 受管顶层 | 检查请求，缺 SessionID 时浅拷贝并生成。拒绝外部预置裸 Scope。获取 Lease 后立即登记释放 | 无锁则直接返回。忙时 ErrBusy，禁止先调用模型 |
| 已锁定 | 读取并校验树、旧格式、最后一条用户消息、请求回执。生成工作目录 | 旧树返回 ErrManaged，重复提交返回 ErrConflict |
| 已决策 | 确定性继续或 Resolver → Decide。非空变更一次 Apply，再读树并核对 Receipt.Version | 错误立即返回，禁止重试整个 Turn |
| 已绑定 | 从同一提交后快照取焦点或临时查看目标。按 work、单轮只读限制生成 Scope。注入内部执行标识 | 未找到目标或版本异常停止 |
| 历史就绪 | 有 history 才调用一次 Prepare，使用其返回的 ctx 和请求。调用方历史前缀与压缩降级沿用现有规则 | 取消、冲突向上传播。可降级错误由 Coordinator 自己处理 |
| 执行中 | Dispatcher 判断深度，运行 Primary 或 Fallback，完成必要的 finalize | 返回原错误，不撤销用户已提交的目标变更 |
| 结束 | 失效内部标识，释放拥有的 Lease，记录阶段、耗时和结果 | 不吞掉 panic。未得到 Lease 的路径不调用 release |

单轮只读可以先用 Scope.Inspect 限制工具，但 Inspect 同时影响 compaction 事件消费。建议第一版只把纯查看标记为 Inspect，涉及 active 只读工作的请求在 vv 的工具门禁和 bindPlan 共用 CanWrite(ctx, scope)，显式单轮只读时拒绝外部写和计划，保留现有只读目标进度语义。目标契约同步告知本轮限制。若发现其他仅检查 Scope.ReadOnly 的写入口，要先补齐门禁再开启该策略。

### 3.3 嵌套和异步边界

- 仅受管顶层可以创建执行标识。私有 key 保存 Manager 身份、SessionID 和可并发读取的存活状态，Scope 是只读数据。嵌套请求需同时满足正深度、同 Manager、同会话、活跃标识及有效 Scope。调用同一 store.Lease(ctx, sid) 复用已有 lease，使用返回 context，嵌套 release 为 no-op。自定义 Store 需验证重入契约，不能依赖其阻塞等待自己。
- 仅有正深度、零深度重复进入、裸 Scope、跨会话、过期标识均拒绝，不能退化成新顶层执行。已有外部依赖伪造 Depth 或预填 Scope 的调用会受影响，合并前审计。普通子 Agent 直接运行，不强制经过 Dispatcher。特殊子请求缺 ID 时仅在已验证父标识后继承，不能另生成随机会话。
- 子调用不解析用户意图、不生成 Turn、不准备历史、不释放父 Lease。父回调要等待受管子操作结束。活跃标记不能保证任意逃逸 goroutine 的生命周期，禁止把持有执行权限的 Context 用于脱离父轮次的写操作。
- schema.NewRunStream 在 goroutine 内运行 producer，Close 只 cancel，不等待退出。由 producer 内的 Within 在执行返回后释放。不能在 RunStream 返回时释放，也不能在 Close 时从外部抢先解锁。ForEach 关闭内层流同样不保证其生产者已经退出，需单独验证取消后的写入行为。若存在异步写穿透，先为实际写入者补充完成信号或等待机制，不宣称本次抽取自动解决。
- 同一会话不同顶层请求继续快速返回 ErrBusy。File 与 Map 均保留全轮 Lease，Apply 的数据写锁只覆盖提交。手动压缩、HTTP 删除继续持有自己的 Lease。

### 3.4 三种 ID 与部分成功

| 标识 | 语义 | 本期约束 |
|---|---|---|
| SessionID | 会话归属和互斥范围 | 无 ID 的受管调用独立生成，不改调用者请求 |
| RequestID | 已提交目标批次去重 | 沿用 turn- 加 metadata.request_id 的 SHA-256，缺失则随机。调试 trace ID 不等价 |
| Transcript Turn.ID | 一次真实消息出现 | 暂由 Coordinator.Prepare 生成一次，保留历史键格式。若后续前移，须同步修改 Pending、文件和内存后端 |

当前仅非空变更会持久化回执。GoalStore 对相同键与摘要可返回原回执，普通对话入口发现旧键则直接冲突，防止重跑 Primary。无变更、缺稳定请求键、工具已产生的副作用均不享有整轮 exactly-once。HTTP、CLI、MCP 的稳定请求键透传需要另立契约。

例如 pause A 已成功，随后重读或准备历史失败，应返回可判别的“目标变更已提交，执行未开始”，附 Receipt.Version 和目标 ID，保留 errors.Is。Apply 结果不确定时先按原键查询，无法确认则停止。执行已开始后失败明确标记执行状态未知，不能自动重跑。严禁自动反向恢复已经持久化的用户意图。

## 4. 实施与验收

| PR | 变更范围 | 合并条件 |
|---|---|---|
| 1 基线 | vv/dispatches、setup 增加行为测试与假 Caller、计数 Store | 覆盖 TestGoalTurns、TestGoalRequestIsolatesOneShotCalls、跨入口管理、只读工具、手动压缩。旧缺陷在修复 PR 中加入期望行为断言 |
| 2 意图边界 | vv/internal/goalintent、dispatches/goals.go、setup/goals.go | 替换直接解码，更新 Prompt、fixture、权限说明。所有非法批次零提交。与 Turn 抽取独立发布 |
| 3 轮次管理 | vv/internal/sessionturn、dispatches/dispatch.go、goals.go、primary.go、setup 装配测试 | 两入口共用 Within。保留 bindPlan、CLI 获取压缩器、原始历史协议。删除旧准备链与 changesKey |
| 4 联调 | vv/doc/domains/core 下 session、orchestration、cli、http-api、mcp 与对应 ADR、changes 验证记录 | 同步代码行为与兼容性说明，跑 race 和跨入口用例。每个改变行为的 PR 同步相应文档 |

先合并权限限制。生命周期重构可独立回退。若严格策略阻断常见表达，保留字段白名单与只读下限，对无法绑定的动作暂用显式管理指令。不得恢复原始模型直写协议。

### 验收矩阵

| 场景 | 断言 |
|---|---|
| 反向验证四个基线用例 | 否定、问句树版本和焦点不变。替换保留只读。裸 Scope 不进入回调 |
| 协议边界 | approved=false、remove=[]、未知字段、重复 key、大小写变体、null、尾随对象、非法 op 全部拒绝。Fuzz 解码不 panic |
| 真实语言 | “取消 A，不要暂停 B”、引用取消命令、重名、含糊指代、仅查看、独立新建、显式缩小范围、中英文继续。错误混合提案整批拒绝 |
| 一批多动作 | 暂停 B 并细化 A，版本只增一次。第二项失败时 A/B、Cursor、Receipt、压缩事件版本均不变 |
| 工具边界 | Inspect 禁进度，active 只读仅允许既有内部进度操作和只读工具。跨目标 task、越权 plan、过期 Revision 被拒绝 |
| 同步与流式 | 同输入同快照，Resolver、Apply、Prepare、执行回调各至多一次。对比 Scope、请求历史、回执和错误类别。流式准备错误从 Recv 返回 |
| 失败注入 | Lease、读树、解析、Apply、重读、Prepare、Primary、finalize 逐点失败。计数验证获取成功后恰好一次释放，提交后不回滚 |
| 流式取消 | 用 channel 屏障阻塞执行，收到取消但未退出时同 session 仍 busy，退出后可获得 Lease。覆盖首事件前、事件后、send 失败及内层迟到写入 |
| 嵌套与并发 | 父子只解析、压缩一次。跨会话、过期标识拒绝。Map 和 File 各验证同 ID 互斥、不同 ID 独立、取消后可重入 |
| 兼容 | 关闭 goals、旧树、无归档、手动压缩、CLI/HTTP/MCP、深度 Fallback、重复请求、调用者原请求不变 |

拟执行 `go test -count=1 ./vv/... ./vage/session/... ./largemodel/schema` 和 `go test -race -count=1 ./vv/internal/... ./vv/dispatches ./vv/setup ./vv/compaction ./vage/session/tree`。内部包落地后执行。观察 Resolver 调用数、拒绝原因、澄清率、Lease 持有时长、ErrBusy 比例及提交后失败数。日志仅记录阶段、结果码和计数，不记录原始用户文本、模型提案或高基数目标标签。

### 本次验证边界

已在上述基线运行四项 overlay 断言。测试使用假模型，未调用外部服务。新增策略、Manager、迁移和 race 验收均为后续实施内容。本文没有更新生产行为规范。

现有回归测试另行执行 `go test -count=1 ./vv/dispatches ./vv/setup ./vv/httpapis ./vv/mcps ./vv/compaction ./vage/session/tree ./largemodel/schema`，七个包全部通过。原有测试通过与上述基线行为可以同时成立。

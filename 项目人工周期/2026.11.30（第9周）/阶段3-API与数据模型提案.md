# 阶段 3 API 与数据模型提案（待用户确认，不写代码）

- 日期：2026-12-01
- 分支：`iter/p3-task-experience`
- 状态：仅提案；**未改 schema、未写 P3 代码、未新增依赖**
- 依据：P3-A/B/C 已确认输入；R4 仅前端聚合；7z 仅评估

## 1. 批次创建接口

### `POST /api/tasks/batches`

只在用户点击“开始转换”时调用；只提交已选目标格式且前端校验通过的文件；非法格式分组不提交。

请求：

```json
{
  "name": "可选批次名",
  "items": [
    {
      "clientItemId": "local-1",
      "sourceFileId": 123,
      "targetFormat": "pdf",
      "params": {}
    }
  ]
}
```

- `name` 可空；为空时前端显示“批次 {createdAt}”或“批次 #{id}”。
- `items` 至少 1 项；上限按客户端角色限制（游客 100 个/200MB，登录不限数量/500MB；单文件 200MB）。
- `clientItemId` 由前端生成，用于把服务端结果映射回待命区。

响应（至少 1 个任务创建成功，HTTP 200 / 业务 code 200）：

```json
{
  "batchId": 9001,
  "name": null,
  "status": "PARTIAL",
  "total": 3,
  "created": 2,
  "failed": 1,
  "items": [
    {
      "clientItemId": "local-1",
      "success": true,
      "taskId": 1001,
      "status": "QUEUED"
    },
    {
      "clientItemId": "local-2",
      "success": false,
      "errorCode": "FORMAT_NOT_SUPPORTED",
      "message": "暂不支持 docx → webp"
    }
  ]
}
```

- `status`: `COMPLETE`（全部成功）/ `PARTIAL`（部分成功）。
- 失败项不创建任务；成功项照常创建并按单文件进入排队。
- **全部失败**：HTTP 422 / 业务 code `BATCH_ALL_FAILED`；不创建批次；`items` 返回逐项错误。
- 服务端重新校验归属、扩展名、格式模板、文件存在、配额/队列；不能只信任前端。
- 批次创建不改变任务队列并发/插队规则；仍是逐文件排队。

## 2. DTO/响应字段

### TaskCreateRequest

- 建议**不新增**公共 `batchId`。批次接口内部创建任务并设置 `batch_id`；现有 `POST /api/tasks` 保持单任务/未分批兼容。
- 如果未来需要“单任务加入既有批次”，另开接口并校验批次归属，不复用公共 DTO 直接传 batchId。

### TaskResponse

新增：

- `batchId`：`Long?`（旧任务为 null）
- `batchName`：`String?`（旧任务/null 批次为 null）

现有字段不变；`GET /api/tasks` 与详情接口都返回这两个字段。

## 3. 任务列表分组与分页

用户已确认**前端聚合**，不新增后端统计/分组接口。

- 保留 `GET /api/tasks?pageNum=&pageSize=&status=`。
- `pageSize` 最大沿用现有 100；前端默认 50 或 100。
- 响应任务按 `createdAt desc`；前端按 `batchId` 聚合：
  - 外层批次按该批次最新任务时间排序；
  - 内层按 `targetFormat` 分组；
  - `batchId=null` 归入“未分批/历史任务”；
  - 批次状态汇总、数量/占比由前端计算。
- 分页是任务级分页；批次可能跨页。前端“加载更多”后按 `batchId` 合并，不重复创建组。
- 不新增后端统计接口；R4 色区数据来自前端聚合。

## 4. 数据模型与迁移

### 新表 `task_batch`

```sql
CREATE TABLE task_batch (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    name VARCHAR(80) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_task_batch_user_created (user_id, created_at)
) COMMENT '任务批次';
```

### `convert_task`

```sql
ALTER TABLE convert_task
    ADD COLUMN batch_id BIGINT NULL AFTER source_file_id;

CREATE INDEX idx_convert_task_batch ON convert_task(batch_id);
```

- `batch_id` 可空；旧任务/单任务保持 null，显示“未分批”。
- 不强制回填；不做破坏性迁移。
- 服务端创建批次时写 `task_batch`，逐文件建任务并写 `batch_id`；不改变任务状态机/队列。
- 迁移文件建议：`schema-v6-task-batch.sql`（仅提案）。
- 归属：批次和任务必须同用户；归档/详情都校验归属。

## 5. ZIP 归档接口

### `GET /api/tasks/batches/{batchId}/archive.zip`

- 权限：登录/访客令牌 + 批次归属校验；非本人按 404（避免枚举）或 403，统一错误码建议 `BATCH_NOT_FOUND`/`FORBIDDEN`。
- 内容：只包含 `status=SUCCESS` 且 `resultFileId` 非空、源/产物存在的任务；失败/过期/已删除跳过。
- 若没有任何成功产物：`409 / ARCHIVE_EMPTY`。
- 重名：保留原文件名，重复时在扩展名前加 `(1)`、`(2)`；做路径安全清洗。
- 中文名：ZIP entry 使用 UTF-8；`Content-Disposition` 使用 `filename*=UTF-8''...`。
- 总大小：按角色限制；游客 200MB、登录 500MB；超过返回 `413 / ARCHIVE_TOO_LARGE`，不截断。
- 实现：服务端 `ZipOutputStream` 直接写 HTTP 响应流，不在内存拼整包；开始前计算总大小；中途失败只记录/中断，不返回半成品成功状态。
- 错误码建议：`BATCH_NOT_FOUND`、`ARCHIVE_EMPTY`、`ARCHIVE_TOO_LARGE`、`ARCHIVE_STREAM_FAILED`；鉴权复用现有 UNAUTHORIZED/FORBIDDEN。
- 7z：不实现；UI/API 不出现 7z 能力声明。

## 6. 7z 评估

- 只写文档：库、许可证、体积、三端可行性。
- 不新增依赖、不写实现；未来是否引入必须用户单独批准。

## 7. 浏览器级验证构造

### 满队列弹窗

- 使用本地 Docker 的测试访客/临时任务数据，创建到队列红线附近，再触发一次上传/创建；记录 API 返回和 UI 弹窗截图。
- 使用独立测试访客和临时数据；验证后清理临时任务/队列，不删除已有文件、不影响真实用户数据。
- 若无法安全构造，明确写“未验证”。

### DownloadsScreen 隐藏外链

- 现有 `DownloadsScreen` 由上传页入口推入；未配置 `downloadsReleasesUrl` 时不应渲染外链。
- 浏览器构造：用现有入口进入 DownloadsScreen，断言无“前往下载”按钮/无外部链接；若当前构建无公开入口，使用测试专用 Navigator harness（不新增生产路由），否则标注“未验证”。
- 不伪造 HTTP 200；记录实际 URL/页面状态/截图。

## 8. 待确认

1. 批次接口的请求/响应字段与“部分成功=HTTP 200、全部失败=422 不建批次”是否接受？
2. `TaskCreateRequest` 不新增公共 `batchId`、批次内部设置，是否接受？
3. 列表由前端聚合、`TaskResponse` 增加 `batchId/batchName`，是否接受？
4. ZIP 路径/错误码/角色上限/流式实现是否接受？
5. 满队列与 DownloadsScreen 的测试构造方式是否接受？

未确认前不写 P3 代码、不改 schema、不新增依赖。

## 9. 用户已确认（2026-12-01 追加）

- 批次创建接口按本提案：开始转换时创建、有效文件参与、部分成功返回逐项结果、全部失败不建批次。
- `TaskCreateRequest` 不增加公共 `batchId`；批次内部写入；`TaskResponse` 字段为 `batchId`/`batchName`。
- 任务列表保留任务级分页，前端聚合批次/格式分组；不新增后端统计接口。
- ZIP 流式按需生成，不持久化、不设额外过期；权限/归属、只含成功、跳过失败/过期、重名加序号、中文 UTF-8、游客 200MB/登录 500MB。
- 7z 只评估，不新增依赖；未来引入需用户单独批准。
- 本提案未执行的实现项仍为未验证。

## 10. 用户最终确认（2026-12-01 追加）

- P3-A/B/C 每个子阶段内部自检，全部完成后统一人工验收；不建子阶段 tag，最后只建 `stage-p3-accepted`。
- P3-A 先实现最小批次创建接口；P3-B 再补批次列表/分组/ZIP。
- 非法格式分组开始转换时忽略，不创建任务。
- ZIP 流式、不持久化、不设额外过期。
- 7z 只评估，不实现。
- 不改变 P4/P5/P6。

## 11. 2026-12-01 追加：422 已实现

- `POST /api/tasks/batches` 全部失败返回 HTTP 422，body code=422、status=ALL_FAILED、batchId=null；不创建 task_batch。
- 部分成功仍 HTTP 200/PARTIAL。
- 证据：`evidence/p3a-422.txt`。

## 12. 用户格式偏好接口与迁移（P3-A 追加）

`GET /api/auth/preferences` / `PUT /api/auth/preferences`

请求/响应（四个固定组，默认 false）：

```json
{"jpgJpeg":false,"docDocx":false,"pptPptx":false,"tifTiff":false}
```

- 登录用户可读写；游客后端返回 FORBIDDEN（前端游客不调用，仅内存）。
- 存储：`sys_user.preference_json TEXT NULL`；迁移 `schema-v7-user-preferences.sql`。
- 保存失败：前端保留当前会话值并显示错误，不静默丢失。
- 仅影响批量目标资格，不改变转换格式/模板。

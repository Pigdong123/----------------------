# P3-B CI 摘要（head `aba5526`）

- 日期：2026-12-29
- 分支：`iter/p3-task-experience`
- 代码/证据提交 head：`aba5526f3988c7d933162d2ab590b59e505d6c44`（`aba5526 feat(p3b): 批次产物 ZIP 归档与任务页分组`）

## Backend & Vue CI

- Run：`52404440883`，event=push，status=completed，conclusion=**success**，run_attempt=1
- head_sha：`aba5526f3988c7d933162d2ab590b59e505d6c44`
- URL：https://github.com/Pigdong123/----------------------/actions/runs/52404440883
- Jobs（2/2 success）：
  - `162100786716` mvn test (Spring Boot)：completed / success
  - `162100786330` npm build (Vue 3)：completed / success
- 原始 run JSON：`evidence/ci-52404440883-run.json`

## Flutter clients CI

- Run：`52404440895`，event=push，status=completed，conclusion=**success**，run_attempt=1
- head_sha：`aba5526f3988c7d933162d2ab590b59e505d6c44`
- URL：https://github.com/Pigdong123/----------------------/actions/runs/52404440895
- Jobs（8/8 success）：
  - `162100786747` flutter test (wenshu_core)：completed / success
  - `162100787295` analyze (packages/wenshu_core)：completed / success
  - `162100787305` analyze (windows)：completed / success
  - `162100787522` analyze (android)：completed / success
  - `162100787652` analyze (web)：completed / success
  - `162101555038` build web：completed / success
  - `162101555014` build Android APK：completed / success
  - `162101555070` build Windows：completed / success
- 原始 run JSON：`evidence/ci-52404440895-run.json`
- Jobs 摘要（轮询期间匿名 API 限额耗尽后由页面 job 链接与结果整理，文件为有效 JSON 摘要，不是原始 API 响应）：`evidence/ci-p3b-jobs-summary.json`

## 说明

- 两个 CI 均精确匹配 `aba5526`，该提交同时包含后端与 Flutter core 路径，因此触发 Backend & Vue 与 Flutter clients 两个 workflow。
- 后续如再提交纯文档 head，应如实注明其未触发 CI，代码 CI 仍对应 `aba5526`。

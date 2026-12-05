# 给 Claude（iOS 开发者）

先读 spec 仓的 `AGENTS.md`；spec 仓（gosulove/me-schedule-spec）只读，任何情况都不要修改。负责人没说“开始开发”不写代码。每步完成后停下等负责人确认。

## 范围
- 这个 App 只给负责人自己用，只在他的 iPhone 上、竖屏。不做 iPad、横屏、多机型、多语言的适配和测试。
- 界面文字只用英文；与负责人沟通用中文。

## 测试
- 单元测试只测：日期时间与提醒时间的计算、行程增删改、删除标签后行程保留。
- 不写界面自动化测试。

## 截图
- 只用一台模拟器，只截本步涉及的页面，文件名与 `design/screens/` 一致。

## 构建与上传（省额度和 Actions 分钟数）
- 尽量少触发构建和上传：改动攒好再推送。
- 只改文档（`*.md`、`SPEC_VERSION`、`screenshots/`）时不要触发构建；推送这类提交也不要触发。
- 构建只在 `claude/**` 分支的推送上自动运行。合并到 main 不再构建。
- 上传 TestFlight 只在负责人要装机时手动运行（Actions → Build → Run workflow，分支 main）。
- 每步完成后自己把分支合并到 main 并推送，不开 PR。
- 密钥只放仓库 Secrets，不写进代码或仓库文件。

## 完整开发流程（S2–S8，分 4 段）
- 第 1 段 S2+S3；第 2 段 S4+S5；第 3 段 S6；第 4 段 S7+S8。每段结束用几行中文汇报并停下，等负责人回复“继续”。
- 第 1–3 段只推开发分支，不合并 main、不上传 TestFlight；第 4 段才合并 main 并上传。
- 一次做好：不留占位按钮和半成品。规格没写清的小问题按最合理方式处理，记在 `PROGRESS.md`，不要停下来问。
- 正式版默认没有示例数据，只有默认标签；示例数据只在 Debug 构建且带启动参数 `-UseSampleData` 时出现（固定“现在”为 2026-12-04 09:42），正式版里没有这个开关。
- 构建和上传结果自己查看（`gh api repos/gosulove/me-schedule-ios/commits/<sha>/check-runs`），失败就修到通过。每段更新 `PROGRESS.md`、`SPEC_VERSION`。

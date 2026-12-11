---
description: MeatGame 仓库默认交付与 Git 推送规范
---

# 仓库交付规则

## 自动提交并推送到 `origin/main`

- **触发时机**：在本仓库完成任何代码、场景、资源或文档修改，且对应自动化测试/验证**全部通过**后，自动执行暂存、提交并推送到 GitHub `origin main`，无需再次等待“提交/推送”指令。
- **跳过条件**：纯问答/只读调研、用户明确要求暂不提交，或测试/构建尚未通过时，不自动提交推送。
- **执行步骤与安全约束**：
  1. 先运行 `git status --short` 复核变更范围，确认不包含 `.godot/` 缓存、临时日志、导出产物或任何敏感密钥。
  2. 若存在与本次任务无关的未跟踪大文件/参考素材，提交前先向用户确认是否纳入版本控制或加入 `.gitignore`。
  3. 使用简洁清晰的 Conventional Commit 提交信息（如 `feat: ...`、`fix: ...`、`docs: ...`、`refactor: ...`）。
  4. 推送至 `origin main`（严禁未经用户明确指令使用 `--force` 或改写已推送历史）。
  5. 若本机 Windows 环境因 Git 自带 `ssh.exe` 出现 `Host key verification failed`，优先确保使用系统 OpenSSH（`C:/Windows/System32/OpenSSH/ssh.exe`，配置到仓库局部 `core.sshCommand`），不得禁用 SSH 主机密钥校验。

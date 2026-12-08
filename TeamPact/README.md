# TeamPact

> 多人 + AI 协作的工程契约。

TeamPact 是一套面向 **Linux C 项目** 的工程规范模板，用来解决团队引入 AI 编程后的常见问题：上下文漂移、范围蔓延、测试被改绿、红区被误改、责任不清、规范与流水线脱节。

它不绑定具体 AI 工具，Claude Code、Cursor、Codex、Copilot 均可使用。规则只有一个入口：[AGENTS.md](AGENTS.md)。

## 解决什么问题

| 常见问题 | TeamPact 的做法 |
| --- | --- |
| 需求没写清就开工 | 先建 `docs/changes/` 三件套，验收标准必须可判定（2.1 / 2.2） |
| AI 越改越多 | `proposal.md` 强制填写「明确不做什么」，只改任务涉及文件（3.2 / 6.2） |
| 测试被改绿 | 禁止修改测试断言或验收标准迁就实现（6.1） |
| 红区被误改 | 分配器、协议、IPC、权限、闸门配置列为红区，AI 只读（第 7 节） |
| 流水线被顺手改 | 构建与 CI 配置变更必须单独提 MR（6.6） |
| 交接靠聊天记录 | `tasks.md` 记录进展，issue / MR / change 目录留痕（10.6 / 10.7） |
| 敏感数据进提示词 | 四级数据分级，明确本地与公有云 AI 的使用边界（12.1） |
| 规范与闸门两张皮 | 本地与 CI 共用 `scripts/check.sh`，同一份逻辑（1.2 / 8.5） |

## 五分钟上手

1. 读 [AGENTS.md](AGENTS.md) 的第 1、7、9 节，跑通 `./scripts/check.sh all`。
2. 认领 issue，建立变更目录：

   ```bash
   cp -r docs/changes/_template docs/changes/<issue>-<简述>
   ```

3. 填写 `proposal.md`、`acceptance.md`、`tasks.md`。其中「明确不做什么」为必填。
4. 从 `main` 切出 `feature/<issue>-<简述>`，按任务拆分实现，每个可验证单元立即提交。
5. 推送前运行：

   ```bash
   ./scripts/check.sh all
   ```

6. 按 MR 模板提交，逐条关联验收编号；reviewer 核对证据后合并。
7. 合并后把行为增量并入 `docs/specs/`，并把 change 目录移入 `docs/changes/archive/`。

## 核心流程

```text
issue 认领
  → change 三件套（为什么 / 做什么 / 不做什么 / 如何验收）
  → 分支与任务拆分
  → 测试先行
  → check.sh all
  → MR + review
  → 合并
  → docs/specs 更新 + change 归档
```

## 角色与任务分级

| 角色 | 认定方式 | 主要职责 |
| --- | --- | --- |
| 规范 owner | `CODEOWNERS` 中 `/AGENTS.md` | 维护规范与闸门，合并规范类 MR |
| 模块 owner | `CODEOWNERS` 对应路径 | 红区与核心模块审批 |
| change owner | issue assignee | 定义需求与验收、拆任务、验证、归档 |
| AI 操作者 | 发起 AI 会话并提交的人 | 提供上下文、逐行 review、对提交负责 |
| reviewer | 非 change owner 的工程师 | 按验收编号审 diff、复跑验证 |

| 级别 | 典型改动 | AI 角色 | 最低要求 |
| --- | --- | --- | --- |
| L1 | 文档、注释、格式、测试补充 | 可独立产出 | 1 人 review + `check.sh all` |
| L2 | 模块内业务逻辑、非红区重构 | 主导实现 | 新增测试 + 1 人 review + 涉及内存时 ASan |
| L3 | 红区、并发、协议、权限、构建与 CI | 仅辅助 | 人工主导 + owner 审批 + ASan + 双人 review |

## 目录结构

```text
TeamPact/
├── AGENTS.md                     # 唯一规范入口
├── CLAUDE.md                     # AI 工具指针，只指向 AGENTS.md
├── CODEOWNERS                    # 审批归属（使用前替换占位符）
├── .clang-format                 # 唯一格式配置
├── .clang-tidy                   # 唯一静态检查配置
├── .gitlab-ci.yml                # 与本地共用 check.sh 的闸门
├── .gitlab/merge_request_templates/default.md
├── docs/
│   ├── changes/
│   │   ├── _template/            # proposal / acceptance / tasks
│   │   └── archive/              # 已合并的变更（按需创建）
│   ├── specs/README.md           # 系统当前能力真源
│   ├── adr/README.md             # 决策记录模板与索引
│   └── ai-violations.md          # AI 违规记录
└── scripts/check.sh              # 本地与 CI 共用自检入口
```

## 质量闸门

| 命令 | 内容 | 何时必须通过 |
| --- | --- | --- |
| `./scripts/check.sh format` | clang-format 格式检查 | 每次推送 |
| `./scripts/check.sh static` | clang-tidy / cppcheck | 每次推送 |
| `./scripts/check.sh build` | CMake 构建 | 每次推送 |
| `./scripts/check.sh test` | ctest 单元测试 | 每次推送 |
| `./scripts/check.sh asan` | ASan + UBSan | 红区改动、涉及内存分配 |

CI 只在 MR 与默认分支运行，并额外检查：流水线与业务代码是否混在同一 MR、红区是否附 ASan 证据、源码改动是否关联变更目录。

## 引入到你的团队

1. 以本仓库为模板初始化项目，保留 `AGENTS.md` 的唯一规范地位。
2. 把 [CODEOWNERS](CODEOWNERS) 中的 `@REPLACE_ME_OWNER` 替换为真实用户或组。
3. 按项目实际目录调整红区路径（`AGENTS.md` 第 7 节与 `.gitlab-ci.yml` 的 policy 检查）。
4. 固定工具链版本，确保本地与 CI 使用同一镜像或同一版本。
5. 在 GitLab 保护分支开启：Pipelines must succeed、至少 1 人 approve、Code Owner Approval。
6. 新人从 L1 任务开始，前两个任务完成后再接 L2。

## 维护约定

- 只有规范 owner 可以合并 `AGENTS.md`，其他人通过 MR 提议（8.1）。
- 第 2–6 节规则总数上限 40 条，新增前先删除（8.2）。
- 每季度清理从未触发的规则；违规记录写入 `docs/ai-violations.md`（8.3 / 13.1）。
- 每月抽查 3 个 AI 参与 MR，确认「提交者能逐行解释」成立（13.3）。
- 规范、脚本、CI、模板与工具指针必须同步变更（8.5）。

## 文档索引

| 文档 | 用途 |
| --- | --- |
| [AGENTS.md](AGENTS.md) | 唯一规范入口，所有规则与编号 |
| [docs/specs/README.md](docs/specs/README.md) | 系统当前应有行为，按模块维护 |
| [docs/adr/README.md](docs/adr/README.md) | 技术决策记录模板与索引 |
| [docs/ai-violations.md](docs/ai-violations.md) | AI 违规记录 |
| [.gitlab/merge_request_templates/default.md](.gitlab/merge_request_templates/default.md) | MR 模板与自查、Reviewer 清单 |
| [scripts/check.sh](scripts/check.sh) | 一键自检脚本 |

# context-recap

[English](README.md) | 简体中文

## 概述

`context-recap` 是一个面向 DSH（DeepSeek Harness）的轻量级会话摘要技能。在每次实质性回答结束时，它会自动将本轮的核心信息（目标、进度、下一步）整理为一张结构化**卡片**，写入工作区内的 `.context-recap/<会话标识>.md`。

卡片是任务看板的数据源，写入后**不会在对话中额外展示**——既不主动弹出侧边栏，也不会在回答正文里插入摘要文本或回执提示。需要查看进度时，随时打开右侧栏的「看板」标签页即可。

卡片顶部的 frontmatter 使所有摘要支持自动聚合：按需运行 `scripts/board.mjs`，即可将全部**未归档**会话的卡片汇总生成 `.context-recap/BOARD.md` 全局看板，并按「阻塞 → 进行中 → 已完成 → 缺卡片」分组排序，让你一眼掌握当前并行推进的所有任务。卡片与看板均保存在本地磁盘，**不占用任何模型上下文（Token）**。

## 预览

<img src="docs/images/board.png" width="420" alt="右侧栏看板，按状态分组">

*右侧栏看板示意图 —— 图中会话数据为合成示例，非真实工作区截图。*

## 工作原理

每次实质性回答结束时，技能会自动执行以下两步：

1. **获取会话标识**：读取环境变量 `DSH_SESSION_ID`（形如 `session-85a54419-3338-…`）。每个会话仅读取一次并缓存；若无法获取则降级为 `_unknown.md`。
2. **写入摘要卡片**：在工作区根目录下创建或更新 `.context-recap/<会话标识>.md`，顶部为 YAML frontmatter，正文包含三个核心段落（不超过 10 行）。若卡片已存在，仅对变动字段和段落做**增量更新**，不整篇重写。由于路径按会话隔离，同一工作区内并行运行的多个 Agent 互不覆盖。

**零界面打扰**：执行过程中不调用 `sidebar_open`，也不在正文中输出摘要或回执——卡片写入即自动同步至看板。

## 卡片格式

````markdown
---
session: session-85a54419-3338-4ce4-a218-49af2136486f
title: 给 context-recap 加全局看板
status: doing
updated: 2026-11-19 12:30
next: 改完文档后重装技能验证
blocked_on:
---

## 目标
一句话说明要达成的目标及完成标准。

## 进度
- 已完成：关键结论（附具体数字、路径或报错原文）。
- 未完成：当前卡点或缺失项。

## 下一步
一到两条具体可执行动作。
````

卡片在编辑器里长这样 —— 顶部 frontmatter，下面三段正文：

![卡片文件](docs/images/card.png)

| 字段         | 必填 | 说明                                                         |
| ------------ | ---- | ------------------------------------------------------------ |
| `session`    | 是   | 会话标识，与文件名保持一致                                   |
| `title`      | 是   | 一句话任务标题，≤ 30 字                                      |
| `status`     | 是   | `doing`（进行中）/ `blocked`（受阻）/ `done`（已完成但未归档） |
| `updated`    | 是   | 本地时间 `YYYY-MM-DD HH:mm`，看板据此排序                    |
| `next`       | 否   | 一句话描述下一步动作                                         |
| `blocked_on` | 否   | 当 `status: blocked` 时的具体阻塞原因                        |

**编写约束：**

1. 正文默认使用中文，**不超过 10 行**（不含 frontmatter），语句简练，可使用列表；仅当背景动机不够直观时，补充一行 `## 为什么`。
2. 坚持客观陈述：保留具体数据、文件路径和报错原文，避免主观形容词。
3. 目标必须可验证（例如「跑通 X 并输出 Y」），避免模糊表述（例如「优化 X 体验」）。
4. 卡片已存在时执行增量更新；**单次写入即可**，无需读取回检。

## 看板

卡片分散在各个工作区中，看板负责将它们汇总为全局视图。

### 命令行快照（`board.mjs`）

按需运行聚合脚本：

```powershell
node "$env:USERPROFILE\.dsh\skills\context-recap\scripts\board.mjs"
```

脚本在本地完成以下四步，全程不调用任何大模型：

1. 读取 `~/.dsh/storages/workspace.json`，筛选出所有**未归档**会话（排除 `archivedSessionIds`）；
2. 扫描各工作区下的 `<workspace.path>\.context-recap\<会话标识>.md` 卡片；
3. 按 `⛔ 阻塞 → ▶ 进行中（按 updated 倒序，超 3 天未更新标记「已 N 天未动」）→ ⏸ 已完成未归档 → ❓ 缺卡片` 分组排序；
4. 生成 `<当前目录>\.context-recap\BOARD.md` 并输出内容。脚本本身不打开侧边栏；需要时由 Agent 再调用 `sidebar_open` 显示（标题为「会话看板」）。

![命令行快照](docs/images/cli.png)

**常用参数：**

| 参数                            | 说明                                                         |
| ------------------------------- | ------------------------------------------------------------ |
| `--all`                         | 展开默认折叠的会话（超过 14 天且无卡片的会话、空会话、仅有一两句话的会话默认折叠为一行统计） |
| `--json`                        | 输出 JSON 格式数据（供脚本调用），不写入文件                 |
| `--no-write`                    | 仅在终端打印结果，不生成 `BOARD.md` 文件                     |
| `--days N` / `--missing-days N` | 自定义「不活跃标记」与「自动折叠」的天数阈值                 |
| `--home PATH` / `--out PATH`    | 自定义 `~/.dsh` 数据目录或 `BOARD.md` 输出路径               |

*注：对于缺少卡片的会话，看板不会凭空编造摘要，而是读取会话日志的最后修改时间（mtime）作为活跃度参考，并提示前往对应会话补充卡片。*

### 右侧栏常驻看板（内置插件）

本仓库根目录本身即为一个 DSH 插件包（Bundle），安装后可在右侧栏提供实时交互看板：

- **安装**：打开 DSH 的 **Plugins** 页面 → 点击 **Add plugin**，填入仓库地址 `https://github.com/856tangbin/context-recap`（或选择本地仓库根目录），安装后刷新页面即可；也可通过 `plugin_manager` 调用 `install_bundle` 安装。
- **使用**：进入会话时右侧栏会自动切到「看板」；若已打开其它文件标签，看板会被置前。双击任意卡片跳转对应会话，右上角「刷新」强制重读。
- **数据源**：与 `board.mjs` 同源——读取各工作区的 `.context-recap/<会话标识>.md`，并通过 DSH 工作区注册表（`useWorkspaces()` 的 `sessionIds` 与 `archivedSessionIds`）判断未归档；不直接读 `workspace.json`，不写文件，也不调用 LLM。
- **分组与折叠**：阻塞 → 进行中 → 定时任务 → 已完成；没有卡片的会话不展示；已完成与定时任务默认折叠，打开对应会话时自动展开，也可点组上方按钮切换。
- **索引分发**：仓库内 `market/index.json` 是 format 1 插件索引，托管到任意 HTTPS 地址后，在 **Plugins → Discover → Add index source** 填入该 URL 即可分发给他人（详见 `market/README.md`）。
- **对比取舍**：CLI 脚本适合生成静态 `BOARD.md` 快照（便于 Git 提交或外部工具读取）；插件提供常驻视图，打开或切换会话时读取卡片（缓存 15 秒，刷新按钮强制重读）。

## 触发条件

- **摘要卡片**：默认在每次实质性回答结束时自动更新，**不弹侧边栏、正文不输出摘要**。遇到纯寒暄、单步确认、尚未收尾的中间步骤，或用户明确要求省略时，静默跳过且不做额外说明。
- **全局看板**：侧边栏插件在打开或切换会话时读取卡片（缓存 15 秒）；`BOARD.md` 快照脚本仅在用户主动询问全局进度（如「我现在都在忙什么」「查看所有会话」「打开全局看板」）时按需执行，不作为后台常驻进程，也不会每轮运行。

## 安装

### 方式零：仅安装插件（最简推荐）

在 DSH 的 **Plugins** 页面点击 **Add plugin** 填入仓库地址（或选择本地仓库目录），也可使用 `plugin_manager` 的 `install_bundle` 指向仓库根目录：

```powershell
git clone https://github.com/856tangbin/context-recap.git
# 在 Plugins 页面点击 Add plugin 并输入：
# https://github.com/856tangbin/context-recap（或直接选择本地的 context-recap 目录）
```

插件已内置技能文件（`skill/SKILL.md`）与收尾规则（系统提示段），启用后无需运行安装脚本，也无需修改 `~/.dsh/AGENTS.md`。*(注：内嵌版技能不包含 `scripts/board.mjs`；如需生成 `BOARD.md` 快照，仍可直接运行本地仓库中的脚本。)*

### 方式一：运行安装脚本（文件技能 + 全局指令）

```powershell
# Windows
git clone https://github.com/856tangbin/context-recap.git
cd context-recap
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -GlobalInstruction
```

```sh
# macOS / Linux
git clone https://github.com/856tangbin/context-recap.git
cd context-recap
sh install.sh --global-instruction
```

脚本会将 `SKILL.md`、`references/` 和 `scripts/` 复制到 `~/.dsh/skills/context-recap/`，并将全局指令区块安全合并至 `~/.dsh/AGENTS.md`（支持幂等操作，可放心重复执行）。

### 方式二：手动安装

1. 将 `SKILL.md`、`references/` 和 `scripts/` 复制到 `~/.dsh/skills/context-recap/`；
2. 将 `AGENTS.md.template` 的内容追加到 `~/.dsh/AGENTS.md` 末尾。

### 安装验证

1. 新建一个会话并提交一项实质性任务；
2. 检查工作区内是否生成了包含 frontmatter 的 `.context-recap/<会话标识>.md`，同时确认回答正文干净无摘要文本、未弹出侧边栏；
3. 让助手「查看全局进度」以验证 `.context-recap/BOARD.md` 是否正常生成并分组；若已安装插件，刷新页面后即可在右侧栏看到「看板」标签页。

## 运行机制

本工具的行为由三个可独立或组合使用的组件协同支撑：

| 组件               | 位置                                                     | 职责                                                         |
| ------------------ | -------------------------------------------------------- | ------------------------------------------------------------ |
| **插件包（推荐）** | 仓库根目录（通过 `Add plugin` 或 `install_bundle` 安装） | 提供右侧栏「看板」界面；通过 Host 入口注册内嵌技能与收尾规则 |
| **文件技能**       | `~/.dsh/skills/context-recap/SKILL.md`                   | 定义具体执行步骤、卡片格式规范、看板命令及运行边界           |
| **全局指令**       | `~/.dsh/AGENTS.md` 中的标记区块                          | 将生成摘要设为默认行为，确保每轮对话稳定触发                 |

安装插件后，Host 入口 `index.js` 会通过 `ctx.skills.register` 注册内嵌技能，并通过 `ctx.systemPrompt.section` 注入收尾规则；若检测到 `~/.dsh/AGENTS.md` 中已存在 `<!-- context-recap:begin -->` 区块，插件会自动跳过提示段注入，避免重复消耗 Token。当本地存在文件技能时，其优先级高于内嵌版。

**为何需要强制触发规则**：DSH 默认仅将技能的名称与简介注入系统提示，是否调用完全由模型自主决定。实测表明，即便 `context-recap` 已在技能列表中，模型在连续多轮对话中仍可能完全不调用它。因此，必须借助插件提示段或全局指令区块施加明确的约束，以确保每轮稳定执行。

全局指令区块由 `<!-- context-recap:begin -->` 和 `<!-- context-recap:end -->` 包裹。安装脚本在更新时会精准替换该区块而非重复追加；删除该区块即可停用全局指令触发。

## 依赖与降级策略

- **侧边栏调用**：生成卡片时**绝不调用** `sidebar_open`；仅在按需生成 `BOARD.md` 快照时才会用它打开看板（需使用 DSH 内置侧边栏功能，并在设置中开启「模型可在侧边栏打开文件」）。

- **Node.js 环境**：运行 `board.mjs` 需要环境变量 `PATH` 中包含 `node`。若未单独安装 Node.js，可直接借用 DSH 内置的 Electron 运行：

  ```powershell
  $env:ELECTRON_RUN_AS_NODE='1'; & $env:DSH_NODE_EXECUTABLE <board.mjs 的路径>
  ```

- **工作区元数据**：`board.mjs` 读取 `~/.dsh/storages/workspace.json`（兼容 `tables.workspaces` 与 `global.workspaces` 两种数据结构）。文件缺失或不可读时脚本会带错误信息退出（`找不到 …`），卡片写入不受影响；可改用 `--home PATH` 指向正确的 DSH 数据目录。

- **只读工作区处理**：若当前工作区不可写（如只读权限或沙箱拦截），模型仅在回复中简短提示一次，不会陷入死循环重试。

- **会话标识缺失处理**：若 Shell 不可用导致无法读取 `DSH_SESSION_ID`，卡片将直接写入 `.context-recap/_unknown.md`，不再重试。

## 适用范围与约束

- **仅作过程产物**：卡片属于工作过程记录，而非最终交付物，切勿使用 `present` 展示，也不要为其单独建立复杂目录结构。
- **禁止手改看板**：`.context-recap/BOARD.md` 为脚本自动生成文件，请勿手动编辑；修改卡片后重新运行脚本即可刷新。
- **归档不等于删除**：会话归档后，其对应的卡片文件仍保留在磁盘上，仅从全局看板视图中移除。
- **Git 忽略提示**：在 Git 仓库中首次创建 `.context-recap/` 目录时，模型会提示一次将其加入 `.gitignore`。
- **版本要求**：需使用支持 `AGENTS.md` 全局指令与自定义技能目录的 DSH 版本。
- **项目级定制**：若只想在单个项目中启用此功能，可将 `AGENTS.md.template` 复制为该项目根目录下的 `AGENTS.md`。*(模板保留 `.template` 后缀是为了防止本仓库被克隆进工作区时，被 DSH 误识别为目录级指令而自动加载。)*

## 性能与开销

- **单次实质性回答**：正文零冗余 Token 输出、仅一次增量文件写入、无侧边栏弹窗，每个会话仅需执行一次读取 `DSH_SESSION_ID` 的 Shell 命令（结果缓存复用）。
- **全局看板**：右侧栏插件仅在打开标签页时读取本地卡片与 JSON 数据，无任何网络请求或 LLM 调用；`BOARD.md` 快照仅在主动查询时按需生成。
- **零上下文占用**：所有卡片与看板数据均存储在本地磁盘，不进入模型对话上下文。

## 目录结构

```text
package.json                插件清单：声明 bundle patch、client 入口、导出与文件白名单
index.js                    Host 端入口：注册内嵌技能与系统提示收尾规则
client.js                   Client 端入口：渲染右侧栏「看板」页面
cordis.patch.yml            将插件挂载至 Cordis profile 的配置文件
locale/{zh,en}.json         插件名称、描述与详情入口（面板界面文案在 client.js 中）
icon.svg                    插件图标
skill/SKILL.md              内嵌版技能定义（供插件注册使用）
docs/                       详细架构文档（DETAIL.md）与插件技术说明
docs/images/                本 README 使用的示意图（合成渲染，不含真实会话数据）
SKILL.md                    独立文件技能定义
AGENTS.md.template          全局 / 项目级指令模板
references/recap-format.md  卡片模板、正反例及旧版卡片兼容说明
scripts/board.mjs           聚合脚本：读取未归档会话 → 扫描卡片 → 生成 BOARD.md
install.ps1                 Windows 一键安装脚本
install.sh                  macOS / Linux 一键安装脚本
README.md                   英文文档（默认）
README.zh-CN.md             简体中文文档
```

## 维护说明

- **文件编码**：`SKILL.md`、`AGENTS.md.template`、`references/*.md` 和 `scripts/*.mjs` 必须保存为 **UTF-8（无 BOM）** 编码。
- **PowerShell 脚本编码**：`install.ps1` 包含中文字符，必须保存为 **UTF-8 with BOM** 编码。Windows PowerShell 5.1 默认按 ANSI 解码无 BOM 的 UTF-8 文件，会导致成对的 GBK 字节吞掉行尾引号与换行符，引发语法错误。
- **换行符规范**：`install.sh` 必须保持 **LF** 换行符（已通过 `.gitattributes` 锁定）。
- **脚本执行策略**：安装脚本未经过数字签名，Windows 下请使用 `powershell -NoProfile -ExecutionPolicy Bypass -File` 执行。
- **备份目录位置**：任何备份文件夹必须放在 `skills/` 目录之外，因为 DSH 会将 `skills/` 下的每个子目录都识别为独立技能。

## 更新日志

- **`v0.1.0`**：初始版本，结合技能与全局指令实现摘要功能，将摘要写入工作区并在侧边栏展示。
- **`v0.2.0`**：精简仓库结构为单一技能目录，移除插件式分层，统一卡片存储路径为 `.context-recap/<DSH_SESSION_ID>.md`。
- **`v0.3.0`**：改为在回答末尾以行内引用块输出摘要，移除侧边栏弹窗、文件写入及全部外部依赖。
- **`v0.4.0`**：恢复文件写入方案（`.context-recap/<会话标识>.md`），改用 DSH 内置 `sidebar_open` 展示以保持回答正文纯净，并补充 Shell、侧边栏及只读工作区的降级策略。
- **`v0.5.0`**：为卡片引入 YAML frontmatter（`title` / `status` / `updated` / `next` / `blocked_on`）并支持增量更新；新增 `scripts/board.mjs` 聚合未归档会话生成 `BOARD.md` 看板（兼容解析旧版卡片）；安装脚本同步打包 `scripts/`。
- **`v0.6.0`**：确立看板为唯一展示界面——取消自动弹出侧边栏与正文摘要；卡片正文精简为「目标 / 进度 / 下一步」三段（10 行以内）；默认折叠空会话与单轮会话（支持 `--all` 展开）；随仓库发布右侧栏常驻看板插件。
- **`v0.6.1`**：完善看板视觉与交互——点线时间轴列表、进行中（绿）/ 已完成（灰）渐变卡片底色、运行中状态动画、双击跳转会话、当前会话高亮、「已完成」分组可折叠、隐藏无卡片会话。
- **`v0.6.2`**：进行中改为翠绿 `#12aa52`；已完成组的折叠改为跟随当前会话（看进行中折叠、看已完成自动展开，去掉持久化与跨实例同步）；移除已完成行内的状态标签。
- **`v0.6.3`**：新增「定时任务」分组（浅青 `#66b3c0`，默认折叠、进入定时会话自动展开）；重新设计插件图标（点线时间轴）；修复打开定时会话时已完成组被误展开的问题。
- **`v0.7.0`**：实现插件自包含——通过 `ctx.skills.register` 注册 `skill/SKILL.md`，通过 `ctx.systemPrompt.section` 注入收尾规则（检测到 `AGENTS.md` 区块时自动跳过），实现单插件开箱即用，文件技能与安装脚本转为可选项。
- **`v0.8.0`**：将插件升级至仓库根目录——通过根目录 `package.json` 声明 bundle，支持在 `Add plugin` 中直接填写仓库地址安装，无需指定子目录。

## 许可证

MIT

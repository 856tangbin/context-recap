# 插件索引（market/index.json）

这是 `context-recap` 的 [DSH 插件索引](https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/user/guide/plugin-market.md)，格式为 `format: 1`。DSH 的 **Discover** 页可以添加任意 HTTPS 索引源，用户添加后即可看到并安装本插件。

## 使用

1. 在 DSH 中启用实验性 bundle「Custom plugin indexes」（`@deepseek-ai/dsh-experimental-plugin-market-bundle`）。
2. 打开 **Plugins → Discover → Add index source**。
3. 填入本文件的 HTTPS 地址，例如：
   `https://raw.githubusercontent.com/856tangbin/context-recap/main/market/index.json`
4. 在 Discover 里点装 `context-recap`，随后刷新页面。

索引里的 `source` 指向 git commit，因此**不依赖 npm 发布**；用户安装时 DSH 会拉取对应 commit。

## 发布新版本

1. 在 `index.json` 的 `versions` 数组**头部**插入新版本：
   - `version`：与 `package.json` 一致（如 `0.8.1`）
   - `publishTimestamp`：ISO 8601 UTC（如 `2026-12-01T10:00:00Z`）
   - `source.commit`：该版本 tag 指向的完整 commit hash（`git rev-parse 'v0.8.1^{}'`）
2. 提交并推送；Discover 会重新拉取索引。

## 校验规则（DSH 侧）

- 根节点必须有 `format: 1` 且 `title` 含 `en`（可再带 `zh` 等其它语言）。
- 索引文件 ≤ 128 MiB、UTF-8、HTTP 2xx 且不能重定向；跨源图标必须 https。
- 图标可用相对路径（相对索引 URL 解析）、https 绝对地址，或 ≤32 KiB 的内联 data URL。
- DSH 只校验结构，不核验内容声明。

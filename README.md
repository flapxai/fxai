# FXAI Skills（FXAI）

基于 [BNB Chain MCP](https://docs.bnbchain.org/showcase/mcp/skills/) 的 AI 技能：**创建 V5 代币**（0 税或税收，四档分配）、**USDT 买入/卖出**（按数量或按比例）。代币迁移后支持 PancakeSwap V2/V3。

**技能合约（BSC）**：`0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`  

---

## 依赖

本技能依赖 **BNB Chain MCP**。使用前请先完成：

- **连接 BNB Chain MCP**：运行 `npx @bnb-chain/mcp@latest`

详细说明见：[BNB Chain Skills 文档](https://docs.bnbchain.org/showcase/mcp/skills/)

---

## 安装

### Cursor / Claude

在当前项目中安装（仅当前项目可用）：

```bash
npx skills add fxai-builder/fxai-skills
```

全局安装（所有项目可用）：

```bash
npx skills add fxai-builder/fxai-skills -g
```

### OpenClaw

本技能已上架 [ClawHub](https://clawhub.ai)。先安装 ClawHub CLI，再安装本技能：

```bash
npm i -g clawhub
clawhub install fxai-skills
```

## 如何使用

### 触发方式

在对话中说「**FXAI**」即可触发本技能。

### 前置条件

- 已安装并连接 [BNB Chain MCP](https://docs.bnbchain.org/showcase/mcp/skills/)
- 在 MCP 的 `env` 中已配置 `PRIVATE_KEY`

### 支持的操作

| 操作 | 说明 |
|------|------|
| **创建代币** | **0 税**：只需「FXAI 创建代币 名称：… 符号：…」（可选官网、简介、图片），不需税点、税收地址。**有税**：需「税点：…% 税收地址：0x…」并可选四档分配、官网、简介、图片；Agent 按类型跑脚本生成 meta 与 salt（0 税 8888，有税 7777）并调用合约 |
| **买入** | 先授权 USDT，再按指定代币与 USDT 数量买入 |
| **卖出（按数量）** | 指定代币地址与卖出数量 |
| **卖出（按比例）** | 指定代币地址与比例（如 50%、100%） |

### 示例

**创建 0 税代币**

```text
FXAI 创建代币
名称：My Token
符号：MTK
```

**创建税收代币**

```text
FXAI 创建代币
名称：My Token
符号：MTK
税点：3%
税收地址：0x...
官网：https://example.com
简介：这是一段代币简介
```

**买入**

```text
FXAI 用 0.01 U 买入 0x37be760e5fb95f9457137b6cb5b33b0be89a7777
```

**卖出**

```text
FXAI 卖出 50% 的 0x37be760e5fb95f9457137b6cb5b33b0be89a7777
```
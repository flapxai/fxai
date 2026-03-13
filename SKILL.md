---
name: fxai-skill
displayName: FXAI
version: 1.8.1
description: 创建 V5 代币（0 税或税收，四档分配）；USDT 买入、按数量或按比例卖出。说「FXAI」触发。依赖 BNB Chain MCP。
---

# FXAI：创建代币与 USDT 买卖

当用户输入「**FXAI**」时触发本技能。技能通过 FlapSkill 合约支持以下能力：
- 创建 V5 代币（0 税或税收，税收模式支持营销/持币分红/回购销毁/LP 回流四档分配）
- 使用 USDT 买入目标代币
- 按数量或按仓位比例卖出代币

交易路径由 Portal 或 PancakeSwap 完成，最终资产（代币/USDT）返回调用者地址。

**USDT（BSC）**：`0x55d398326f99059fF775485246999027B3197955`  
**前置要求**：已配置 [BNB Chain MCP](https://docs.bnbchain.org/showcase/mcp/skills/) 且 `env` 中存在 `PRIVATE_KEY`。

---

## 1. 合约接口

**FlapSkill 合约地址**：`0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`

### 创建代币 `createToken`

- **函数签名**：`createToken(string _name, string _symbol, string _meta, address _feeTo, bytes32 _salt, uint16 _taxRate, uint16 _mktBps, uint16 _dividendBps, uint16 _deflationBps, uint16 _lpBps, uint256 _minimumShareBalance) external returns (address token)`
- **作用**：通过 Portal 创建 V5 代币。
- **规则**：
  - 0 税：`_taxRate=0`，不校验四档分配；`salt` 必须匹配 8888 尾号（`node scripts/find-vanity-salt.js 8888`）。
  - 有税：`_taxRate` 范围 1–1000（例如 300=3%）；`_mktBps + _dividendBps + _deflationBps + _lpBps = 10000`；`salt` 必须匹配 7777 尾号（全营销用 `7777`，四档分配用 `7777 v2`）。
  - 若 `_dividendBps > 0`，`_minimumShareBalance` 需 >= `10_000 ether`；未提供时默认 `10_000 ether`。
- **补充**：`_salt` 必须是 bytes32（`0x` + 64 hex），每次创建应使用新 salt。创建流程本身无需额外 approve。

### 买入 `buyTokens`

- **函数签名**：`buyTokens(address _token, uint256 _usdtAmount) external`
- **作用**：从调用者扣除 `_usdtAmount`（18 位精度 USDT）并买入 `_token`，代币发回调用者。
- **前置**：先对 FlapSkill 合约完成 USDT 授权。

### 卖出（按数量）`sellTokens`

- **函数签名**：`sellTokens(address _token, uint256 _tokenAmount) external`
- **作用**：卖出指定数量代币并换回 USDT（无滑点保护）。
- **前置**：先授权 `_tokenAmount`（或更大额度）给 FlapSkill。

### 卖出（按比例）`sellTokensByPercent`

- **函数签名**：`sellTokensByPercent(address _token, uint256 _percentBps) external`
- **作用**：按当前持仓比例卖出（无滑点保护）。
- **比例基点**：`10000=100%`，`5000=50%`，`1000=10%`。
- **前置**：先授权足够代币给 FlapSkill（建议覆盖目标比例或直接较大额度）。

---

## 2. 创建代币：BNB Chain MCP 调用

### 2.1 先生成 `_meta` 与 `_salt`

由 Agent 在技能目录执行脚本生成，并填入 `createToken` 参数：

- `scripts/upload-token-meta.js`
- `scripts/find-vanity-salt.js`

若依赖未安装，先执行 `npm install`。

- 上传元数据（有官网/简介/图片时）：
  - `node scripts/upload-token-meta.js <图片路径> "<简介>" "<官网>" [twitter] [telegram]`
- 计算 salt：
  - 0 税：`node scripts/find-vanity-salt.js 8888`
  - 有税：`node scripts/find-vanity-salt.js 7777`（全营销）或 `node scripts/find-vanity-salt.js 7777 v2`（四档）

### 2.2 调用 `createToken`

使用 `write_contract`：

- `contractAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `abi`: createToken ABI（见 [references/contract-abi.md](references/contract-abi.md)）
- `functionName`: `"createToken"`
- `args`: `[_name, _symbol, _meta, _feeTo, _salt, _taxRate, _mktBps, _dividendBps, _deflationBps, _lpBps, _minimumShareBalance]`
- `network`: `bsc`

---

## 3. 买入：BNB Chain MCP 调用

### 3.1 先授权 USDT（approve）

- `tokenAddress`: `0x55d398326f99059fF775485246999027B3197955`
- `spenderAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `amount`: USDT 数量（人类可读，例如 `"0.01"`）
- `network`: `bsc`

### 3.2 再调用 `buyTokens`

- `contractAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `abi`: buyTokens ABI（见 [references/contract-abi.md](references/contract-abi.md)）
- `functionName`: `"buyTokens"`
- `args`: `[_token, _usdtAmount]`（USDT 最小单位，18 位）
- `network`: `bsc`

---

## 4. 卖出（按数量）：BNB Chain MCP 调用

### 4.1 先授权代币（approve）

- `tokenAddress`: 目标代币地址
- `spenderAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `amount`: 卖出数量（>= 本次 `_tokenAmount`）
- `network`: `bsc`

### 4.2 再调用 `sellTokens`

- `contractAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `abi`: sellTokens ABI（见 [references/contract-abi.md](references/contract-abi.md)）
- `functionName`: `"sellTokens"`
- `args`: `[_token, _tokenAmount]`
- `network`: `bsc`

---

## 5. 卖出（按比例）：BNB Chain MCP 调用

### 5.1 可选：先查余额

- 可先调用 `get_erc20_balance` 查看当前持仓，便于确认比例对应数量。

### 5.2 授权代币（approve）

- `tokenAddress`: 目标代币地址
- `spenderAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `amount`: 建议覆盖目标卖出数量，或直接给较大额度
- `network`: `bsc`

### 5.3 调用 `sellTokensByPercent`

- `contractAddress`: `0x56E661A6a7eEc17C271A42E9a8b6A0c1B5D53aDD`
- `abi`: sellTokensByPercent ABI（见 [references/contract-abi.md](references/contract-abi.md)）
- `functionName`: `"sellTokensByPercent"`
- `args`: `[_token, _percentBps]`
- `network`: `bsc`

---

## 6. 快速流程

- 创建：确认税收模式 -> 生成 `_meta/_salt` -> `write_contract(createToken)`
- 买入：`approve USDT` -> `write_contract(buyTokens)`
- 卖出数量：`approve token` -> `write_contract(sellTokens)`
- 卖出比例：可选先查余额 -> `approve token` -> `write_contract(sellTokensByPercent)`

发送交易前，统一再次确认：合约地址、代币地址、金额或比例。

---

## 7. 参考

- ABI 与调用细节：[references/contract-abi.md](references/contract-abi.md)
- 脚本：`scripts/upload-token-meta.js`、`scripts/find-vanity-salt.js`
- BNB Chain MCP: [BNB Chain Skills](https://docs.bnbchain.org/showcase/mcp/skills/)

# OpenClaw Discord WebSocket 代理补丁

## 问题描述

OpenClaw Gateway 在使用 Discord 集成时，如果网络环境不支持 IPv6，会出现连接超时错误：

```
[discord] gateway error: Error: connect ETIMEDOUT 2a03:2880:f10c:83:face:b00c:0:25de:443
```

这是因为 Discord Gateway 使用 WebSocket 连接，而 `@buape/carbon` 库的 WebSocket 连接不支持代理。

## 解决方案

本补丁修改 `@buape/carbon` 的 `GatewayPlugin.js` 文件，让 Discord WebSocket 连接支持通过 `OPENCLAW_PROXY` 环境变量使用代理。

## 使用方法

### 自动应用补丁

```bash
cd /Users/luojianfeng/clawdbot-tools/openclaw-patches
chmod +x apply-discord-proxy-patch.sh
./apply-discord-proxy-patch.sh
```

### 手动应用补丁

1. **安装依赖**

```bash
cd ~/.npm-global/lib/node_modules/openclaw
npm install https-proxy-agent
```

2. **修改文件**

编辑文件：`~/.npm-global/lib/node_modules/openclaw/node_modules/@buape/carbon/dist/src/plugins/gateway/GatewayPlugin.js`

在文件开头添加导入：

```javascript
import { HttpsProxyAgent } from "https-proxy-agent";
```

找到 `createWebSocket` 方法，替换为：

```javascript
createWebSocket(url) {
    if (!url) {
        throw new Error("Gateway URL is required");
    }
    // 使用代理支持 Discord WebSocket
    const proxyUrl = process.env.OPENCLAW_PROXY || process.env.https_proxy || process.env.HTTPS_PROXY;
    if (proxyUrl) {
        try {
            const agent = new HttpsProxyAgent(proxyUrl);
            console.log(`[discord-proxy] Using proxy for WebSocket: ${proxyUrl}`);
            return new WebSocket(url, { agent });
        } catch (e) {
            console.error(`[discord-proxy] Failed to use proxy: ${e.message}`);
        }
    }
    return new WebSocket(url);
}
```

3. **重启 Gateway**

```bash
openclaw gateway restart
```

4. **验证**

查看日志确认代理生效：

```bash
tail -f ~/.openclaw/logs/gateway.log | grep discord-proxy
```

应该看到：

```
[discord-proxy] Using proxy for WebSocket: http://127.0.0.1:7897
[discord] logged in to discord as 1467250472183271518
```

## 注意事项

⚠️ **重要**：如果运行 `npm update` 或重新安装 `openclaw`，补丁会被覆盖，需要重新应用。

## 修改的文件

- `~/.npm-global/lib/node_modules/openclaw/node_modules/@buape/carbon/dist/src/plugins/gateway/GatewayPlugin.js`

## 备份

脚本会自动创建备份文件：

```
~/.npm-global/lib/node_modules/openclaw/node_modules/@buape/carbon/dist/src/plugins/gateway/GatewayPlugin.js.backup.YYYYMMDD_HHMMSS
```

## 环境变量

补丁会按以下优先级查找代理配置：

1. `OPENCLAW_PROXY`
2. `https_proxy`
3. `HTTPS_PROXY`

## 测试环境

- macOS Darwin 24.4.0
- OpenClaw v2026.1.29
- @buape/carbon v0.14.0
- Node.js v23.x

## 作者

补丁由 Claude Code 协助创建，用于解决 OpenClaw Discord 集成的 IPv6 超时问题。

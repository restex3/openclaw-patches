#!/bin/bash

# OpenClaw Discord WebSocket 代理补丁应用脚本
# 用途：让 Discord WebSocket 连接支持通过代理访问，解决 IPv6 超时问题

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== OpenClaw Discord WebSocket 代理补丁 ===${NC}"
echo ""

# 检查 OpenClaw 安装路径
OPENCLAW_PATH="$HOME/.npm-global/lib/node_modules/openclaw"
GATEWAY_PLUGIN="$OPENCLAW_PATH/node_modules/@buape/carbon/dist/src/plugins/gateway/GatewayPlugin.js"

if [ ! -f "$GATEWAY_PLUGIN" ]; then
    echo -e "${RED}错误: 找不到 GatewayPlugin.js${NC}"
    echo "路径: $GATEWAY_PLUGIN"
    exit 1
fi

echo -e "${BLUE}找到 GatewayPlugin.js${NC}"
echo "路径: $GATEWAY_PLUGIN"
echo ""

# 检查是否已经打过补丁
if grep -q "discord-proxy" "$GATEWAY_PLUGIN"; then
    echo -e "${YELLOW}补丁已经应用过了${NC}"
    exit 0
fi

# 备份原文件
BACKUP_FILE="${GATEWAY_PLUGIN}.backup.$(date +%Y%m%d_%H%M%S)"
cp "$GATEWAY_PLUGIN" "$BACKUP_FILE"
echo -e "${GREEN}已备份到: $BACKUP_FILE${NC}"
echo ""

# 1. 检查并安装 https-proxy-agent
echo -e "${BLUE}检查依赖: https-proxy-agent${NC}"
cd "$OPENCLAW_PATH"
if ! npm list https-proxy-agent > /dev/null 2>&1; then
    echo "安装 https-proxy-agent..."
    npm install https-proxy-agent
else
    echo -e "${GREEN}https-proxy-agent 已安装${NC}"
fi
echo ""

# 2. 添加 import 语句
echo -e "${BLUE}步骤 1: 添加 HttpsProxyAgent 导入${NC}"
sed -i.tmp '2a\
import { HttpsProxyAgent } from "https-proxy-agent";
' "$GATEWAY_PLUGIN"
rm "${GATEWAY_PLUGIN}.tmp"
echo -e "${GREEN}✓ 导入已添加${NC}"
echo ""

# 3. 替换 createWebSocket 方法
echo -e "${BLUE}步骤 2: 修改 createWebSocket 方法${NC}"

# 使用 perl 进行多行替换（macOS 兼容）
perl -i -pe 'BEGIN{undef $/;} s/    createWebSocket\(url\) \{\n        if \(!url\) \{\n            throw new Error\("Gateway URL is required"\);\n        \}\n        return new WebSocket\(url\);\n    \}/    createWebSocket(url) {\n        if (!url) {\n            throw new Error("Gateway URL is required");\n        }\n        \/\/ 使用代理支持 Discord WebSocket\n        const proxyUrl = process.env.OPENCLAW_PROXY || process.env.https_proxy || process.env.HTTPS_PROXY;\n        if (proxyUrl) {\n            try {\n                const agent = new HttpsProxyAgent(proxyUrl);\n                console.log(`[discord-proxy] Using proxy for WebSocket: ${proxyUrl}`);\n                return new WebSocket(url, { agent });\n            } catch (e) {\n                console.error(`[discord-proxy] Failed to use proxy: ${e.message}`);\n            }\n        }\n        return new WebSocket(url);\n    }/smg' "$GATEWAY_PLUGIN"

echo -e "${GREEN}✓ createWebSocket 方法已修改${NC}"
echo ""

# 验证补丁
if grep -q "discord-proxy" "$GATEWAY_PLUGIN"; then
    echo -e "${GREEN}=== 补丁应用成功！ ===${NC}"
    echo ""
    echo "下一步："
    echo "1. 重启 OpenClaw Gateway: openclaw gateway restart"
    echo "2. 查看日志确认代理生效: tail -f ~/.openclaw/logs/gateway.log | grep discord-proxy"
    echo ""
    echo "如需恢复原文件，使用备份: $BACKUP_FILE"
else
    echo -e "${RED}补丁应用失败${NC}"
    echo "正在恢复备份..."
    cp "$BACKUP_FILE" "$GATEWAY_PLUGIN"
    exit 1
fi

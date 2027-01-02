#!/usr/bin/env bash
# 《怪物安眠曲》Web 版 -> Cloudflare 部署（纯 REST API，无 npm/wrangler 依赖）
#
# 用法: tools/cf_deploy.sh [--worker-only] [web导出目录]   （默认 build/web）
#   --worker-only  跳过 R2 上传，只部署/更新 Worker（文件没变时调试用）
#
# 前置（二选一）:
#   1. 环境变量 CF_API_TOKEN 或 CLOUDFLARE_API_TOKEN（CI 用 secrets 注入）
#      权限: 模板"编辑 Cloudflare Workers"（Workers Scripts:Edit + Workers R2 Storage:Edit）
#   2. 本地文件 .zcode/cf_token（内容为 token，不入库）
#   可选 CLOUDFLARE_ACCOUNT_ID；不设则用 token 自动查询（需含 Account Settings:Read）
#
# 架构: 为什么不用 Cloudflare Pages——Web 导出 index.wasm ≈37.7MiB、index.pck ≈27.1MiB，
# 超 Pages/Workers 静态资源单文件 25MiB 平台硬限制（免费/付费同限）。
# 故文件存 R2（REST 直传端点 PUT .../objects/{key}），cf/worker.js 做路径路由，
# 线上地址 https://monster-lullaby.<账户子域>.workers.dev
set -euo pipefail

WORKER_ONLY=0
[ "${1:-}" = "--worker-only" ] && { WORKER_ONLY=1; shift; }
DIR="${1:-build/web}"
BUCKET="monster-lullaby"
WORKER="monster-lullaby"
COMPAT_DATE="2026-12-01"
API="https://api.cloudflare.com/client/v4"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOKEN_FILE="$SCRIPT_DIR/../.zcode/cf_token"

CF_API_TOKEN="${CF_API_TOKEN:-${CLOUDFLARE_API_TOKEN:-}}"
if [ -z "$CF_API_TOKEN" ] && [ -f "$TOKEN_FILE" ]; then
  CF_API_TOKEN="$(tr -d '[:space:]' < "$TOKEN_FILE")"
fi
[ -n "$CF_API_TOKEN" ] || { echo "错误: 缺少 CF_API_TOKEN（或 .zcode/cf_token）" >&2; exit 1; }
AUTH=(-H "Authorization: Bearer $CF_API_TOKEN")

# api(): 元数据/Worker 等小请求。up(): 大文件上传，本地直连国际线路慢
# （实测 ~48KB/s，38MB wasm 需 ~15 分钟），时限给足；可选走本地代理 CF_PROXY=http://127.0.0.1:7890
api() { curl -sS --max-time 300 "$@"; }
up()  { curl -sS --max-time 1800 --retry 3 --retry-delay 5 ${CF_PROXY:+--proxy "$CF_PROXY"} "$@"; }

# 解析 API 响应: success 时打印 result，失败时把 errors 打到 stderr 并退出
parse() {
  python3 -c '
import sys, json
d = json.load(sys.stdin)
if not d.get("success"):
    print("API 错误:", json.dumps(d.get("errors"), ensure_ascii=False), file=sys.stderr)
    sys.exit(1)
r = d.get("result")
s = json.dumps(r, ensure_ascii=False) if r is not None else "ok"
print(s[:300])
'
}

[ -d "$DIR" ] || { echo "错误: 导出目录不存在 $DIR" >&2; exit 1; }
[ -f "$SCRIPT_DIR/../cf/worker.js" ] || { echo "错误: 找不到 cf/worker.js" >&2; exit 1; }

echo "== 账号 =="
ACCOUNT_ID="${CLOUDFLARE_ACCOUNT_ID:-}"
if [ -z "$ACCOUNT_ID" ]; then
  ACCOUNT_ID="$(curl -sS "${AUTH[@]}" "$API/accounts" | python3 -c '
import sys, json
d = json.load(sys.stdin)
assert d.get("success"), d.get("errors")
print(d["result"][0]["id"])')"
fi
echo "account: $ACCOUNT_ID"

if [ "$WORKER_ONLY" -eq 0 ]; then
echo "== 建 R2 bucket: ${BUCKET}（已存在则跳过）=="
if ! curl -sS "${AUTH[@]}" -X POST "$API/accounts/$ACCOUNT_ID/r2/buckets" \
    -H 'Content-Type: application/json' --data "{\"name\":\"$BUCKET\"}" | parse; then
  curl -sS "${AUTH[@]}" "$API/accounts/$ACCOUNT_ID/r2/buckets/$BUCKET" | parse
fi

echo "== 上传 $DIR -> R2:$BUCKET =="
mime() {
  case "${1##*.}" in
  html) echo "text/html; charset=utf-8" ;;
  js) echo "text/javascript" ;;
  wasm) echo "application/wasm" ;;
  png) echo "image/png" ;;
  svg) echo "image/svg+xml" ;;
  *) echo "application/octet-stream" ;;
  esac
}
find "$DIR" -maxdepth 1 -type f ! -name '*.import' ! -name '*.tmp' ! -name '*.gz' | while read -r f; do
  name="$(basename "$f")"
  up "${AUTH[@]}" -X PUT \
    "$API/accounts/$ACCOUNT_ID/r2/buckets/$BUCKET/objects/$name" \
    -H "Content-Type: $(mime "$f")" \
    --data-binary "@$f" | parse > /dev/null
  echo "-- $name ($(du -h "$f" | cut -f1 | tr -d '\t'))"
  # pck 是 octet-stream，CF 边缘不压缩它：额外传一份 gzip（-9），Worker 按 Accept-Encoding 协商
  if [ "${name##*.}" = "pck" ]; then
    gzip -9 -c "$f" > "${f}.gz"
    up "${AUTH[@]}" -X PUT \
      "$API/accounts/$ACCOUNT_ID/r2/buckets/$BUCKET/objects/$name.gz" \
      -H "Content-Type: application/octet-stream" \
      --data-binary "@${f}.gz" | parse > /dev/null
    echo "-- $name.gz ($(du -h "${f}.gz" | cut -f1 | tr -d '\t'))"
    rm -f "${f}.gz"
  fi
done
fi

echo "== 部署 Worker: $WORKER =="
META="$(mktemp)"
trap 'rm -f "$META"' EXIT
python3 - "$META" "$BUCKET" "$COMPAT_DATE" <<'PYEOF'
import json, sys
meta = {
    "main_module": "worker.js",
    "compatibility_date": sys.argv[3],
    "bindings": [{"type": "r2_bucket", "name": "ASSETS", "bucket_name": sys.argv[2]}],
}
open(sys.argv[1], "w").write(json.dumps(meta))
PYEOF
curl -sS "${AUTH[@]}" -X PUT "$API/accounts/$ACCOUNT_ID/workers/scripts/$WORKER" \
  -F "metadata=<"$META";type=application/json" \
  -F "worker.js=@"$SCRIPT_DIR/../cf/worker.js";filename=worker.js;type=application/javascript+module" | parse

echo "== 开启 workers.dev 访问 =="
# 账号级子域：已注册则读取；没有则用 WORKERS_DEV_SUBDOMAIN 注册（默认 liu595108672）
SUBDOM="$(api "${AUTH[@]}" "$API/accounts/$ACCOUNT_ID/workers/subdomain" | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
    print((d.get("result") or {}).get("subdomain", ""))
except Exception:
    print("")')"
if [ -z "$SUBDOM" ]; then
  SUBDOM="${WORKERS_DEV_SUBDOMAIN:-liu595108672}"
  api "${AUTH[@]}" -X PUT "$API/accounts/$ACCOUNT_ID/workers/subdomain" \
    -H 'Content-Type: application/json' --data "{\"subdomain\":\"$SUBDOM\"}" | parse || true
fi
# 脚本级开关走旧版 services 端点——新版 /scripts/{name}/subdomain 不接受 API Token（报 10405）
api "${AUTH[@]}" -X POST "$API/accounts/$ACCOUNT_ID/workers/services/$WORKER/environments/production/subdomain" \
  -H 'Content-Type: application/json' --data '{"enabled":true}' | parse > /dev/null

echo "完成: https://$WORKER.$SUBDOM.workers.dev"

#!/usr/bin/env bash
# readonly-guard.sh — PreToolUse 编辑期只读守卫（由 readonly-setup.sh 生成，请勿手改）
# 事实源: .claude/readonly-zones.md
#
# 匹配 Write|Edit|MultiEdit|NotebookEdit；命中只读区时 exit 2（Claude 收到拒绝）。
# Cursor 的 hook 输入带 cursor_version，那一侧改用 stdout JSON（{"permission":"deny"}）。
set -uo pipefail

RESTRICTED=\^\(lib/\|pins_arduino/\|tasmota/berry/\|tasmota/zigbee/\|tasmota/language/\|tasmota/html_compressed/\|tasmota/displaydesc/\|tasmota/energy_modbus_configs/\|tools/unishox/\|tools/fw_HM10_cc2541/\|tools/fw_RfSensor_attiny85/\|tools/fw_ShellyDimmer_stm32/\|tools/fw_SonoffRfBridge_efm8bb1/\|tools/fw_SonoffZigbeeBridge_ezsp/\|tools/fw_SonoffZigbeeBridgePro_cc2652/\|tools/fw_SonoffZigbeeBridgePro_router_only_cc2652/\|tools/fw_TasmotaClient_arduino/\|tools/fw_TubeZigbee_efr32/\|tools/fw_Zigbee_cc2530/\)
RESTRICTED_DOC=lib/\ \|\ pins_arduino/\ \|\ tasmota/berry/\ \|\ tasmota/zigbee/\ \|\ tasmota/language/\ \|\ tasmota/html_compressed/\ \|\ tasmota/displaydesc/\ \|\ tasmota/energy_modbus_configs/\ \|\ tools/unishox/\ \|\ tools/fw_HM10_cc2541/\ \|\ tools/fw_RfSensor_attiny85/\ \|\ tools/fw_ShellyDimmer_stm32/\ \|\ tools/fw_SonoffRfBridge_efm8bb1/\ \|\ tools/fw_SonoffZigbeeBridge_ezsp/\ \|\ tools/fw_SonoffZigbeeBridgePro_cc2652/\ \|\ tools/fw_SonoffZigbeeBridgePro_router_only_cc2652/\ \|\ tools/fw_TasmotaClient_arduino/\ \|\ tools/fw_TubeZigbee_efr32/\ \|\ tools/fw_Zigbee_cc2530/
ALLOWED_DOC=''
SOURCE=.claude/readonly-zones.md

if ! command -v jq >/dev/null 2>&1; then
    echo "readonly-guard: 缺少 jq，无法解析 hook 输入（事实源: $SOURCE）" >&2
    exit 2
fi

INPUT=$(cat)
# Cursor 走 stdout JSON 决策（exit 码不被采纳）；Claude Code / CodeBuddy 走 exit 2
CURSOR_MODE=0
case "$INPUT" in *'"cursor_version"'*) CURSOR_MODE=1 ;; esac
# 兼容三套工具的参数名: Claude Code file_path / CodeBuddy filePath / Cursor path|filePath
FILE=$(printf '%s' "$INPUT" \
    | jq -r '.tool_input.file_path // .tool_input.filePath // .tool_input.notebook_path // .tool_input.path // empty' \
      2>/dev/null || true)
[ -n "$FILE" ] || exit 0

# 统一成 / 分隔、盘符小写（E:/x -> /e/x），便于和仓库根比较
norm_path() {
    local p="$1"
    p="${p//\\//}"
    case "$p" in
        [A-Za-z]:/*) p="/$(printf '%s' "${p%%:*}" | tr '[:upper:]' '[:lower:]')${p#*:}" ;;
        /mnt/[A-Za-z]/*) p="/${p#/mnt/}" ;;   # WSL 的 /mnt/e/x 与 Git Bash 的 /e/x 是同一个地方
    esac
    printf '%s' "$p"
}

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/../.." && pwd -W 2>/dev/null || true)
[ -n "${ROOT:-}" ] || ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)

ROOT_N=$(norm_path "$ROOT")
FILE_N=$(norm_path "$FILE")
FILE_LC=$(printf '%s' "$FILE_N" | tr '[:upper:]' '[:lower:]')
ROOT_LC=$(printf '%s' "$ROOT_N" | tr '[:upper:]' '[:lower:]')

# 仓库外不拦（*..s 之类的后缀规则不应该波及别的仓库）
case "$FILE_LC" in
    "$ROOT_LC"/*) REL="${FILE_N:${#ROOT_N}+1}" ;;
    *) exit 0 ;;
esac

if printf '%s\n' "$REL" | grep -qE "$RESTRICTED"; then
    if [ "$CURSOR_MODE" -eq 1 ]; then
        # jq 拼 JSON：Windows 路径里的反斜杠不能手写进 JSON 字面量
        jq -nc --arg f "$FILE" --arg z "$RESTRICTED_DOC" \
            '{permission:"deny",user_message:"Blocked: target file is in a readonly zone",
              agent_message:("文件 " + $f + " 在只读区 " + $z + "。请人工审批，不要绕过守卫。")}'
        exit 0
    fi
    {
        echo "========================================="
        echo "  BLOCKED — 目标文件在只读区，禁止编辑"
        echo "========================================="
        echo "文件: $FILE"
        echo "只读区: $RESTRICTED_DOC"
        [ -z "$ALLOWED_DOC" ] || echo "允许: $ALLOWED_DOC"
        echo ""
        echo "如需修改 → 由人工审批，禁止 agent 自行绕过。"
    } >&2
    exit 2
fi

[ "$CURSOR_MODE" -eq 1 ] && printf '{"permission":"allow"}\n'
exit 0

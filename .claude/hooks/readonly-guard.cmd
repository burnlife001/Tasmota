@echo off
setlocal EnableDelayedExpansion
rem readonly-guard - PreToolUse gate for edit-period readonly zones (batch body, not a wrapper).
rem guard-version: 3
rem Facts source: .claude/readonly-zones.md
rem Blocks edits under lib/ or pins_arduino/ or tasmota/berry/ or tasmota/zigbee/ or tasmota/language/ or tasmota/html_compressed/ or tasmota/displaydesc/ or tasmota/energy_modbus_configs/ or tools/unishox/ or tools/fw_HM10_cc2541/ or tools/fw_RfSensor_attiny85/ or tools/fw_ShellyDimmer_stm32/ or tools/fw_SonoffRfBridge_efm8bb1/ or tools/fw_SonoffZigbeeBridge_ezsp/ or tools/fw_SonoffZigbeeBridgePro_cc2652/ or tools/fw_SonoffZigbeeBridgePro_router_only_cc2652/ or tools/fw_TasmotaClient_arduino/ or tools/fw_TubeZigbee_efr32/ or tools/fw_Zigbee_cc2530/ inside this repo.
rem Cursor's hook input carries cursor_version; that side wants a JSON verdict on stdout.
rem Kept pure ASCII on purpose: no chcp, no codepage conversion, no encoding surprises.

rem Parallel hooks share one %%RANDOM%% seed, so a shared temp name fails open.
rem mkdir is atomic: the loser increments and takes the next directory.
set /a "N=%RANDOM%"
:mkwork
set /a "N+=1"
set "WORK=%TEMP%\roguard-%N%"
mkdir "%WORK%" 2>nul
if errorlevel 1 goto :mkwork
set "HOOKIN=%WORK%\in.json"
set "TMPF=%WORK%\path.txt"
jq -c . > "%HOOKIN%" 2>nul
if errorlevel 9009 (
  echo readonly-guard: jq not found, cannot parse hook input ^(source: .claude/readonly-zones.md^) 1>&2
  set "RC=2"
  goto :cleanup
)
if not exist "%HOOKIN%" goto :allow
for /f "delims=" %%v in ('jq -r "if .cursor_version then \"1\" else \"\" end" "%HOOKIN%" 2^>nul') do if "%%v"=="1" set "CURSOR_HOOK=1"
jq -r --arg f "H_FILE=" --arg e "" "[$f + (.tool_input.file_path // .tool_input.filePath // .tool_input.notebook_path // .tool_input.path // $e)] | .[]" "%HOOKIN%" > "%TMPF%" 2>nul
del /q "%HOOKIN%" >nul 2>&1
if not exist "%TMPF%" goto :allow
set "H_FILE="
for /f "usebackq tokens=1,* delims==" %%a in ("%TMPF%") do set "%%a=%%b"
del /q "%TMPF%" >nul 2>&1
if not defined H_FILE goto :allow

rem Repo root from this script location: <repo>\.claude\hooks\readonly-guard.cmd
for %%i in ("%~dp0..\..") do set "ROOT=%%~fi"
set "FILE_N=!H_FILE:\=/!"
set "ROOT_N=!ROOT:\=/!"

rem cmd's ":search=replace" is case-insensitive, so stripping the root prefix needs
rem no length measurement (no goto loop => ~40ms less per hook call).
rem Note: assumes the repo path holds no '%' (call re-parses the line).
call set "REL=%%FILE_N:!ROOT_N!=%%"

rem Outside the repo => allow (zone rules must not leak into other repos).
if /i "!REL!"=="!FILE_N!" goto :allow

if /i "!REL:~0,5!"=="/lib/" goto :block
if /i "!REL:~0,14!"=="/pins_arduino/" goto :block
if /i "!REL:~0,15!"=="/tasmota/berry/" goto :block
if /i "!REL:~0,16!"=="/tasmota/zigbee/" goto :block
if /i "!REL:~0,18!"=="/tasmota/language/" goto :block
if /i "!REL:~0,25!"=="/tasmota/html_compressed/" goto :block
if /i "!REL:~0,21!"=="/tasmota/displaydesc/" goto :block
if /i "!REL:~0,31!"=="/tasmota/energy_modbus_configs/" goto :block
if /i "!REL:~0,15!"=="/tools/unishox/" goto :block
if /i "!REL:~0,22!"=="/tools/fw_HM10_cc2541/" goto :block
if /i "!REL:~0,28!"=="/tools/fw_RfSensor_attiny85/" goto :block
if /i "!REL:~0,29!"=="/tools/fw_ShellyDimmer_stm32/" goto :block
if /i "!REL:~0,33!"=="/tools/fw_SonoffRfBridge_efm8bb1/" goto :block
if /i "!REL:~0,34!"=="/tools/fw_SonoffZigbeeBridge_ezsp/" goto :block
if /i "!REL:~0,39!"=="/tools/fw_SonoffZigbeeBridgePro_cc2652/" goto :block
if /i "!REL:~0,51!"=="/tools/fw_SonoffZigbeeBridgePro_router_only_cc2652/" goto :block
if /i "!REL:~0,32!"=="/tools/fw_TasmotaClient_arduino/" goto :block
if /i "!REL:~0,27!"=="/tools/fw_TubeZigbee_efr32/" goto :block
if /i "!REL:~0,24!"=="/tools/fw_Zigbee_cc2530/" goto :block
goto :allow

:block
echo ========================================= 1>&2
echo   BLOCKED - target file is in a readonly zone 1>&2
echo ========================================= 1>&2
echo file: !H_FILE! 1>&2
echo zone: lib/ or pins_arduino/ or tasmota/berry/ or tasmota/zigbee/ or tasmota/language/ or tasmota/html_compressed/ or tasmota/displaydesc/ or tasmota/energy_modbus_configs/ or tools/unishox/ or tools/fw_HM10_cc2541/ or tools/fw_RfSensor_attiny85/ or tools/fw_ShellyDimmer_stm32/ or tools/fw_SonoffRfBridge_efm8bb1/ or tools/fw_SonoffZigbeeBridge_ezsp/ or tools/fw_SonoffZigbeeBridgePro_cc2652/ or tools/fw_SonoffZigbeeBridgePro_router_only_cc2652/ or tools/fw_TasmotaClient_arduino/ or tools/fw_TubeZigbee_efr32/ or tools/fw_Zigbee_cc2530/ 1>&2
echo ask a human to approve; do not bypass this guard. 1>&2
if defined CURSOR_HOOK (
  echo {"permission":"deny","user_message":"Blocked: target file is in a readonly zone","agent_message":"The target file is in a readonly zone; ask a human to approve and do not bypass this guard."}
  set "RC=0"
  goto :cleanup
)
set "RC=2"
goto :cleanup

:allow
if defined CURSOR_HOOK echo {"permission":"allow"}
set "RC=0"
goto :cleanup

:cleanup
if defined WORK rmdir /s /q "%WORK%" >nul 2>&1
exit /b %RC%
rem mcu-ai-gen: 20261128

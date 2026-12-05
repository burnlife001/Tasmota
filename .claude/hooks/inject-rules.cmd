@echo off
setlocal
rem SessionStart context injection - dump the project rule chain to stdout.
rem CodeBuddy does not expand @ imports; sync_ide.ps1 links rule sources into
rem .codebuddy/rules/*.md. Print them all, sorted by the numeric prefix.
rem claude.exe also sets CLAUDECODE=1 for every hook it spawns; do NOT skip
rem on that signal. Claude Code 2.1.328 drops @ imports whose target resolves
rem outside the project root (__shared_docs/ lives above the repo), so the
rem import chain cannot carry the shared rules - this hook is the only channel.
rem Cursor wants JSON. The .cursor/hooks junction is one signal; stdin
rem cursor_version is the other (Claude settings call this file by its real path).
rem sessionStart is often skipped for the chat a window opens with, so
rem hooks.json also runs this on beforeSubmitPrompt.
rem Pure ASCII + CRLF on purpose.
set "RULES=%~dp0..\..\.codebuddy\rules"
if defined RULE_INJECT_TRACE echo RUN CLAUDECODE=%CLAUDECODE% DIR=%~dp0 %DATE% %TIME% >> "%TEMP%\cb-rule-inject.log"
call :is_symlink_dir "%~dp0"
if not errorlevel 1 goto :cursor
set "INFILE=%TEMP%\ruleinject-in-%RANDOM%.json"
findstr "." > "%INFILE%"
findstr /i /c:"cursor_version" "%INFILE%" >nul
set "ISCURSOR=%ERRORLEVEL%"
del /q "%INFILE%" >nul 2>&1
if "%ISCURSOR%"=="0" goto :cursor
if defined RULE_INJECT_SKIP exit /b 0
echo [RULEINJECT-BEGIN 20261107]
for /f "delims=" %%f in ('dir /b /on "%RULES%\*.md"') do (
  echo ----- %%f -----
  type "%RULES%\%%f" 2>nul
  echo.
)
echo [RULEINJECT-END 20261107]
exit /b 0

:cursor
set "BODY=%TEMP%\ruleinject-%RANDOM%.txt"
> "%BODY%" echo [RULEINJECT-BEGIN 20261107]
for /f "delims=" %%f in ('dir /b /on "%RULES%\*.md"') do (
  echo ----- %%f ----->>"%BODY%"
  type "%RULES%\%%f" >>"%BODY%" 2>nul
  echo.>>"%BODY%"
)
echo [RULEINJECT-END 20261107]>>"%BODY%"
jq -Rs "{continue:true,additional_context:.}" "%BODY%"
if errorlevel 1 echo {"continue":true}
del /q "%BODY%" >nul 2>&1
exit /b 0

:is_symlink_dir
rem Exit 0 when %1 (with trailing backslash allowed) is a symlink/junction to a dir.
set "HOOKDIR=%~1"
if "%HOOKDIR:~-1%"=="\" set "HOOKDIR=%HOOKDIR:~0,-1%"
for %%I in ("%HOOKDIR%") do set "HOOKPARENT=%%~dpI"& set "HOOKBASE=%%~nxI"
dir /al "%HOOKPARENT%" 2>nul | findstr /i /c:"<SYMLINKD>" | findstr /i /c:" %HOOKBASE% [" >nul
if errorlevel 1 dir /al "%HOOKPARENT%" 2>nul | findstr /i /c:"<JUNCTION>" | findstr /i /c:" %HOOKBASE% [" >nul
exit /b %ERRORLEVEL%
rem mcu-ai-gen: 20261128

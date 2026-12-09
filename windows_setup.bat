@echo off
for %%D in ("%~dp0.") do set "REPO_ROOT=%%~fD"
setlocal EnableExtensions DisableDelayedExpansion

set "LINK_NAME="
if "%~1"=="antigravity" set "LINK_NAME=.agents"
if "%~1"=="claude" set "LINK_NAME=.claude"
if "%~1"=="codex" set "LINK_NAME=.agents"
if not defined LINK_NAME (
    >&2 echo IDE/Extension type required! Accepted values: 'antigravity', 'claude', 'codex'.
    exit /b 1
)

set "WORKSPACE_SETUP_LINK=%REPO_ROOT%\%LINK_NAME%"
set "LINK_TARGET=.skills\%~1"

rem Recognize both Windows and WSL directory symlinks before replacing one.
powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "$link = Get-Item -LiteralPath $env:WORKSPACE_SETUP_LINK -Force -ErrorAction SilentlyContinue;" ^
    "if (-not $link.PSIsContainer) { exit 1 };" ^
    "if ($link.LinkType -eq 'SymbolicLink') { exit 0 };" ^
    "if ($link.Attributes -band [IO.FileAttributes]::ReparsePoint) {" ^
    "    $tag = fsutil.exe reparsepoint query $link.FullName 2>$null | Select-Object -First 1;" ^
    "    if ($tag -match ' 0xa000001d\s*$') { exit 0 }" ^
    "}; exit 1"
if not errorlevel 1 goto replace_link

mklink /D "%WORKSPACE_SETUP_LINK%" "%LINK_TARGET%" || exit /b 1
exit /b 0

:replace_link
rem Create the replacement first so a failed mklink leaves the current link in place.
set "NEW_LINK_NAME=%LINK_NAME%.%RANDOM%-%RANDOM%.new"
set "OLD_LINK_NAME=%NEW_LINK_NAME%.old"
mklink /D "%REPO_ROOT%\%NEW_LINK_NAME%" "%LINK_TARGET%" >nul || exit /b 1

ren "%WORKSPACE_SETUP_LINK%" "%OLD_LINK_NAME%" || goto discard_new_link
ren "%REPO_ROOT%\%NEW_LINK_NAME%" "%LINK_NAME%" || goto restore_old_link
rmdir "%REPO_ROOT%\%OLD_LINK_NAME%" || exit /b 1
exit /b 0

:restore_old_link
ren "%REPO_ROOT%\%OLD_LINK_NAME%" "%LINK_NAME%"

:discard_new_link
rmdir "%REPO_ROOT%\%NEW_LINK_NAME%"
exit /b 1

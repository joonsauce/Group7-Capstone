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
set "WORKSPACE_SETUP_SKILLS=%WORKSPACE_SETUP_LINK%\skills"
set "PROVIDER_NAME=%~1"

rem Validate the skill sources before replacing an existing workspace link.
powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "$root = $env:REPO_ROOT;" ^
    "$providerSkills = Join-Path (Join-Path (Join-Path $root '.skills') $env:PROVIDER_NAME) 'skills';" ^
    "$commonSkills = Join-Path (Join-Path $root '.skills\common') 'skills';" ^
    "if (-not (Test-Path -LiteralPath $providerSkills -PathType Container)) { throw 'Provider skills directory not found.' };" ^
    "if (-not (Test-Path -LiteralPath $commonSkills -PathType Container)) { throw 'Common skills directory not found.' }"
if errorlevel 1 exit /b 1

rem Recognize both Windows and WSL directory symlinks before replacing one.
powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "$link = Get-Item -LiteralPath $env:WORKSPACE_SETUP_LINK -Force -ErrorAction SilentlyContinue;" ^
    "if (-not $link.PSIsContainer) { exit 1 };" ^
    "if ($link.LinkType -eq 'SymbolicLink') { exit 0 };" ^
    "if ($link.Attributes -band [IO.FileAttributes]::ReparsePoint) {" ^
    "    $tag = fsutil.exe reparsepoint query $link.FullName 2>$null | Select-Object -First 1;" ^
    "    if ($tag -match ' 0xa000001d\s*$') { exit 0 }" ^
    "}; exit 1"
if not errorlevel 1 (
    rmdir "%WORKSPACE_SETUP_LINK%" || exit /b 1
)

if exist "%WORKSPACE_SETUP_LINK%" (
    if not exist "%WORKSPACE_SETUP_LINK%\." (
        >&2 echo Cannot use %WORKSPACE_SETUP_LINK% because it is not a directory.
        exit /b 1
    )
) else (
    mkdir "%WORKSPACE_SETUP_LINK%" || exit /b 1
)

powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "$root = $env:REPO_ROOT;" ^
    "$workspace = $env:WORKSPACE_SETUP_LINK;" ^
    "$skills = $env:WORKSPACE_SETUP_SKILLS;" ^
    "$providerSkills = Join-Path (Join-Path (Join-Path $root '.skills') $env:PROVIDER_NAME) 'skills';" ^
    "$commonSkills = Join-Path (Join-Path $root '.skills\common') 'skills';" ^
    "if (-not (Test-Path -LiteralPath $providerSkills -PathType Container)) { throw 'Provider skills directory not found.' };" ^
    "if (-not (Test-Path -LiteralPath $commonSkills -PathType Container)) { throw 'Common skills directory not found.' };" ^
    "$workspaceItem = Get-Item -LiteralPath $workspace -Force -ErrorAction Stop;" ^
    "if (-not $workspaceItem.PSIsContainer -or ($workspaceItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Workspace path must be a regular directory.' };" ^
    "if (Test-Path -LiteralPath $skills) {" ^
    "    $skillsItem = Get-Item -LiteralPath $skills -Force;" ^
    "    if (-not $skillsItem.PSIsContainer -or ($skillsItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Workspace skills path must be a regular directory.' }" ^
    "} else { New-Item -ItemType Directory -Path $skills -ErrorAction Stop | Out-Null };" ^
    "Get-ChildItem -LiteralPath $skills -Force | ForEach-Object {" ^
    "    if ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop }" ^
    "};" ^
    "foreach ($source in @($providerSkills, $commonSkills)) {" ^
    "    Get-ChildItem -LiteralPath $source -Directory -Force | ForEach-Object {" ^
    "        $link = Join-Path $skills $_.Name;" ^
    "        if (Test-Path -LiteralPath $link) {" ^
    "            $linkItem = Get-Item -LiteralPath $link -Force;" ^
    "            if (-not (($source -eq $commonSkills) -and ($linkItem.Attributes -band [IO.FileAttributes]::ReparsePoint))) { throw ('Skill name conflicts with existing workspace content: ' + $link) }" ^
    "        } else { New-Item -ItemType Junction -Path $link -Target $_.FullName -ErrorAction Stop | Out-Null }" ^
    "    }" ^
    "}"
if errorlevel 1 exit /b 1

exit /b 0

@echo off
REM Sync AI_GUIDELINES.md to all AI assistant config files
REM Usage: sync_ai_guidelines.bat
REM Works on Windows

setlocal enabledelayedexpansion

REM Get the project root directory (assuming script is in docs\scripts\)
set "SCRIPT_DIR=%~dp0"
cd /d "%SCRIPT_DIR%..\..\" || exit /b 1
set "PROJECT_ROOT=%CD%"

set "SOURCE_FILE=%PROJECT_ROOT%\AI_GUIDELINES.md"

REM Check if source file exists
if not exist "%SOURCE_FILE%" (
    echo ❌ Error: Source file not found at %SOURCE_FILE%
    exit /b 1
)

echo 📄 Syncing AI_GUIDELINES.md to all AI assistant configs...
echo.

REM Target files (relative to project root)
set "TARGETS[0]=CLAUDE.md"
set "TARGETS[1]=GEMINI.md"
set "TARGETS[2]=.cursor\rules\ai_guidelines.mdc"
set "TARGETS[3]=.github\copilot-instructions.md"

setlocal enabledelayedexpansion
for /l %%i in (0,1,3) do (
    set "TARGET=!TARGETS[%%i]!"
    set "TARGET_PATH=%PROJECT_ROOT%\!TARGET!"
    
    REM Extract directory path
    for %%F in ("!TARGET_PATH!") do set "TARGET_DIR=%%~dpF"
    
    REM Create directory if it doesn't exist
    if not exist "!TARGET_DIR!" mkdir "!TARGET_DIR!"
    
    REM Copy file
    copy /Y "%SOURCE_FILE%" "!TARGET_PATH!" >nul
    
    echo ✅ Copied to: !TARGET!
)

echo.
echo 🎉 All files synced successfully!
endlocal

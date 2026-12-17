@echo off
setlocal
cd /d "%~dp0Translator" || exit /b 1
python.exe -B -S setup_hymt3.py
if errorlevel 1 (
    echo See Translator\Sources.md for setup instructions.
    pause
    exit /b 1
)
pause

@echo off
setlocal
cd /d "%~dp0Narrator" || exit /b 1
echo Night Transit - Optional offline narration
echo Downloads Kokoro and two verified CPU packages from GitHub and PyPI.
echo About 145 MB. Close the game first. No books are accessed.
"..\Translator\python.exe" -I -B -S setup.py
if errorlevel 1 (
    echo Setup incomplete. See Narrator\Guide.md.
    pause
    exit /b 1
)
pause

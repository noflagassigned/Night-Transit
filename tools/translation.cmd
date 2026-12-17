@echo off
setlocal
cd /d "%~dp0Translator" || exit /b 1
echo Night Transit - Optional offline translation setup
echo Checks two official wheels from files.pythonhosted.org (about 20 MB).
echo No books or reading history are accessed. No administrator rights needed.
python.exe -B -S setup_translation.py
if errorlevel 1 (
    echo Setup did not finish. See Translator\Sources.md for help.
    pause
    exit /b 1
)
pause

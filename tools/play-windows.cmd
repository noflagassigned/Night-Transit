@echo off
setlocal
pushd "%~dp0" || exit /b 1
rem The download contains the original unsigned Godot runtime.
rem Check the archive before extraction, and the executable before every start.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; if (!(Test-Path -LiteralPath 'NightTransit.exe')) { if ((Get-FileHash -LiteralPath 'Runtime.zip' -Algorithm SHA256).Hash -ne '@ARCHIVE_SHA@') { throw 'Invalid Runtime.zip' }; Expand-Archive -LiteralPath 'Runtime.zip' -DestinationPath '.' }; if ((Get-FileHash -LiteralPath 'NightTransit.exe' -Algorithm SHA256).Hash -ne '@EXE_SHA@') { throw 'Invalid NightTransit.exe' }"
if errorlevel 1 goto incomplete
start "" ".\NightTransit.exe"
popd
exit /b 0

:incomplete
echo Extract the entire download into a fresh folder. See PLAY.txt for manual setup.
pause
popd
exit /b 1

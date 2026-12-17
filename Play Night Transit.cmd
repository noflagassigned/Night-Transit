@echo off
setlocal
pushd "%~dp0" || exit /b 1
rem The download contains the original unsigned Godot runtime.
rem Check the archive before extraction, and the executable before every start.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; if (!(Test-Path -LiteralPath 'NightTransit.exe')) { if ((Get-FileHash -LiteralPath 'Runtime.zip' -Algorithm SHA256).Hash -ne 'fcdac47eb0736c9065619f2ddb4c28a20f83490a66182edcff9178d22587213a') { throw 'Invalid Runtime.zip' }; Expand-Archive -LiteralPath 'Runtime.zip' -DestinationPath '.' }; if ((Get-FileHash -LiteralPath 'NightTransit.exe' -Algorithm SHA256).Hash -ne 'd34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562') { throw 'Invalid NightTransit.exe' }"
if errorlevel 1 goto incomplete
start "" ".\NightTransit.exe"
popd
exit /b 0

:incomplete
echo Extract the entire download into a fresh folder. See PLAY.txt for manual setup.
pause
popd
exit /b 1

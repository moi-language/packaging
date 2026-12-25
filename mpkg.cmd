@echo off
setlocal
set "MOIL=%~dp0moil.exe"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0..\libexec\mpkg\mpkg.ps1" %*
exit /b %errorlevel%

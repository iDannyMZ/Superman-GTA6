@echo off
setlocal DisableDelayedExpansion
title SuperGTA v1.2.0 by DannyMZ
if not exist "%~dp0setup\install.ps1" (
  echo.
  echo   Unpack the whole download first: right click on the zip, "Extract all".
  echo   Then start this file in the new folder.
  echo.
  pause
  exit /b 1
)
set "PSModulePath="
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup\install.ps1" -Remove %*
set "CODE=%ERRORLEVEL%"
if not defined SM_NOPAUSE pause
exit /b %CODE%

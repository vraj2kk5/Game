@echo off
setlocal
rem The execution policy applies only to this PowerShell process.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0RUN-GRAPHICAL-QA.ps1"
set QA_EXIT=%ERRORLEVEL%
if not "%QA_EXIT%"=="0" (
  echo.
  echo QA did not complete. Check the QA report folder and logs.
) else (
  echo.
  echo QA capture completed. Open the QA folder to see the screenshots and benchmark.
)
pause
exit /b %QA_EXIT%

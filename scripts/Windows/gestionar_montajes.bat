@echo off
setlocal
chcp 65001 >nul

set "PS_SCRIPT=%~dp0gestionar_montajes.ps1"

if not exist "%PS_SCRIPT%" (
    echo [ERROR] No se encontro el script: "%PS_SCRIPT%"
    pause
    exit /b 1
)

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
set "EXIT_CODE=%ERRORLEVEL%"

if not "%EXIT_CODE%"=="0" (
    echo.
    echo [ERROR] El gestor finalizo con codigo %EXIT_CODE%.
    if "%~1"=="" pause
    exit /b %EXIT_CODE%
)

endlocal
exit /b 0

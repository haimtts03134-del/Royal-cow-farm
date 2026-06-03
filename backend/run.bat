@echo off
echo Royal Cow Farm API - PowerShell Backend
echo ======================================
echo.
echo This will start the API server on http://localhost:3000
echo.
echo IMPORTANT STEPS:
echo 1. Edit server.ps1 and change "12345" to your SQL Server password
echo 2. Make sure SQL Server is running
echo 3. Press Enter to start...
echo.
pause

REM Check if PowerShell is available
powershell -Command "Write-Host 'PowerShell version:' $PSVersionTable.PSVersion" 2>nul
if %errorlevel% neq 0 (
    echo ERROR: PowerShell not found
    pause
    exit /b 1
)

echo.
echo Starting server...
echo.

REM Run PowerShell script
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"

pause

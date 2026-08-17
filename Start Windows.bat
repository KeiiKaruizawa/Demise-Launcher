@echo off
setlocal enabledelayedexpansion
title Demise

set "ROOT=%~dp0"
set "GAMEDIR=%APPDATA%\.minecraft"

powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%files\setup.ps1" -Root "%ROOT%."
if errorlevel 1 (
    echo Setup failed. Check your internet connection and try again.
    pause
    exit /b 1
)

set "JAVA_EXE=%ROOT%files\jre17\bin\java.exe"
if not exist "%JAVA_EXE%" set "JAVA_EXE=java"

pushd "%GAMEDIR%"
"%JAVA_EXE%" -Xms1G -Xmx4G -XX:+UseG1GC -XX:+UnlockExperimentalVMOptions -XX:MaxGCPauseMillis=50 -XX:+DisableExplicitGC -cp "%ROOT%libs\*;%ROOT%Demise.jar" Start --gameDir "." --width 854 --height 480
popd

pause

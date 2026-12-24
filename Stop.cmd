@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0" || exit /b 1
docker compose --env-file "%LOCALAPPDATA%\OzonTracker\docker.env" stop
if errorlevel 1 pause
popd

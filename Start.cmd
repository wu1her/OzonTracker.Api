@echo off
setlocal
chcp 65001 >nul
pushd "%~dp0" || exit /b 1
set "TRACKER_DIR=%LOCALAPPDATA%\OzonTracker"
set "TRACKER_ENV=%TRACKER_DIR%\docker.env"
set "TRACKER_ADMIN="
set "TRACKER_PASSWORD="
set "ACCEPT_EULA="
where docker >nul 2>&1 || goto missing
docker compose version || goto missing
docker info >nul 2>&1
if errorlevel 1 (
    echo Запускаю Docker Desktop...
    docker desktop start || goto missing
)
if not exist "%TRACKER_ENV%" (
    echo Для локальной разработки используется Microsoft SQL Server Developer.
    echo Условия лицензии - https://aka.ms/useterms
    choice /C YN /M "Принимаете условия SQL Server? Y - да, N - нет"
    if not errorlevel 1 exit /b 1
    if errorlevel 2 exit /b 1
    powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; [void][IO.Directory]::CreateDirectory($env:TRACKER_DIR); $lines=@('ACCEPT_EULA=Y', ('TRACKER_ADMIN=Adm7!'+[guid]::NewGuid().ToString('N')), ('TRACKER_PASSWORD=App9!'+[guid]::NewGuid().ToString('N'))); [IO.File]::WriteAllLines($env:TRACKER_ENV, [string[]]$lines)" || goto failed
)
echo Собираю приложение и подготавливаю базу. Первый запуск может занять несколько минут.
docker compose --env-file "%TRACKER_ENV%" up -d --build || goto failed
echo Жду готовности сайта...
for /L %%I in (1,1,60) do (
    curl.exe --noproxy "*" -fsS --max-time 3 http://127.0.0.1:5180/ -o NUL 2>nul && goto ready
    timeout /t 2 /nobreak >nul
)
goto failed

:ready
echo Ozon Tracker запущен на http://localhost:5180
start "" "http://localhost:5180"
popd
exit /b 0

:missing
echo Установите или запустите Docker Desktop в режиме Linux containers и повторите запуск.
echo https://www.docker.com/products/docker-desktop/
pause
exit /b 1

:failed
echo Запуск не завершён. Проверьте Docker Desktop, свободный порт 5180 и сообщения выше.
if exist "%TRACKER_ENV%" docker compose --env-file "%TRACKER_ENV%" logs --tail 20 init app
pause
exit /b 1

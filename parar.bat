@echo off
rem Desliga o assistente no Windows. O banco e o modelo continuam salvos.
chcp 65001 >nul
cd /d "%~dp0"
docker compose stop
echo.
echo  Assistente desligado. Para ligar de novo, dê dois cliques em iniciar.bat.
echo.
pause

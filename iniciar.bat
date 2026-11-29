@echo off
rem Liga o assistente no Windows: confere o Docker, cria o .env na primeira vez,
rem sobe os containers e abre o chat no navegador. Basta dar dois cliques.
chcp 65001 >nul
title Assistente de despesas públicas
cd /d "%~dp0"

echo.
echo  Assistente de despesas públicas
echo  ===============================
echo.

where docker >nul 2>&1
if not errorlevel 1 goto docker_instalado
echo  O Docker não está instalado neste computador.
echo  Instale o Docker Desktop (veja o passo 1 do README) e rode este arquivo de novo.
goto erro

:docker_instalado
docker info >nul 2>&1
if not errorlevel 1 goto docker_ok
echo  Abrindo o Docker Desktop. Isso pode levar 1 ou 2 minutos...
if exist "%ProgramFiles%\Docker\Docker\Docker Desktop.exe" start "" "%ProgramFiles%\Docker\Docker\Docker Desktop.exe"
set /a tentativas=0
:esperar_docker
timeout /t 5 /nobreak >nul
docker info >nul 2>&1
if not errorlevel 1 goto docker_ok
set /a tentativas+=1
if %tentativas% lss 36 goto esperar_docker
echo  O Docker Desktop não respondeu em 3 minutos.
echo  Abra-o pelo menu Iniciar, espere aparecer "Engine running" e rode este arquivo de novo.
goto erro

:docker_ok
if exist .env goto env_ok
echo  Primeira execução: criando o arquivo .env com senhas novas...
powershell -NoProfile -ExecutionPolicy Bypass -Command "function Senha { $b = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); -join ($b | ForEach-Object { $_.ToString('x2') }) }; $t = [IO.File]::ReadAllText('.env.example'); $t = $t -replace '(?m)^POSTGRES_PASSWORD=[^\r\n]*', ('POSTGRES_PASSWORD=' + (Senha)) -replace '(?m)^POSTGRES_LEITOR_SENHA=[^\r\n]*', ('POSTGRES_LEITOR_SENHA=' + (Senha)); [IO.File]::WriteAllText((Join-Path (Get-Location) '.env'), $t, (New-Object Text.UTF8Encoding $false))"
if errorlevel 1 goto erro
:env_ok
if not exist data\raw mkdir data\raw

set PORTA=8501
for /f "tokens=1,* delims==" %%a in ('findstr /b /c:"APP_PORTA=" .env') do set PORTA=%%b

echo  Subindo o banco, o modelo e a interface.
echo  Na primeira vez, isso leva de 10 a 30 minutos (baixa os dados e o modelo).
echo  Nas próximas, leva segundos.
echo.
docker compose up -d --build
if errorlevel 1 goto erro_compose

echo.
echo  Esperando a interface responder...
set /a tentativas=0
:esperar_app
curl.exe -s http://localhost:%PORTA%/_stcore/health 2>nul | findstr /c:"ok" >nul
if not errorlevel 1 goto app_ok
set /a tentativas+=1
if %tentativas% geq 60 goto erro_compose
timeout /t 2 /nobreak >nul
goto esperar_app

:app_ok
start "" http://localhost:%PORTA%
echo.
echo  Pronto! O assistente abriu no navegador: http://localhost:%PORTA%
echo  Pode fechar esta janela: o assistente continua ligado.
echo  Para desligar, dê dois cliques em parar.bat.
echo.
pause
exit /b 0

:erro_compose
echo.
echo  Algo deu errado ao subir. Últimas mensagens:
docker compose logs --tail 15 carga ollama-modelo app
echo.
echo  Veja a tabela "Problemas comuns" no README.
:erro
echo.
pause
exit /b 1

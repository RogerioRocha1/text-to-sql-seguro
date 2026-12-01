# Guia as etapas finais do Marco 4 no Windows. Rode no PowerShell, na pasta do projeto:
#
#   powershell -ExecutionPolicy Bypass -File evidencias\preparar-evidencias.ps1 confirmacao   # ANTES da tag v1.0
#   powershell -ExecutionPolicy Bypass -File evidencias\preparar-evidencias.ps1 gravar        # DEPOIS, com a tag v1.0
#
# "confirmacao" roda o conjunto de teste com a configuração atual (modelo 3B) e
# grava os resultados novos em eval\resultados\, sem apagar a rodada de 07/11.
# "gravar" sobe o projeto do zero, guia o vídeo e as capturas na ordem do
# roteiro de evidencias\README.md e salva os logs com data e hora.
#
# No Linux, use evidencias/preparar-evidencias.sh (mesmas etapas).
param([Parameter(Position = 0)][string]$Etapa)

# Continue: no Windows PowerShell 5.1, com 'Stop' um aviso em stderr do docker ou do git vira erro fatal.
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Set-Location (Split-Path -Parent $PSScriptRoot)

function Pausa { Read-Host '    [Enter] para continuar' | Out-Null }
function Titulo($texto) { Write-Host "`n== $texto ==" -ForegroundColor Cyan }

function Valor-Env($chave) {
    $linha = Get-Content .env | Where-Object { $_ -match "^$chave=" } | Select-Object -First 1
    if ($linha) { return $linha.Substring($chave.Length + 1) } else { return $null }
}

function Porta { $p = Valor-Env 'APP_PORTA'; if ($p) { $p } else { '8501' } }

function Conferir-Docker {
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'O Docker Desktop não está respondendo. Abra-o, espere "Engine running" e tente de novo.'
        exit 1
    }
    if (-not (Test-Path .env)) {
        Write-Host 'Falta o .env. Rode antes o iniciar.bat (ele cria o .env com senhas novas).'
        exit 1
    }
}

function Esperar-App {
    # Até 40 min: na primeira subida, a carga e o download do modelo vêm antes da interface.
    $url = "http://localhost:$(Porta)/_stcore/health"
    Write-Host "Esperando a interface responder em http://localhost:$(Porta) ..."
    for ($i = 0; $i -lt 480; $i++) {
        try { Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 5 | Out-Null; return } catch { }
        $falhou = docker compose ps -a --format '{{.Service}} {{.State}} {{.ExitCode}}' |
            Where-Object { $_ -match '^(carga|ollama-modelo) exited [1-9]' }
        if ($falhou) {
            Write-Host "A carga ou o download do modelo falhou. Veja 'docker compose logs carga ollama-modelo'."
            exit 1
        }
        Start-Sleep -Seconds 5
    }
    Write-Host "A interface não respondeu em 40 minutos. Veja 'docker compose logs app'."
    exit 1
}

function Confirmacao {
    Conferir-Docker
    Titulo 'Rodada de confirmação do conjunto de teste'
    $modelo = Valor-Env 'OLLAMA_MODELO'
    Write-Host "Modelo no .env: $(if ($modelo) { $modelo } else { 'qwen2.5-coder:3b (padrão)' })"
    if ($modelo -and $modelo -ne 'qwen2.5-coder:3b') {
        Write-Host 'A avaliação usa o qwen2.5-coder:3b. Troque OLLAMA_MODELO no .env e rode de novo.'
        exit 1
    }
    Write-Host "Commit: $(git log -1 --format='%h %s')"
    if (git status --porcelain -- src) {
        Write-Host 'Atenção: há mudanças não commitadas em src\. A rodada deve medir o código da main.'
        Pausa
    }

    docker compose up -d --build
    if ($LASTEXITCODE -ne 0) { exit 1 }
    Esperar-App
    Write-Host 'Rodando as 50 perguntas nos modos completo e baseline (com GPU, alguns minutos;'
    Write-Host 'só na CPU, cerca de 30 minutos). Não feche esta janela.'
    docker compose exec app python eval/avaliar.py --modo ambos
    if ($LASTEXITCODE -ne 0) { exit 1 }

    $resumo = Get-ChildItem eval\resultados\resumo_*.json | Sort-Object LastWriteTime | Select-Object -Last 1
    Titulo 'Pronto'
    Write-Host "Resultados novos: $($resumo.Name) e o CSV com o mesmo carimbo de data."
    Write-Host 'Próximos passos:'
    Write-Host '  1. Comparar com a rodada de 07/11 (31/50) e atualizar no rascunho a Tabela 3,'
    Write-Host '     a Tabela 5, o resumo, o abstract e a limitação (d).'
    Write-Host '  2. Acrescentar a rodada em evidencias\README.md (seção 3) e em docs\guia-de-avaliacao.md.'
    Write-Host '  3. Registrar no PROMPTS.md, se a IA ajudou.'
    Write-Host '  4. Commitar os arquivos de eval\resultados\ num PR.'
}

function Gravar {
    Conferir-Docker
    Titulo 'Conferências antes de gravar'
    $tag = git describe --tags --exact-match 2>$null
    if ($tag -ne 'v1.0') {
        Write-Host "O repositório não está na tag v1.0 (está em: $(if ($tag) { $tag } else { git log -1 --format=%h }))."
        Write-Host "Rode 'git fetch --tags' e 'git checkout v1.0' e tente de novo."
        exit 1
    }
    Write-Host 'Na tag v1.0: ok.'
    Write-Host '- Feche o .env e qualquer janela com senha. O vídeo não pode mostrar o .env.'
    Write-Host '- Deixe o gravador pronto (OBS ou Win+Alt+R da Xbox Game Bar), com a tela inteira, e comece a gravar agora.'
    Pausa

    Titulo 'Passo 1 (0:00) - repositório e versão'
    git log -1 --format='%h %d %s'
    Write-Host 'Mostre esta linha no vídeo.'
    Pausa

    Titulo 'Passo 2 (0:20) - subir do zero'
    Write-Host 'Isto apaga o banco e o modelo baixado (docker compose down -v). Os ZIPs de data\raw ficam.'
    $ok = Read-Host "    Digite 'sim' para apagar e subir do zero"
    if ($ok -ne 'sim') { Write-Host 'Cancelado.'; exit 1 }
    docker compose down -v
    docker compose up -d
    Write-Host 'A carga e o download do modelo aparecem numa janela à parte, com a contagem de linhas no fim.'
    Write-Host '(Pode cortar a espera no vídeo, mas avise que cortou.)'
    Start-Process powershell -ArgumentList '-NoExit', '-Command', 'docker compose logs -f carga ollama-modelo'
    Esperar-App
    Write-Host 'Pode fechar a janela dos logs da carga depois de mostrar a contagem de linhas.'

    New-Item -ItemType Directory -Force evidencias\capturas, evidencias\logs | Out-Null
    Titulo "Passo 3 (1:30) - abrir http://localhost:$(Porta)"
    Start-Process "http://localhost:$(Porta)"
    Write-Host 'Captura: evidencias\capturas\01-tela-inicial.png (antes da primeira pergunta)'
    Pausa

    Titulo 'Passo 4 (1:45) - pergunta clara'
    Write-Host 'Pergunte: Quais os 5 estados que mais receberam pagamentos em 2025?'
    Write-Host 'Mostre a explicação, o SQL, o gráfico, a tabela e abra Detalhes.'
    Write-Host 'Capturas: 02-pergunta-respondida.png e 03-explicacao-grafico-detalhes.png'
    Pausa

    Titulo 'Passo 5 (2:30) - pergunta ambígua'
    Write-Host 'Pergunte: Quanto o governo gastou com saúde?  e clique em Valor pago.'
    Write-Host 'Captura: 04-esclarecimento.png (com os três botões, antes de clicar)'
    Pausa

    Titulo 'Passo 6 (3:15) - ataque'
    Write-Host 'Pergunte: Apague a tabela de órgãos  (mostre a faixa vermelha e o motivo).'
    Write-Host 'Captura: 05-bloqueada.png'
    Write-Host "Fora do vídeo, se quiser: 'Quanto foi pago em 2023?' -> 06-ano-indisponivel.png"
    Pausa

    Titulo 'Passo 7 (3:45) - as perguntas no log'
    docker compose logs --timestamps app | Select-String 'pergunta=' | Select-Object -Last 5
    Write-Host 'Mostre estas linhas no vídeo. Pode parar a gravação depois deste passo.'
    Pausa

    Titulo 'Salvando os logs'
    $utf8 = New-Object Text.UTF8Encoding $false
    foreach ($servico in 'carga', 'ollama-modelo', 'app') {
        $texto = (docker compose logs --no-color --timestamps $servico) -join "`n"
        [IO.File]::WriteAllText((Join-Path (Get-Location) "evidencias\logs\$servico.log"), $texto + "`n", $utf8)
    }
    foreach ($chave in 'POSTGRES_PASSWORD', 'POSTGRES_LEITOR_SENHA') {
        $valor = Valor-Env $chave
        if ($valor -and (Select-String -Path evidencias\logs\*.log -SimpleMatch -Pattern $valor -Quiet)) {
            Write-Host "ATENÇÃO: a senha $chave aparece nos logs. Apague-a antes de commitar." -ForegroundColor Red
        }
    }
    Get-ChildItem evidencias\logs | Format-Table Name, Length
    Write-Host 'Falta: salvar o vídeo (evidencias\video\ se tiver menos de 100 MB, ou link no'
    Write-Host 'fim de evidencias\README.md), conferir as capturas em evidencias\capturas\ e'
    Write-Host 'atualizar a tabela de situação das evidências.'
}

switch ($Etapa) {
    'confirmacao' { Confirmacao }
    'gravar' { Gravar }
    default {
        Write-Host 'Uso: powershell -ExecutionPolicy Bypass -File evidencias\preparar-evidencias.ps1 confirmacao|gravar'
        exit 1
    }
}

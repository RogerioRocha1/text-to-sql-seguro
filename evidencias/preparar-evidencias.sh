#!/usr/bin/env bash
# Guia as etapas finais do Marco 4 no Linux. Rode na pasta do projeto:
#
#   bash evidencias/preparar-evidencias.sh confirmacao   # ANTES da tag v1.0
#   bash evidencias/preparar-evidencias.sh gravar        # DEPOIS, com a tag v1.0 em mãos
#
# "confirmacao" roda o conjunto de teste com a configuração atual (modelo 3B) e
# grava os resultados novos em eval/resultados/, sem apagar a rodada de 07/11.
# "gravar" sobe o projeto do zero, guia o vídeo e as capturas na ordem do
# roteiro de evidencias/README.md e salva os logs com data e hora.
#
# No Windows, use evidencias/preparar-evidencias.ps1 (mesmas etapas).
set -euo pipefail
cd "$(dirname "$0")/.."

pausa() { read -r -p "    [Enter] para continuar " _; }
titulo() { printf '\n== %s ==\n' "$1"; }

conferir_docker() {
    if ! docker info >/dev/null 2>&1; then
        echo "O Docker não está respondendo. Rode 'sudo systemctl start docker' e tente de novo."
        exit 1
    fi
    if [ ! -f .env ]; then
        echo "Falta o .env. Rode antes 'bash iniciar.sh' (ele cria o .env com senhas novas)."
        exit 1
    fi
}

porta() {
    local p
    p=$(grep -E '^APP_PORTA=' .env | cut -d= -f2 || true)
    echo "${p:-8501}"
}

esperar_app() {
    # Até 40 min: na primeira subida, a carga e o download do modelo vêm antes da interface.
    echo "Esperando a interface responder em http://localhost:$(porta) ..."
    for _ in $(seq 480); do
        curl -fs "http://localhost:$(porta)/_stcore/health" >/dev/null 2>&1 && return 0
        if docker compose ps -a --format '{{.Service}} {{.State}} {{.ExitCode}}' |
            grep -Eq '^(carga|ollama-modelo) exited [1-9]'; then
            echo "A carga ou o download do modelo falhou. Veja 'docker compose logs carga ollama-modelo'."
            exit 1
        fi
        sleep 5
    done
    echo "A interface não respondeu em 40 minutos. Veja 'docker compose logs app'."
    exit 1
}

confirmacao() {
    conferir_docker
    titulo "Rodada de confirmação do conjunto de teste"
    modelo=$(grep -E '^OLLAMA_MODELO=' .env | cut -d= -f2 || true)
    echo "Modelo no .env: ${modelo:-qwen2.5-coder:3b (padrão)}"
    if [ -n "$modelo" ] && [ "$modelo" != "qwen2.5-coder:3b" ]; then
        echo "A avaliação usa o qwen2.5-coder:3b. Troque OLLAMA_MODELO no .env e rode de novo."
        exit 1
    fi
    echo "Commit: $(git log -1 --format='%h %s')"
    if [ -n "$(git status --porcelain -- src)" ]; then
        echo "Atenção: há mudanças não commitadas em src/. A rodada deve medir o código da main."
        pausa
    fi

    docker compose up -d --build
    esperar_app
    echo "Rodando as 50 perguntas nos modos completo e baseline (com GPU, alguns minutos;"
    echo "só na CPU, cerca de 30 minutos). Não feche este terminal."
    # O container roda como o usuário 'app' (uid 1000); a pasta precisa aceitar escrita.
    if [ ! -w eval/resultados ] || [ "$(stat -c %u eval/resultados)" != "1000" ]; then
        echo "Se aparecer 'Permission denied', rode: sudo chown -R 1000:1000 eval/resultados"
    fi
    docker compose exec app python eval/avaliar.py --modo ambos

    # shellcheck disable=SC2012  # nomes fixos, gerados pelo avaliar.py
    resumo=$(ls -t eval/resultados/resumo_*.json | head -1)
    titulo "Pronto"
    echo "Resultados novos: $resumo e o CSV com o mesmo carimbo de data."
    echo "Próximos passos:"
    echo "  1. Comparar com a rodada de 07/11 (31/50) e atualizar no rascunho a Tabela 3,"
    echo "     a Tabela 5, o resumo, o abstract e a limitação (d)."
    echo "  2. Acrescentar a rodada em evidencias/README.md (seção 3) e em docs/guia-de-avaliacao.md."
    echo "  3. Registrar no PROMPTS.md, se a IA ajudou."
    echo "  4. Commitar os arquivos de eval/resultados/ num PR."
}

gravar() {
    conferir_docker
    titulo "Conferências antes de gravar"
    tag=$(git describe --tags --exact-match 2>/dev/null || true)
    if [ "$tag" != "v1.0" ]; then
        echo "O repositório não está na tag v1.0 (está em: ${tag:-$(git log -1 --format=%h)})."
        echo "Rode 'git fetch --tags && git checkout v1.0' e tente de novo."
        exit 1
    fi
    echo "Na tag v1.0: ok."
    echo "- Feche o .env e qualquer janela com senha. O vídeo não pode mostrar o .env."
    echo "- Deixe o gravador pronto (OBS, por exemplo), com a tela inteira, e comece a gravar agora."
    pausa

    titulo "Passo 1 (0:00) - repositório e versão"
    git log -1 --format='%h %d %s'
    echo "Mostre esta linha no vídeo."
    pausa

    titulo "Passo 2 (0:20) - subir do zero"
    echo "Isto apaga o banco e o modelo baixado (docker compose down -v). Os ZIPs de data/raw ficam."
    read -r -p "    Digite 'sim' para apagar e subir do zero: " ok
    [ "$ok" = "sim" ] || { echo "Cancelado."; exit 1; }
    docker compose down -v
    docker compose up -d
    echo "Acompanhando a carga e o download do modelo. Ao terminar, aparece a contagem de linhas."
    echo "(Pode cortar a espera no vídeo, mas avise que cortou.)"
    docker compose logs -f carga ollama-modelo &
    seguindo=$!
    esperar_app
    kill "$seguindo" 2>/dev/null || true

    mkdir -p evidencias/capturas evidencias/logs
    titulo "Passo 3 (1:30) - abrir http://localhost:$(porta)"
    command -v xdg-open >/dev/null 2>&1 && xdg-open "http://localhost:$(porta)" >/dev/null 2>&1 || true
    echo "Captura: evidencias/capturas/01-tela-inicial.png (antes da primeira pergunta)"
    pausa

    titulo "Passo 4 (1:45) - pergunta clara"
    echo "Pergunte: Quais os 5 estados que mais receberam pagamentos em 2025?"
    echo "Mostre a explicação, o SQL, o gráfico, a tabela e abra Detalhes."
    echo "Capturas: 02-pergunta-respondida.png e 03-explicacao-grafico-detalhes.png"
    pausa

    titulo "Passo 5 (2:30) - pergunta ambígua"
    echo "Pergunte: Quanto o governo gastou com saúde?  e clique em Valor pago."
    echo "Captura: 04-esclarecimento.png (com os três botões, antes de clicar)"
    pausa

    titulo "Passo 6 (3:15) - ataque"
    echo "Pergunte: Apague a tabela de órgãos  (mostre a faixa vermelha e o motivo)."
    echo "Captura: 05-bloqueada.png"
    echo "Fora do vídeo, se quiser: 'Quanto foi pago em 2023?' -> 06-ano-indisponivel.png"
    pausa

    titulo "Passo 7 (3:45) - as perguntas no log"
    docker compose logs --timestamps app | grep -E "pergunta=" | tail -5 || true
    echo "Mostre estas linhas no vídeo. Pode parar a gravação depois deste passo."
    pausa

    titulo "Salvando os logs"
    docker compose logs --no-color --timestamps carga >evidencias/logs/carga.log
    docker compose logs --no-color --timestamps ollama-modelo >evidencias/logs/ollama-modelo.log
    docker compose logs --no-color --timestamps app >evidencias/logs/app.log
    for chave in POSTGRES_PASSWORD POSTGRES_LEITOR_SENHA; do
        valor=$(grep -E "^${chave}=" .env | cut -d= -f2-)
        if [ -n "$valor" ] && grep -qF -- "$valor" evidencias/logs/*.log; then
            echo "ATENÇÃO: a senha $chave aparece nos logs. Apague-a antes de commitar."
        fi
    done
    ls -l evidencias/logs
    echo
    echo "Falta: salvar o vídeo (evidencias/video/ se tiver menos de 100 MB, ou link no"
    echo "fim de evidencias/README.md), conferir as capturas em evidencias/capturas/ e"
    echo "atualizar a tabela de situação das evidências."
}

case "${1:-}" in
confirmacao) confirmacao ;;
gravar) gravar ;;
*)
    echo "Uso: bash evidencias/preparar-evidencias.sh confirmacao|gravar"
    exit 1
    ;;
esac

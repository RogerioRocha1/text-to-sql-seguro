#!/usr/bin/env bash
# Liga o assistente no Linux: confere o Docker, cria o .env na primeira vez,
# sobe os containers e abre o chat no navegador. Uso: bash iniciar.sh
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v docker >/dev/null 2>&1; then
    echo "O Docker não está instalado. Veja o passo 1 do README e rode este script de novo."
    exit 1
fi
if ! docker info >/dev/null 2>&1; then
    echo "O Docker não está respondendo. Rode 'sudo systemctl start docker' e tente de novo."
    echo "(Se aparecer 'permission denied', veja 'Problemas comuns' no README.)"
    exit 1
fi

senha() { head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
if [ ! -f .env ]; then
    echo "Primeira execução: criando o arquivo .env com senhas novas..."
    sed -e "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$(senha)/" \
        -e "s/^POSTGRES_LEITOR_SENHA=.*/POSTGRES_LEITOR_SENHA=$(senha)/" \
        .env.example >.env
fi
mkdir -p data/raw

porta=$(grep -E '^APP_PORTA=' .env | cut -d= -f2 || true)
porta=${porta:-8501}

echo "Subindo o banco, o modelo e a interface."
echo "Na primeira vez, isso leva de 10 a 30 minutos (baixa os dados e o modelo). Nas próximas, segundos."
if ! docker compose up -d --build; then
    echo "Algo deu errado ao subir. Últimas mensagens:"
    docker compose logs --tail 15 carga ollama-modelo app || true
    exit 1
fi

echo "Esperando a interface responder..."
for _ in $(seq 60); do
    if curl -fs "http://localhost:${porta}/_stcore/health" >/dev/null 2>&1; then
        echo "Pronto! Abra http://localhost:${porta} no navegador."
        echo "Para desligar: docker compose stop"
        command -v xdg-open >/dev/null 2>&1 && xdg-open "http://localhost:${porta}" >/dev/null 2>&1 || true
        exit 0
    fi
    sleep 2
done
echo "A interface não respondeu. Veja 'docker compose logs app' e 'Problemas comuns' no README."
exit 1

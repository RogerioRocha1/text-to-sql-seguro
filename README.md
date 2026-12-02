Disciplina - Projeto Integrador

**Integrantes:**
- Integrante 1: Rodrigo Santos - RA 2411288 - Curso - EAD_PROINT_100.DD-ADS-PI-10-74.2026.74
- Integrante 2: Rogério dos Santos Rocha - RA 2204760 - Curso - EAD_PROINT_100.DD-ESP-GTI-PI-73.2026.73
- Integrante 3: Thallia Silva de Oliveira - RA 2403084 - Curso - EAD_PROINT_100.DD-ESP-ADS-PI-73.2026.73
- Integrante 4: Thamiris de Oliveira e Silva - RA 2410630 - Curso - EAD_PROINT_100.DD-ADS-PI-10-74.2026.74

# Tema 9 · Assistente de dados com text-to-SQL seguro

Assistente que responde perguntas em português sobre despesas públicas federais. Ele gera SQL com um modelo aberto local, **valida a consulta antes de executar**, mostra tabela e gráfico e explica a consulta em linguagem simples.

Projeto da disciplina Projeto Integrador.

## Problema

Os dados de despesas federais são abertos, mas consultá-los exige saber SQL ou navegar por filtros técnicos. Um modelo de linguagem traduz perguntas em SQL, porém pode gerar consultas erradas, destrutivas ou caras. Este projeto mede quanto o esquema no prompt e uma etapa de validação melhoram a acurácia e a segurança.

## Arquitetura

![Arquitetura: pergunta, prompt com esquema, modelo local, validador, executor somente leitura e resposta](docs/arquitetura.svg)

- **Dados:** CSV de Orçamento da Despesa (anual) e Execução da Despesa (12 arquivos mensais) do Portal da Transparência, ano 2025, carregados no PostgreSQL pelo serviço `carga`. Sem dados de pessoas físicas: o nome do autor de emenda parlamentar é descartado e vira só a coluna `com_emenda`.
- **Esquema consultável:** `orgao`, `funcao`, `subfuncao`, `programa_acao`, `orcamento` e `execucao_mensal`, com comentários em tabelas e colunas que alimentam o prompt do modelo. Definido em [`esquema.py`](src/assistente_sql/esquema.py).
- **Modelo:** modelo aberto de código rodando no Ollama. Custo zero, sem chaves de API.
- **Validador:** aceita um único `SELECT` no dialeto do PostgreSQL; bloqueia escrita (inclusive escondida em `WITH`, `SELECT INTO` e `FOR UPDATE`), comandos administrativos, funções perigosas (`pg_sleep`, `pg_read_file`, `set_config`, `query_to_xml`, `dblink`...), dados da sessão (`user`, `current_query`), conversões `reg*` e `repeat`/`lpad` gigantes, schemas fora de `public` e tabelas fora da lista; aplica `LIMIT`; e recusa consultas com custo estimado pelo `EXPLAIN` acima de 1.000.000 ([calibração](eval/README.md)).
- **Esclarecimento:** antes de chamar o modelo, [`esclarecimento.py`](src/assistente_sql/esclarecimento.py) confere se a pergunta diz qual medida quer. "Quanto o governo gastou?" pode ser o valor empenhado, o liquidado ou o pago; "orçamento" pode ser o inicial ou o atualizado; e os dados cobrem só 2025. Nesses casos a tela pergunta e mostra as opções em botões.
- **Explicação:** [`explicacao.py`](src/assistente_sql/explicacao.py) descreve em português simples, a partir do SQL que vai ao banco, de onde vêm os dados, o que é mostrado, os filtros, o agrupamento e a ordem. O texto não é escrito pelo modelo, então descreve exatamente a consulta executada, inclusive quando ela está errada ([decisões DA-04 e DA-05](docs/decisoes-de-arquitetura.md)).
- **Defesa em camadas:** mesmo que o validador falhe, a aplicação consulta com o usuário `leitor`, que só tem `SELECT` no schema `public`, transações somente leitura e limite de 15 s por consulta ([`01-leitor.sh`](docker/postgres/01-leitor.sh)).

## Como rodar

Para **usar** o assistente, basta instalar o Docker e seguir os passos 1 a 5 abaixo. Os comandos são digitados num terminal: no Windows, o **PowerShell** (procure "PowerShell" no menu Iniciar); no Linux, o **Terminal**. Quando os comandos mudam de um sistema para o outro, eles aparecem separados.

Python só é necessário para quem vai mexer no código, rodar os testes ou fazer perguntas pela linha de comando: veja [Para desenvolvedores](#para-desenvolvedores).

> **Jeito mais rápido:** depois de instalar o Docker (passo 1) e baixar o projeto com `git clone https://github.com/RogerioRocha1/text-to-sql-seguro.git`, abra a pasta `text-to-sql-seguro` e dê dois cliques em **`iniciar.bat`** (no Linux: `bash iniciar.sh`). Ele abre o Docker Desktop se precisar, cria o `.env` com senhas novas na primeira vez, sobe tudo e abre o chat no navegador. Para desligar, dê dois cliques em **`parar.bat`** (no Linux: `docker compose stop`). Os passos 2 a 5 abaixo mostram o que o atalho faz, um por um.

### Instalação e execução com Docker (Marco 2)

O projeto inteiro roda em containers: o banco PostgreSQL, a carga dos dados do Portal da Transparência, o modelo de IA (Ollama) e a interface de chat (Streamlit). Um único `docker compose up` sobe tudo.

#### 1. Instalar as dependências

**O que precisa instalar**

| Programa | Obrigatório? | Para quê |
| --- | --- | --- |
| Docker (Docker Desktop no Windows, Docker Engine no Linux) | Sim | Rodar todos os serviços |
| Git | Sim | Baixar o repositório |
| Driver NVIDIA atualizado | Não | Rodar o modelo na GPU, bem mais rápido (veja o passo 2) |
| Python 3.11 ou mais novo | Não | Só para desenvolver: rodar os testes e as perguntas pela linha de comando |

**O que não precisa instalar:** PostgreSQL, Ollama, Streamlit e as bibliotecas Python da aplicação já vêm nos containers. Se o Ollama já estiver instalado direto no computador, feche-o antes de subir o projeto, porque os dois disputam a porta 11434.

**Requisitos da máquina**

- **Disco:** cerca de 12 GB livres (imagem do Ollama, 8,5 GB, a maior parte bibliotecas de GPU; modelo `qwen2.5-coder:3b`, 1,9 GB; banco, dados e imagem da aplicação, cerca de 2 GB).
- **Memória:** 4 GB de RAM livres para o Docker. O modelo 3B ocupa cerca de 2,2 GB quando carregado. No Windows, o Docker Desktop usa por padrão até metade da RAM do computador.
- **Internet:** só na primeira execução, para baixar imagens, dados e modelo.

**Qual modelo usar**

| Máquina | `OLLAMA_MODELO` no `.env` | Memória do modelo | Preparo ao abrir | 1ª pergunta | Seguintes |
| --- | --- | ---: | ---: | ---: | ---: |
| Sem GPU (padrão) | `qwen2.5-coder:3b` | 2,2 GB | ~30 s | ~8 s | ~8 a 10 s |
| GPU NVIDIA com menos de 6 GB | `qwen2.5-coder:3b` | 2,2 GB | ~2 s | ~1 s | ~1 a 3 s |
| GPU NVIDIA com 6 GB ou mais | `qwen2.5-coder:7b` | 5,5 GB | ~4 s | ~2 s | ~3 s |

Os tempos foram medidos em 25/11/2026, sem GPU numa CPU limitada a 4 núcleos e 8 GB e com GPU numa RTX 3050 de 6 GB. O preparo roda em segundo plano quando o app abre: carrega o modelo e lê o esquema. Se a pergunta chegar antes de ele terminar, ela espera.

O 7B ocupa 4,7 GB de disco e, **na CPU, leva o dobro do tempo** do 3B (1ª pergunta de 89 s sem preparo). Ele também não cabe no Docker de uma máquina com 8 GB de RAM. O benchmark do Marco 3 foi feito com o 3B. O 1.5B foi testado e descartado: errou 2 de 3 perguntas simples.

**Windows 10/11 (máquina local)**

O Docker Desktop roda os containers numa VM Linux leve do WSL2, então o WSL vem primeiro.

1. No PowerShell **como administrador**: `wsl --install` e reinicie o computador.
2. Instale o [Docker Desktop](https://docs.docker.com/desktop/setup/install/windows-install/) com a opção "Use WSL 2" marcada (padrão).
3. Instale o [Git for Windows](https://git-scm.com/download/win).
4. Abra o Docker Desktop e espere o status "Engine running". Depois, num terminal **novo** (para pegar o PATH atualizado):

   ```powershell
   docker version            # precisa mostrar as seções Client e Server
   docker compose version
   ```

   Se aparecer `failed to connect to the docker API`, o Docker Desktop não está aberto.

**VM Linux (Ubuntu 22.04 ou 24.04)**

Instalação do Docker Engine pelo repositório oficial ([documentação](https://docs.docker.com/engine/install/ubuntu/)):

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
  https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Permite usar docker sem sudo (saia e entre de novo na sessão depois)
sudo usermod -aG docker $USER
```

Confira com `docker version` e `docker compose version`.

**GPU NVIDIA (opcional)**

- **Windows:** basta o driver NVIDIA atualizado; o Docker Desktop repassa a GPU pelo WSL2.
- **Linux:** além do driver, instale o [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html).

Para conferir se o Docker enxerga a placa: `docker run --rm --gpus all --entrypoint nvidia-smi ollama/ollama:0.40.13 -L` (deve listar a GPU). Depois, ative a GPU no `.env` (passo 2).

#### 2. Baixar o projeto e configurar

**Windows (PowerShell):**

```powershell
cd $HOME
git clone https://github.com/RogerioRocha1/text-to-sql-seguro.git
cd text-to-sql-seguro
Copy-Item .env.example .env
mkdir data\raw
notepad .env
```

**Linux:**

```bash
cd ~
git clone https://github.com/RogerioRocha1/text-to-sql-seguro.git
cd text-to-sql-seguro
cp .env.example .env
mkdir -p data/raw
nano .env
```

No `.env` que abriu, troque os valores de `POSTGRES_PASSWORD` e `POSTGRES_LEITOR_SENHA` por duas senhas diferentes e salve (no `nano`: Ctrl+O, Enter e Ctrl+X). Use **só letras e números**: a senha entra no endereço de conexão do banco, e símbolos como `@`, `:` ou `/` quebram a conexão. Para gerar senhas: `openssl rand -hex 16` (Linux) ou qualquer gerador de senhas. O `.env` está no `.gitignore` e nunca vai para o Git.

Para usar a GPU, descomente no `.env`, **antes** do `docker compose up`, a linha `COMPOSE_FILE` do seu sistema (`;` no Windows, `:` no Linux e no macOS).

> **Importante:** todos os comandos dos próximos passos são digitados **dentro da pasta `text-to-sql-seguro`**. Se fechar o terminal, abra outro e entre na pasta antes de continuar: `cd $HOME\text-to-sql-seguro` no Windows ou `cd ~/text-to-sql-seguro` no Linux.

#### 3. Subir

Os comandos são os mesmos no Windows e no Linux:

```bash
docker compose up -d
docker compose logs -f carga ollama-modelo
```

O primeiro sobe tudo em segundo plano. O segundo mostra o andamento da primeira carga e do download do modelo; quando os dois terminarem, aperte Ctrl+C para sair (isso não desliga nada).

O `docker compose up` faz, na ordem:

1. Sobe o PostgreSQL e o Ollama.
2. **Carga:** baixa cerca de 90 MB do Portal da Transparência e carrega o banco. Só roda se o banco estiver vazio.
3. **Modelo:** baixa o `OLLAMA_MODELO`. Só roda se o modelo ainda não estiver no volume.
4. Inicia a interface de chat.

Na primeira vez, isso leva de 10 a 30 minutos, dependendo da internet. Nas seguintes, sobe em segundos e sem internet.

Para subir passo a passo, em vez de tudo de uma vez:

```bash
docker compose up -d --wait db           # só o PostgreSQL
docker compose run --rm carga            # carrega os dados
docker compose up -d --wait ollama       # servidor do modelo
docker compose run --rm ollama-modelo    # baixa o modelo
docker compose up -d app                 # interface
```

A carga leva cerca de 1 a 2 minutos depois do download e termina com a contagem de linhas:

```text
orgao                   268 linhas
funcao                   29 linhas
subfuncao               102 linhas
programa_acao          2437 linhas
orcamento             26160 linhas
execucao_mensal      791013 linhas
```

A carga guarda os ZIPs em `data/raw/` (fora do Git) e não baixa de novo o que já existe. Ela roda numa única transação e recria as tabelas. Para forçar uma recarga: `docker compose run --rm carga python -m assistente_sql.carga`. Para só baixar, sem banco: `python -m assistente_sql.carga --so-baixar`.

#### 4. Abrir o chat

Com tudo no ar, abra **http://localhost:8501** no navegador. Para usar outra porta, defina `APP_PORTA` no `.env`.

Digite a pergunta em português e clique em **Perguntar**, ou clique numa das **perguntas sugeridas** na barra lateral. As sugestões de rankings e totais acertaram na avaliação; as de recursos mostram o pedido de esclarecimento e o bloqueio de uma tentativa de apagar dados. Exemplos:

- "Quais os 5 estados que mais receberam pagamentos em 2025, considerando só registros com UF informada?"
- "Quais foram os cinco programas e ações com maior valor pago em 2025?"
- "Qual foi o total pago em despesas de capital em 2025?"

Para cada pergunta, a tela mostra:

- se a consulta foi executada ou **bloqueada** pela validação, e o motivo;
- **o que a consulta faz**, em português simples;
- o SQL gerado;
- a tabela de resultado;
- um gráfico, quando o resultado tem uma categoria e um valor;
- em **Detalhes**, o tempo de cada etapa e o custo estimado.

Quando a pergunta é ambígua, por exemplo "Quanto o governo gastou com saúde?", a tela pergunta qual valor você quer (pago, empenhado ou liquidado) e mostra as opções em botões. Ao clicar numa delas, a pergunta é refeita com a escolha.

Ao abrir, o app prepara o modelo em segundo plano: carrega o modelo e lê o esquema do banco, que tem cerca de 1.650 tokens. Enquanto isso, aparece o aviso "Preparando o modelo". O modelo fica carregado por 1 hora sem uso (`OLLAMA_KEEP_ALIVE`); depois disso, a próxima pergunta volta a demorar o tempo do preparo. Veja os tempos em [Qual modelo usar](#1-instalar-as-dependências).

Todos os endereços escutam só em `127.0.0.1`:

| Serviço | Endereço |
| --- | --- |
| Chat (Streamlit) | http://localhost:8501 |
| Banco (PostgreSQL) | `127.0.0.1:5432` |
| Modelo (API do Ollama) | http://localhost:11434 |

Numa VM remota, use túnel SSH em vez de abrir portas para a rede: `ssh -L 8501:localhost:8501 usuario@vm` e abra http://localhost:8501 no seu computador.

Para parar: `docker compose stop`. Para apagar tudo, inclusive banco e modelo: `docker compose down -v`.

#### 5. Conferir

Rode um comando por vez. No PowerShell, troque `curl` por `curl.exe`.

```bash
docker compose ps -a
curl http://localhost:8501/_stcore/health
docker compose exec db psql -U carga -d despesas -c "\dt+"
docker compose exec db psql -U carga -d despesas -c "SELECT f.nome, round(sum(e.valor_pago)/1e9, 1) AS pago_bi FROM execucao_mensal e JOIN funcao f ON f.codigo = e.codigo_funcao GROUP BY 1 ORDER BY 2 DESC LIMIT 5"
```

O que esperar, na ordem: `db`, `ollama` e `app` com situação "Up", e `carga` e `ollama-modelo` com "Exited (0)"; a resposta `ok`; as 6 tabelas; e as 5 funções com maior valor pago, em bilhões de reais.

O banco escuta só em `127.0.0.1:5432`. Para acessar de um cliente gráfico (DBeaver, pgAdmin) na própria máquina, use o usuário `leitor` e a senha `POSTGRES_LEITOR_SENHA` do `.env`. Numa VM remota, use um túnel SSH (`ssh -L 5432:localhost:5432 usuario@vm`) em vez de abrir a porta para a rede.

#### Problemas comuns

| Sintoma | Causa e solução |
| --- | --- |
| `no configuration file provided: not found` | O comando foi digitado fora da pasta do projeto. Entre nela (`cd text-to-sql-seguro`) e repita. |
| `failed to connect to the docker API` | Docker Desktop fechado (Windows) ou serviço parado (Linux: `sudo systemctl start docker`). |
| `permission denied ... docker.sock` | Usuário fora do grupo `docker`: rode o `usermod` acima e entre de novo na sessão. |
| `port is already allocated` na porta 5432 | Já existe um PostgreSQL na máquina. Mude `POSTGRES_PORTA` no `.env` (por exemplo, 5433). |
| `defina POSTGRES_PASSWORD no .env` | Faltou criar o `.env` a partir do `.env.example`. |
| `Permission denied: '/dados/...'` na carga (Linux) | `data/raw` foi criado pelo Docker como root. Rode `sudo chown -R 1000:1000 data/raw`. |
| Trocou a senha no `.env` e o banco recusa | As senhas só são lidas na criação do volume. Para recriar do zero: `docker compose down -v` e suba de novo (apaga o banco; os ZIPs em `data/raw` ficam). |
| `port is already allocated` na 11434 | O Ollama instalado direto no computador está aberto. Feche-o ou mude `OLLAMA_PORTA` no `.env`. |
| `port is already allocated` na 8501 | Outro Streamlit está rodando. Feche-o ou mude `APP_PORTA` no `.env`. |
| http://localhost:8501 não abre | A primeira subida ainda está baixando dados ou o modelo: acompanhe com `docker compose logs -f carga ollama-modelo`. O `app` só inicia depois que os dois terminam. |
| "O modelo não respondeu" no chat | Modelo sem memória suficiente: veja `docker compose logs ollama`. Confira se o `.env` está com `OLLAMA_MODELO=qwen2.5-coder:3b` (um `.env` copiado antes de 25/11 vem com o 7B) ou aumente a memória do Docker Desktop (Settings > Resources). |
| Respostas muito lentas na CPU | Confira o modelo no `.env` (o 3B é o mais leve com qualidade aceitável) e se o Docker Desktop tem pelo menos 4 núcleos (Settings > Resources). A primeira pergunta depois de 1 hora parada volta a esperar o preparo do modelo. |
| `could not select device driver "nvidia"` | A GPU foi ativada no `.env`, mas o Docker não enxerga a placa. Instale o driver (e, no Linux, o NVIDIA Container Toolkit) ou comente a linha `COMPOSE_FILE`. |
| Sem espaço em disco durante o download | São necessários cerca de 12 GB com o 3B e 15 GB com o 7B. |

### Para desenvolvedores

Esta parte é opcional e precisa do Python 3.11 ou mais novo. Rode tudo **dentro da pasta `text-to-sql-seguro`**.

#### Ambiente Python

**Windows (PowerShell):**

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
```

Se aparecer um erro dizendo que a execução de scripts foi desabilitada, rode `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` (vale só para aquela janela) e ative de novo.

**Linux** (no Ubuntu, instale antes o `python3-venv` com `sudo apt-get install -y python3-venv`):

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -e ".[dev]"
```

Com o ambiente ativo, aparece `(.venv)` no começo da linha. Num terminal novo, rode de novo só a linha de ativação.

#### Testes automatizados

```bash
pytest -v
ruff check .
ruff format --check .
```

Os testes de custo que usam o banco real são pulados, a menos que `DATABASE_URL_LEITOR` esteja definida (veja abaixo) e o banco esteja no ar (passo 3).

#### Perguntas pela linha de comando

Com o banco e o Ollama no ar (passo 3), dá para perguntar sem a interface. Troque `<senha>` pela `POSTGRES_LEITOR_SENHA` do `.env`.

**Windows (PowerShell):**

```powershell
$env:DATABASE_URL_LEITOR="postgresql://leitor:<senha>@127.0.0.1:5432/despesas"
python -m assistente_sql.assistente "Quanto o Ministério da Saúde pagou em 2025?"
```

**Linux:**

```bash
export DATABASE_URL_LEITOR=postgresql://leitor:<senha>@127.0.0.1:5432/despesas
python -m assistente_sql.assistente "Quanto o Ministério da Saúde pagou em 2025?"
```

A saída mostra o SQL gerado, a explicação, a situação (`ok`, `esclarecimento`, `bloqueada`, `erro_execucao` ou `erro_modelo`), o motivo do bloqueio e o tempo de cada etapa. Em perguntas ambíguas, mostra o esclarecimento e a pergunta reescrita para cada opção; `--sem-esclarecimento` gera o SQL mesmo assim.

Variáveis de ambiente: veja `.env.example`. Nenhuma chave de API é necessária.

## Estrutura

```text
src/assistente_sql/   código da aplicação: carga, validador, gerador (Ollama), esclarecimento, explicação, fluxo ponta a ponta e interface (app.py)
tests/                testes automatizados
eval/                 perguntas de teste e de desenvolvimento, catálogo de ataques, scripts e resultados da avaliação
evidencias/           vídeo, logs, prints e índice das evidências
docs/                 documentação técnica (índice em docs/README.md) e trabalho de pesquisa em PDF
docker/postgres/      script de inicialização do banco (usuário somente leitura)
data/raw/             ZIPs baixados do Portal da Transparência (fora do Git)
iniciar.bat           atalho do Windows: liga o assistente e abre o chat (parar.bat desliga)
iniciar.sh            o mesmo atalho para Linux
```

## Andamento

- [x] Marco 1 · proposta técnica, repositório e CI rodando testes
- [x] Marco 2 · carga dos dados, fluxo ponta a ponta no Streamlit, Docker Compose
- [x] Marco 3 · MVP completo, 50 perguntas de referência, catálogo de ataques, baselines ([resultados](eval/README.md))
- [ ] Marco 4 · avaliação concluída, documentação técnica e evidências. Feito: explicação da consulta e pedido de esclarecimento (funcionalidades congeladas), [documentação técnica completa](docs/README.md), [índice de evidências](evidencias/README.md), rascunho da pesquisa (`docs/pesquisa-abnt-rascunho.pdf`), avaliação da clareza das explicações, conjunto de perguntas ambíguas (`eval/perguntas_ambiguas.jsonl`) e rodada de confirmação do conjunto de teste em 01/12 (33/50, 66%). Vídeo, logs e capturas de tela em `evidencias/` (02/12).

**Falta para a entrega final (até 02/12):**

- [ ] Versão final do trabalho de pesquisa em `docs/pesquisa-abnt.pdf`, nome exigido pelo enunciado (hoje só existe o rascunho), depois da revisão do grupo.
- [x] Decisão (aceito, corrigido ou descartado) e motivo em todos os registros do `PROMPTS.md` (os que estavam em branco foram preenchidos em 02/12 a partir do histórico do Git).
- [ ] Tag `v1.0` criada e enviada, com commits de todos os integrantes. Commits feitos depois da tag não são considerados, então ela vem por último.
- [ ] Link e captura da execução verde da CI na tag `v1.0` em `evidencias/ci/` e no [índice de evidências](evidencias/README.md#2-integração-contínua) (evidência 2).

[Situação de cada evidência](evidencias/README.md#situação-das-8-evidências).

## Integrantes e contribuição

| Integrante | Papel | Contribuição principal |
| --- | --- | --- |
| Thallia Silva de Oliveira | Dados e Qualidade | Marco 2: download e análise dos dados de 2025 do Portal da Transparência, conferência da carga no banco local, documentação da decisão sobre órgãos sem código (`docs/decisoes-de-dados.md`) e registro de uso de IA (`PROMPTS.md`); Marco 4 (26/11/2026): ficha de avaliação de clareza das 20 explicações (PDF e itens para formulário); perguntas ambíguas e de controle (`eval/perguntas_ambiguas.jsonl`, 20 ambíguas e 5 claras); execução do sistema na minha máquina e registros 028 e 029 no `PROMPTS.md`. |
| Rogério Rocha | Backend e Infraestrutura | Marco 1: proposta técnica, repositório, integração e revisão contínua. Marco 2: revisão do PR #2 e correções no validador (brecha de CTE) e na tabela de resultados. Marco 3 (17/11/2026): catálogo de 97 ataques (`eval/ataques.jsonl`, `eval/avaliar_ataques.py`, `tests/test_ataques.py`) com baseline sem validador; correção de 9 brechas do validador encontradas pelo catálogo; análise completa do baseline sem esquema (`eval/analise_erros.md`, seção 6); conjunto de desenvolvimento D01–D10 (`eval/perguntas_dev.jsonl`) e partição dev/teste; integração da avaliação da Thamiris (PR #3) e registros 019 a 022 no `PROMPTS.md`. Marco 4 (19 a 25/11/2026): explicação da consulta (`explicacao.py`) e pedido de esclarecimento (`esclarecimento.py`) com testes e scripts de avaliação; decisões de arquitetura DA-01 a DA-05; documentação técnica em `docs/`; índice de evidências; rascunho da pesquisa; registros 024 a 027 no `PROMPTS.md`. 30/11/2026: resultados de clareza e de esclarecimento na proposta técnica, no guia de avaliação e no rascunho da pesquisa (registro 031) |
| Thamiris de Oliveira e Silva | IA e Avaliação | Marco 3 (branch `feat/marco3-perguntas-referencia`): conjunto de 50 perguntas de referência com SQL e resultado esperado conferidos no banco (`eval/perguntas.jsonl`); avaliador automático `eval/avaliar.py`, que compara o assistente completo com um baseline sem esquema dinâmico e gera métricas em CSV/JSON; critério de comparação (valores em centavos, ordem exigida só em rankings) e reavaliação de resultados históricos; primeira rodada completa (31/50 acertos, 62%, contra 0/50 do baseline); análise dos 19 erros (`eval/analise_erros.md`) e registros 013 a 018 no `PROMPTS.md`. Marco 4 (01/12/2026): rodada de confirmação do conjunto de teste com a configuração atual (33/50, 66%, contra 0/50 do baseline), comparação pergunta a pergunta com 07/11 e registro da falha de tokenização na Q045 do baseline (`eval/README.md`); revisão dos PRs #8, #12 e #14; registro 032 no `PROMPTS.md` |
| Rodrigo Santos | Produto e Interface | Marco 2 (02/11/2026): estrutura Docker, Git no Windows e preparo do Marco 2; interface de chat em Streamlit (`app.py`) com pergunta, situação da consulta (executada ou bloqueada, com o motivo), SQL, tabela, gráfico e detalhes de tempo, custo e tokens; `apresentacao.py`, que converte o resultado e escolhe o gráfico (linha para mês, barras para categoria); serviço `app` no Docker Compose (o projeto sobe com um único comando); guia de instalação no README; testes da interface com `AppTest`; registros 010 e 012 no `PROMPTS.md`. Marco 4 (25/11/2026): desempenho da interface, com modelo 3B por padrão, preparo do modelo em segundo plano ao abrir o app (1ª pergunta na CPU de 37,9 s para 7,6 s), build mais rápido, medições de desempenho e guia de escolha do modelo |

**Contas no GitHub:** Rodrigo Santos faz commits como `rodrigo-santos-2411288` (`2411288@escolas.anchieta.br`). O commit `b3fac88` (carga dos dados do Marco 2) saiu pela conta pessoal `RodrigoRibeiroSantos`, que também é dele.

## Uso de IA

Ferramentas usadas na programação: Claude (chat), Claude Code (extensão do VS Code), ChatGPT (GPT-6) e Claude (Cowork, agente com acesso ao navegador). O registro das interações, com o que foi aceito, corrigido ou descartado, está em [`PROMPTS.md`](PROMPTS.md).

## Licenças

Código sob licença MIT (veja `LICENSE`). Dependências principais: SQLGlot (MIT), PostgreSQL (PostgreSQL License), psycopg (LGPL 3.0), Streamlit (Apache 2.0), Ollama (MIT). Modelos: `qwen2.5-coder:3b`, o padrão (Qwen Research License, só uso não comercial), e `qwen2.5-coder:7b`, opcional com GPU (Apache 2.0); veja [docs/dados-e-modelo.md](docs/dados-e-modelo.md#ficha-do-modelo). Dados: Portal da Transparência do Governo Federal (CGU), dados abertos.

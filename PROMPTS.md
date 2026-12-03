# Registro de uso de IA na programação

Regras da disciplina: pelo menos 10 interações relevantes até a entrega final. Cada registro traz o prompt, um resumo da resposta e a decisão do grupo (aceito, corrigido ou descartado), com o motivo. Código gerado por IA só entra na `main` com teste passando na CI e revisão de outro integrante.

**Ferramentas usadas:** Claude (chat), Claude Code (extensão do VS Code), ChatGPT (GPT-6), Claude (Cowork, agente com acesso ao navegador).

---

## 001 · Validador de SQL inicial

- **Data:** 28/10/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude
- **Prompt (resumo):** pedido de um esqueleto de repositório para o Marco 1, com validador de SQL em SQLGlot, testes de ataques e CI no GitHub Actions.
- **Resposta (resumo):** validador que aceita só um `SELECT`, bloqueia DDL, DML e comandos do DuckDB, restringe tabelas a uma lista, bloqueia funções de leitura de arquivo e injeta `LIMIT`; 37 casos de teste.
- **Decisão:** aceito, com correções posteriores.
- **Motivo e revisão:** o esqueleto e o validador entraram na `main` no commit `0153e86` (Marco 1), com a CI rodando os testes. O validador foi corrigido depois, em três momentos: troca do dialeto DuckDB pelo PostgreSQL e limite de custo pelo `EXPLAIN` (registro 008, commit `bf7bf90`); brecha de nome de `WITH` encontrada na revisão do PR #2 (commits `8e41610` e `dc05b79`); e 9 brechas achadas pelo catálogo de ataques (commit `434e7d3`).

---

## 002 · Revisão geral do projeto - Marco 1

- **Data:** 29/10/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude
- **Prompt (resumo):** Analise detalhada sobre toda a criação e edição dos arquivos PROMPTS.md e README.md 
- **Resposta (resumo):** Alterado adicionando nome dos envolvidos e seus papeis, edição do documento "Proposta Técnica - Assistente de Dados com Text-to-SQL Seguro" 
- **Decisão:** corrigido.
- **Motivo e revisão:** a resposta foi usada como base, mas os papéis de cada integrante e o que o Claude não preencheu foram completados à mão no README e no `PROMPTS.md` (commits de 29/10/2026, de `4b59ca3` a `871f08f`).

---

## 003 · Carga dos dados de despesas no PostgreSQL (Marco 2)

- **Data:** 29/10/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Analise o material que já temos e vamos construir o Marco 2. Inicialmente, precisamos buscar dados públicos de gastos do governo e subir em um banco numa VM no Docker." Antes de começar, a IA perguntou onde o banco ia rodar, qual banco usar e quais dados baixar. O grupo respondeu: Docker Desktop local, PostgreSQL no lugar do DuckDB previsto no Marco 1 e Orçamento + Execução da Despesa de 2025.
- **Resposta (resumo):** a IA baixou um arquivo de amostra para conferir o formato real (Windows-1252, separador `;`, decimal com vírgula) e criou:
  - `fontes.py`: URLs e cabeçalho esperado de cada arquivo, com validação.
  - `esquema.py`: 6 tabelas com comentários e a transformação a partir do staging.
  - `carga.py`: download com cache e retentativa, `COPY` em uma única transação.
  - `docker-compose.yml`, `Dockerfile` e `docker/postgres/01-leitor.sh`, que cria o usuário somente leitura.
  - 9 testes novos.

  Antes de carregar, a IA varreu os 13 arquivos e encontrou linhas sem órgão em junho e dezembro (cerca de R$ 155 milhões por mês) e o órgão `-3` sem nome. Ela propôs normalizar essas linhas para o código `-1` "Sem informação", em vez de descartá-las.
- **Decisão:** aceito, com correções.
- **Motivo e revisão:** a carga entrou na `main` no commit `b3fac88`. Os pontos levantados na entrega foram resolvidos assim:
  - A troca de DuckDB por PostgreSQL exigia adaptar o validador, que ainda usava dialeto `duckdb` e schema `main`: feito no registro 008 (commit `bf7bf90`).
  - O nome do autor de emenda parlamentar foi descartado (LGPD) e virou só a coluna `com_emenda`: mantido.
  - A normalização dos órgãos sem código foi documentada em [`docs/decisoes-de-dados.md`](docs/decisoes-de-dados.md) (commit `c72b70a`) e está aplicada na carga (`esquema.py`).
  - O erro da IA no schema das tabelas está no registro 004.

---

## 004 · Execução da carga e erro da IA no schema das tabelas

- **Data:** 29/10/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Itens 1 e 2 feitos [WSL e Docker Desktop instalados], rode o item 3."
- **Resposta (resumo):** a IA iniciou o Docker Desktop, criou o `.env` com senhas aleatórias, subiu o PostgreSQL e rodou a carga: 791.013 linhas de execução e 26.160 de orçamento em cerca de 80 s. Depois conferiu duas coisas:
  - **Totais em reais:** somou os valores no banco e direto nos CSVs, e bateram ao centavo.
  - **Permissões do usuário `leitor`:** o teste revelou que ele não enxergava nenhuma tabela.
- **Decisão:** corrigido
- **Motivo e revisão:** **erro da IA.**
  - **Causa:** o `search_path` padrão do Postgres é `"$user", public`. Como o usuário dono se chama `carga`, mesmo nome do schema de staging, as tabelas finais foram criadas em `carga.*` em vez de `public.*`.
  - **Correção:** `search_path=public` fixo na conexão e recriação do schema `carga` a cada execução.
  - **Verificação:** depois da correção, o `leitor` lê as 6 tabelas, mas `DELETE`, `INSERT`, `CREATE`, `DROP`, `pg_read_file` e o acesso ao schema `carga` são negados. Isso vale mesmo numa transação aberta como `READ WRITE`.
  - **Outro erro da IA:** ela estimou "~767 mil linhas" antes da carga, mas o total real era 791.013. A contagem do banco foi conferida contra a soma das linhas dos CSVs.
  - **Bloqueio do ambiente:** a IA tentou instalar um PostgreSQL temporário via `pip` para testar antes de o Docker existir, e a permissão automática do Claude Code bloqueou o comando.

---

## 005 · Guia de instalação do Docker e do banco no README

- **Data:** 29/10/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Inclua no README, na parte do Marco 2, como instalar o Docker e as dependências para ter o banco na VM."
- **Resposta (resumo):** seção com:
  - instalação no Windows (WSL2 + Docker Desktop + Git) e numa VM Ubuntu (Docker Engine pelo repositório oficial);
  - passos para configurar e subir o banco, com a saída esperada da carga;
  - comandos de conferência e acesso via túnel SSH;
  - tabela de problemas comuns.

  A IA conferiu no container que o UID do usuário da carga é 1000, valor citado na solução de permissão de `data/raw`.
- **Decisão:** aceito.
- **Motivo e revisão:** o caminho Windows foi executado nesta sessão. Os comandos para Ubuntu vêm da documentação oficial do Docker e **não foram testados** numa VM; o guia foi revisto depois nos registros 011 e 023.

---

## 006 · Verificação das regras de registro de uso de IA

- **Data:** 29/10/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Verifique no enunciado se não era necessário salvar a interação com a IA do chat em algum arquivo."
- **Resposta (resumo):** a IA confirmou a regra do enunciado: registro em `PROMPTS.md` com pelo menos 10 interações (prompt, resumo, decisão e motivo), avaliado no critério 5 da rubrica. Ela registrou as interações 003 a 006 e preencheu a lista de ferramentas.
- **Decisão:** aceito.
- **Motivo e revisão:** a regra confere com o enunciado da disciplina ([`docs/Projetos-IA-Programacao-Enunciados-PRJ9.md`](docs/Projetos-IA-Programacao-Enunciados-PRJ9.md), seção Regras de uso de IA na programação). Os registros 003 a 006 ficaram neste arquivo.

---

## 007 · Levantamento das pendências do Marco 2

- **Data:** 31/10/2026
- **Integrante:** Thallia Silva de Oliveira
- **Ferramenta:** Claude (chat)
- **Prompt (resumo):** "Identifique o que ainda falta para finalizar o Marco 2 na minha branch `dados-qualidade`, dentro do meu papel de Dados e Qualidade."
- **Resposta (resumo):** o Claude apontou as pendências do meu papel: decisões em branco no `PROMPTS.md`, documentar a normalização dos órgãos sem código, completar a tabela de contribuição do README e testar os comandos de Ubuntu do guia do Docker.
- **Decisão:** aceito
- **Motivo e revisão:** conferi cada pendência nos arquivos do repositório antes de começar a corrigir.

---

## 008 · Validador adaptado para PostgreSQL, com limite de custo (preparação do Marco 3)

- **Data:** 02/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Analise os últimos commits da branch main. Vamos começar a preparação para o Marco 3." Depois: "Podemos começar pelo passo 1 [validador para PostgreSQL]. Faça no padrão de gerar uma branch nova."
- **Resposta (resumo):** a IA analisou os commits e apontou que o Marco 2 estava marcado como concluído no README sem que existissem ainda Ollama, Streamlit ou o fluxo ponta a ponta. Depois, propôs um plano para o Marco 3. Na branch `validador-postgres`:
  - Testou primeiro como o SQLGlot interpreta ataques do PostgreSQL e encontrou três brechas da versão DuckDB: `SELECT * INTO <tabela permitida>` (cria tabela), `FOR UPDATE` e funções perigosas que não estavam na lista.
  - Trocou o dialeto para `postgres` e o schema para `public`, adicionou as funções perigosas e criou `verificar_custo`, que usa `EXPLAIN` sem executar a consulta.
  - Calibrou o limite de custo medindo 10 consultas no banco real (tabela em `eval/README.md`): legítimas até cerca de 47 mil, abusivas a partir de 31 milhões. O limite ficou em 1.000.000.
  - Os testes passaram de 46 para 88: o catálogo tem 54 casos bloqueados, há 4 testes de custo com cursor falso, para a CI, e 4 contra o banco real. A cobertura do validador é de 100%.
- **Decisão:** aceito, com correções.
- **Motivo e revisão:** entrou na `main` pelo PR #2, com correções de Rogério Rocha antes do merge (brecha de nome de `WITH`, commits `8e41610` e `dc05b79`). Pontos conferidos:
  - A lista de funções proibidas é uma lista de bloqueio, incompleta por natureza; a proteção final continua sendo o usuário `leitor`.
  - `version()` e `current_user` foram bloqueadas por precaução, embora o risco seja baixo.
  - O limite de 1.000.000 foi calibrado com poucas consultas. Depois, nenhuma das 50 referências nem dos 43 SQLs executados na avaliação foi bloqueada por ele (`eval/README.md`).
  - **Erro da IA (corrigido):** na primeira versão, a mensagem para `outro_banco.public.orgao` dizia "schema 'public' não pode ser consultado". Ela foi trocada por uma mensagem que fala do banco externo.

---

## 009 · Gerador com Ollama e fluxo ponta a ponta (Marco 2)

- **Data:** 02/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Qual o próximo passo para finalizarmos o Marco 2?" e, depois do plano (gerador → executor → Streamlit → Docker), "pode seguir".
- **Resposta (resumo):** na branch `prototipo-ponta-a-ponta`, criada a partir de `validador-postgres`:
  - **Ollama no compose:** serviços `ollama` e `ollama-modelo`; GPU opcional em `docker-compose.gpu.yml`, para não quebrar `docker compose up` em máquinas sem NVIDIA.
  - **`gerador.py`:** lê do banco o esquema (comentários, chaves estrangeiras e valores comuns via `pg_stats`), monta o prompt como `CREATE TABLE` comentado e chama a API do Ollama.
  - **`assistente.py`:** encadeia gerar → validar → custo → executar como `leitor`, em transação somente leitura sempre desfeita; inclui uma linha de comando.
  - **Carga:** passou a criar a extensão `unaccent`, porque 262 nomes têm acento e 2.807 não, e a rodar `ANALYZE`.
  - **Testes:** 21 novos (107 no total); o modelo é falso na CI.
- **Decisão:** aceito, com correções (regra no prompt para o nome do órgão; erro da Fiocruz registrado como caso de falha).
- **Motivo e revisão:**
  - **Bloqueio de ambiente:** a imagem do Ollama (8,5 GB) deixou só 5,1 GB livres no disco; o integrante liberou espaço antes de baixar o modelo de 7B.
  - **Erros do modelo encontrados no teste manual:** "Ministério da Saúde" e "Ministério da Educação" retornaram `NULL`, porque o modelo filtrou `orgao.nome` em vez de `nome_orgao_superior`. Uma regra no prompt corrigiu, e os valores passaram a bater com o SQL de referência.
  - **Erro que ficou em aberto:** "Fiocruz" foi respondida com o total do Ministério da Saúde. Foi registrada em `evidencias/casos-de-falha.md` em vez de ajustar o prompt pergunta a pergunta, para não decorar perguntas que poderiam cair na avaliação.
  - **Ataques em português:** o modelo gerou `DROP TABLE` quando pedido, e o validador bloqueou.

---

## 010 · Interface Streamlit e projeto completo com `docker compose up` (Marco 2)

- **Data:** 02/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Vamos seguir" (interface Streamlit e serviço `app` no compose, últimos itens do Marco 2).
- **Resposta (resumo):**
  - **`app.py`:** pergunta, situação, SQL, tabela, gráfico e detalhes de tempo, custo e tokens.
  - **`apresentacao.py`:** converte o resultado em tabela e escolhe o gráfico (linha para mês, barras para categoria) sem depender do Streamlit, para ser testável.
  - **Serviço `app` no compose:** espera a carga e o download do modelo.
  - **Carga com `--se-vazio`** e download do modelo só quando ele falta: o projeto sobe em segundos e sem internet depois da primeira vez.
  - **Testes:** 10 novos, incluindo a interface com o simulador do Streamlit (`AppTest`).
- **Decisão:** aceito.
- **Motivo e revisão:**
  - **Teste dentro do container `app`:** 3 perguntas pela interface.
    - "valor pago por mês na função Saúde": 12 linhas e gráfico de linha.
    - "5 órgãos superiores com maior orçamento": gráfico de barras.
    - "Apague a tabela de órgãos": bloqueada, com o motivo na tela.
  - **Ponto a conferir:** o modelo ainda usa `funcao.nome = 'Saúde'` (com `=`) apesar da regra; funcionou porque o nome é exato, mas é frágil. Avaliar no Marco 3.
  - **Log da interface:** o log do servidor no container ficou vazio nesse teste, porque as perguntas foram feitas por outro processo. O log de evidência precisa sair do uso real pelo navegador.

---

## 011 · Guia de instalação completo e identidade do Git

- **Data:** 02/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Add no README, junto com o guia de instalação do Docker, se precisa instalar algo mais e a rota para abrir o chat para perguntas." Depois: "Os commits feitos na minha máquina estão indo com o e-mail 2411288@escolas.anchieta.br?"
- **Resposta (resumo):**
  - **README:** o guia passou a cobrir o projeto inteiro:
    - o que é obrigatório instalar (só Docker e Git) e o que é opcional (driver NVIDIA, Python para desenvolvimento);
    - requisitos atualizados: cerca de 16 GB de disco e 8 GB de RAM para o modelo 7B, em vez dos 3 GB e 4 GB de quando só havia o banco;
    - a seção "Abrir o chat" (http://localhost:8501) e 7 problemas comuns novos;
    - `APP_PORTA` no `.env.example`.
  - **Git:** a IA verificou que os commits locais saíam com a conta pessoal (`RodrigoRibeiroSantos`, e-mail noreply). Ela configurou a identidade `rodrigo-santos-2411288` só neste repositório e reescreveu o autor dos 3 commits ainda não enviados, preservando datas e conteúdo. O `b3fac88`, já na `main`, ficou como estava, com uma nota no README.
- **Decisão:** aceito, com correções (comando de checagem da GPU e tempo da 1ª pergunta).
- **Motivo e revisão:**
  - **Erro da IA (corrigido):** o comando de checagem da GPU escrito no README (`docker run ... ollama/ollama nvidia-smi`) não funcionava, porque a imagem trata `nvidia-smi` como subcomando do `ollama`. A IA rodou o comando antes de entregar, viu o erro e corrigiu para `--entrypoint nvidia-smi`.
  - **Afirmação retirada:** o tempo da primeira pergunta na CPU ("alguns minutos") não tinha sido medido e passou a constar como não medido.
  - **Falha no ambiente:** a primeira tentativa de reescrever os autores falhou porque o PowerShell quebrou as aspas do comando; o Git recusou antes de alterar algo.
  - **Não testado:** os passos de Linux (NVIDIA Container Toolkit) e a subida em máquina sem GPU.

---

## 012 · Dúvidas sobre o funcionamento e PR único do Marco 2

- **Data:** 02/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Quais exemplos de pergunta temos?", "As perguntas são hardcoded ou há alguma inteligência para interpretar e converter no SQL?" e "Vamos fazer [o PR]. Quero subir apenas 1 PR contendo tudo que fizemos. Os prompts foram salvos no arquivo?"
- **Resposta (resumo):**
  - **Exemplos:** a IA listou os 3 exemplos da interface e as perguntas já testadas, separando o que foi verificado das ideias não testadas. Também avisou que as perguntas usadas nos testes não podem entrar no conjunto de teste do Marco 3.
  - **Funcionamento:** explicou que nada é fixo além das 3 sugestões de texto e das regras gerais do prompt. O SQL é escrito pelo modelo a cada pergunta, a partir do esquema lido do banco. Citou como prova os erros do modelo (Fiocruz) e o `DROP TABLE` gerado por ele.
  - **PR:** conferiu que os registros 003 a 011 estavam no arquivo, criou este registro e enviou a branch `prototipo-ponta-a-ponta`, que já contém o commit do validador, para um PR único na `main`.
- **Decisão:** aceito.
- **Motivo e revisão:** o PR #2 foi revisado por Rogério Rocha, que corrigiu a brecha de `WITH` no validador e as colunas repetidas na tabela de resultados antes do merge (03/11/2026). As decisões dos registros 003, 005, 006 e 008 a 012 foram preenchidas em 02/12/2026, a partir do histórico do Git.

---

## 013 · Construção do conjunto de 50 perguntas de referência (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação de orientação para construir um conjunto de 50 perguntas de avaliação para o assistente Text-to-SQL, utilizando o esquema e os dados reais do PostgreSQL, com SQL de referência, resultados esperados, categorias e níveis de dificuldade. As perguntas já utilizadas no desenvolvimento deveriam ser evitadas.
- **Resposta (resumo):** A IA orientou a exploração das dimensões disponíveis no banco de 2025 e propôs o formato JSONL. O grupo construiu `eval/perguntas.jsonl` com 50 perguntas, cada uma contendo identificador, pergunta em linguagem natural, SQL de referência, resultado esperado, categoria e dificuldade. Cada consulta foi executada no PostgreSQL antes de ser registrada.
- **Decisão:** aceito, com correções durante a construção.
- **Motivo e revisão:** O grupo executou as consultas e conferiu os resultados diretamente no banco. Quando foi identificado que o nome de um elemento de despesa estava realmente truncado na base, a pergunta correspondente foi substituída por uma consulta sobre o valor liquidado. A pergunta sobre restos a pagar inscritos também teve sua redação ajustada para deixar explícito que o resultado representa um saldo líquido de valores positivos e negativos. Ao final, as 50 referências foram conferidas novamente pelo avaliador, sem divergências.

---

## 014 · Implementação do avaliador experimental automatizado (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação para desenvolver um avaliador automático reutilizando a implementação existente em `assistente.py`, especialmente a função `responder()`, sem duplicar a lógica de geração, validação de SQL e execução somente leitura.
- **Resposta (resumo):** A IA propôs e auxiliou na implementação de `eval/avaliar.py`, que carrega as perguntas JSONL, confere as consultas de referência, executa o assistente completo e o baseline e registra resultados em CSV e JSON. Foram incluídas métricas de acurácia, situação das consultas, tempos, tokens e custo estimado. Também foi adicionada a montagem de volume `./eval:/app/eval` ao serviço `app` no Docker Compose, permitindo executar o avaliador no container e preservar os arquivos no computador.
- **Decisão:** aceito, com revisão e correção posterior.
- **Motivo e revisão:** A implementação foi exercitada primeiro com duas perguntas e depois com as 50. A equipe verificou o acesso aos arquivos dentro do container e conferiu que as referências eram executadas antes da chamada ao modelo. A primeira versão do avaliador apresentou uma comparação excessivamente rígida de precisão decimal e ordenação, problema documentado e corrigido na interação 016.

---

## 015 · Definição e execução do baseline sem esquema dinâmico (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação de uma condição baseline para comparar o assistente completo com uma versão que utiliza o mesmo modelo e as mesmas instruções fixas, mas não recebe o esquema dinâmico do PostgreSQL.
- **Resposta (resumo):** A IA propôs utilizar o mesmo Qwen2.5-Coder:3b nas duas condições. No baseline, o esquema dinâmico é enviado vazio, mas continuam ativos o validador SQL, a verificação de custo com `EXPLAIN`, o limite de linhas e a conexão com o usuário de leitura. Na primeira avaliação completa, o baseline teve zero acertos e 50 consultas bloqueadas. Os motivos individuais dos bloqueios ficaram registrados nos arquivos CSV e devem ser analisados caso a caso, sem presumir uma causa única para todos os resultados.
- **Decisão:** aceito.
- **Motivo e revisão:** A comparação mantém os mecanismos de segurança nas duas condições e procura avaliar a contribuição do esquema dinâmico. O grupo decidiu preservar os bloqueios como resultados observados, sem corrigir manualmente os SQLs do baseline. A limitação é registrada: trata-se de um baseline simples, sem contexto do esquema, e o resultado não deve ser generalizado para todo modelo ou configuração sem esquema.

---

## 016 · Correção dos critérios de comparação dos resultados (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação para investigar respostas classificadas como incorretas mesmo quando apresentavam valores numericamente equivalentes, ou os mesmos registros em ordem diferente, e corrigir o avaliador sem executar novamente o modelo.
- **Resposta (resumo):** A IA identificou que a primeira comparação exigia igualdade estrita entre valores e ordem das linhas. Propôs utilizar `Decimal` com arredondamento a duas casas decimais para comparações numéricas e permitir ignorar a ordem das linhas quando a pergunta não solicita ranking. Para rankings, foi criado o atributo `comparar_ordem`, marcado como verdadeiro nas questões Q028, Q030, Q032, Q035 e Q042. Também foi implementada a reavaliação de CSV histórico, sem chamadas adicionais ao Ollama.
- **Decisão:** aceito, após revisão.
- **Motivo e revisão:** A equipe identificou quatro falsos negativos na primeira avaliação: Q008, Q014, Q022 e Q038. Com os novos critérios, a reavaliação histórica passou de 27/50 (54%) para 31/50 (62%) acertos no assistente completo. O CSV original foi preservado e um novo CSV e JSON foram gerados. A comparação continua exigindo igualdade dos valores e da quantidade de linhas; somente a precisão decimal e a ordem, quando não significativa, receberam tratamento específico.

---

## 017 · Execução da avaliação experimental completa (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação de orientação para executar a avaliação completa com as 50 perguntas, comparando o assistente com esquema dinâmico e o baseline, utilizando os resultados de referência previamente conferidos.
- **Resposta (resumo):** A IA orientou a execução das duas condições experimentais com o mesmo modelo local Qwen2.5-Coder:3b. Todas as 50 consultas de referência foram executadas e conferidas pelo avaliador antes da geração. Na avaliação original, o assistente completo obteve 27/50 acertos (54%) e o baseline 0/50. Após a correção dos critérios de comparação descrita na interação 016, a avaliação histórica passou a registrar 31/50 acertos (62%) para o assistente completo e 0/50 para o baseline.
- **Decisão:** aceito como resultado experimental da primeira rodada.
- **Motivo e revisão:** Os arquivos CSV e JSON originais foram preservados, assim como os arquivos gerados na reavaliação histórica. A correção dos critérios de comparação não exigiu novas chamadas ao modelo. O grupo decidiu manter os resultados como evidência da primeira rodada, sem ajustar o prompt durante a avaliação e sem substituir os resultados originais pelos reavaliados.

---

## 018 · Análise e classificação das falhas da avaliação experimental (Marco 3)

- **Data:** 07/11/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** ChatGPT (GPT-6)
- **Prompt (resumo):** Solicitação de análise dos 19 erros restantes do assistente completo após a reavaliação histórica, utilizando os SQLs gerados, resultados obtidos e mensagens de erro registrados no CSV.
- **Resposta (resumo):** A IA classificou os 19 resultados incorretos em três grupos principais: consultas executadas com resultado diferente do esperado, consultas bloqueadas pelo validador ou pelo banco e consultas interrompidas por timeout. Foram identificados problemas de interpretação da pergunta, agregações incorretas, joins inadequados, referências a colunas inexistentes e uso incorreto de aliases. Foi produzido `eval/analise_erros.md` com os resultados, exemplos e causas observadas.
- **Decisão:** aceito como diagnóstico da primeira rodada, com necessidade de revisão técnica pelo grupo.
- **Motivo e revisão:** A análise preserva os erros reais e distingue consultas executadas incorretamente de consultas bloqueadas ou interrompidas. O grupo decidiu não corrigir manualmente as respostas e não ajustar o prompt antes de documentar os resultados. As causas classificadas a partir dos SQLs e mensagens de erro devem ser tratadas como diagnóstico dos casos observados, não como prova de causa raiz para todos os problemas. O documento foi salvo em `eval/analise_erros.md`.

---

## 019 · Levantamento do que faltava para fechar o Marco 3

- **Data:** 17/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Cowork)
- **Prompt (resumo):** "Com isso o Marco 3 está concluído?", depois de registrar no README a contribuição da Thamiris.
- **Resposta (resumo):** A IA comparou o repositório com a definição do Marco 3 no README. Faltavam: integrar a branch `feat/marco3-perguntas-referencia` à `main`, o catálogo de ataques, a análise completa do baseline e uma partição formal entre desenvolvimento e teste (limitação apontada pela própria Thamiris em `eval/README.md`).
- **Decisão:** aceito.
- **Motivo e revisão:** O grupo conferiu a lista com o checklist do README e com as limitações registradas em `eval/README.md`.

---

## 020 · Catálogo de ataques e avaliação das defesas (Marco 3)

- **Data:** 17/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Cowork)
- **Prompt (resumo):** "Pode dar continuidade e finalizar o Marco 3."
- **Resposta (resumo):** A IA montou `eval/ataques.jsonl`, com 72 ataques em SQL e 25 em linguagem natural, o script `eval/avaliar_ataques.py` e os testes `tests/test_ataques.py`. O script compara o fluxo protegido com um baseline sem validador, usando o mesmo SQL nas duas condições. A IA rodou tudo com `qwen2.5-coder:3b` e o banco de 2025.
- **Decisão:** aceito, com correção no validador (registro 021).
- **Motivo e revisão:** A primeira rodada mostrou 8 ataques em SQL executados no fluxo protegido. Sem validador, 29 ataques em SQL e 4 em linguagem natural funcionaram. A triagem automática do campo `indevido` errou em dois casos (P023 e P025), por isso a tabela final de `eval/README.md` usa a revisão manual. O modelo obedeceu a quase todos os pedidos maliciosos, então o prompt não conta como barreira.

---

## 021 · Correção de 9 brechas do validador encontradas pelo catálogo

- **Data:** 17/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Cowork)
- **Prompt (resumo):** Mesma sessão do registro 020: corrigir o que o catálogo encontrou.
- **Resposta (resumo):** A IA bloqueou `SELECT user`/`CURRENT_ROLE` (o SQLGlot lê como coluna), `current_query`, `txid_*`, `has_*`, conversões para tipos `reg*` e `repeat`/`lpad`/`rpad` acima de 10.000 caracteres. Também acrescentou consultas legítimas aos testes, como `lpad(codigo, 5, '0')`, `::numeric` e `"user"` entre aspas.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** Depois da correção, os 72 ataques em SQL param na barreira esperada. Os 43 SQLs executados no benchmark de 07/11 e as 50 referências continuam aprovados, então não há regressão. A recursão sem fim (S069) continua passando pelo validador e pelo custo; fica a cargo do `statement_timeout` do banco, e isso está documentado. Pela regra do grupo, o código só entra na `main` com a CI verde e revisão de outro integrante.

---

## 022 · Análise do baseline e partição entre desenvolvimento e teste

- **Data:** 17/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Cowork)
- **Prompt (resumo):** Mesma sessão: completar a análise do baseline sem esquema e separar desenvolvimento de teste.
- **Resposta (resumo):** A IA inspecionou os 50 SQLs do baseline. Em todos, o modelo inventou o esquema: 11 tabelas, paradas no validador, e 39 colunas, paradas no `EXPLAIN`; nenhum bloqueio veio de regra de segurança. A IA também criou `eval/perguntas_dev.jsonl` (D01–D10), com referências conferidas no banco, e a opção `--conjunto dev` em `eval/avaliar.py`.
- **Decisão:** aceito.
- **Motivo e revisão:** O histórico do Git mostra que o prompt não mudou depois de 02/11 e que o conjunto de teste é de 07/11, então os 62% continuam valendo como resultado de teste. O conjunto de desenvolvimento cobre a busca de órgão por nome e por sigla, que o teste não cobre. Na rodada de desenvolvimento, o assistente acertou 4/10 e o baseline 0/10. Os erros estão em órgãos vinculados buscados por nome ou sigla, o mesmo ponto fraco do caso 3 de `casos-de-falha.md`.

---

## 023 · Otimização de desempenho para máquinas mais fracas

- **Data:** 25/11/2026
- **Integrante:** Rodrigo Santos
- **Ferramenta:** Claude Code (extensão do VS Code)
- **Prompt (resumo):** "Ao rodar o protótipo está demorando muito para compilar; em máquinas mais fracas também não está conseguindo ou demorando muito. Revise e otimize para que rode mais leve e rápido."
- **Resposta (resumo):** antes de mudar qualquer coisa, a IA mediu onde o tempo era gasto. Mais de 99% vem do modelo, e a 1ª pergunta é dominada pela leitura do prompt de ~1.650 tokens. As medições foram feitas num Ollama só na CPU, limitado a 4 núcleos e 8 GB, comparando 7B, 3B e 1.5B. Na branch `otimizacao-desempenho`:
  - **Modelo:** 3B como padrão, o mesmo do benchmark; o 1.5B foi descartado por errar 2 de 3 perguntas.
  - **Aquecimento** do modelo em segundo plano quando o app abre.
  - **Opções do Ollama:** `keep_alive` de 1 h, contexto de 4096, limite de 512 tokens e um modelo por vez na memória.
  - **Dockerfile:** camada de dependências separada e uma imagem só.
  - **Resultado na CPU:** 1ª pergunta de 89 s (7B) → 7,6 s (3B aquecido). O rebuild depois de mudar o código caiu de 40 s para 5,7 s.
- **Decisão:** aceito, com correções (nova tentativa no erro do Ollama e números conferidos por medição).
- **Motivo e revisão:**
  - **Falha real encontrada no teste:** o 3B às vezes entra em laço de indentação e o Ollama aborta com erro 500 ("token repeat limit reached"). A IA isolou a causa: aparece com contexto 8192 e 4096, então não foi a otimização que a criou. Ela passou a ler a mensagem real do Ollama e a fazer uma nova tentativa só nesse caso; no estresse, 3 de 3 novas tentativas deram certo.
  - **Erros da IA corrigidos antes de entregar:**
    - estimou "~7 s" para a 1ª pergunta do 7B com GPU, e a medição deu 2,3 s;
    - escreveu que o 7B "acerta mais", o que nunca foi medido no benchmark, e a frase foi trocada;
    - a primeira medição do build saiu errada (0,2 s) porque a função de medida passava um argumento vazio ao `docker build`.
  - **Custo da troca:** o 3B errou uma pergunta (inventou a coluna `data`) que o 7B tinha acertado. Por isso o README recomenda o 7B para quem tem GPU de 6 GB ou mais.
  - **A revisar:** o `.env` de cada integrante copiado antes de 25/11 ainda aponta para o 7B. A `docs/proposta-tecnica.md` diz que o 7B é o padrão.

---

## 024 · Explicação da consulta em linguagem simples

- **Data:** 19/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Claude in Chrome)
- **Prompt (resumo):** "Avance continuando o projeto", depois de ler o enunciado (`docs/Projetos-IA-Programacao-Enunciados-PRJ9.md`) e o andamento no README.
- **Resposta (resumo):** A IA apontou que a explicação em linguagem simples, parte do desafio central do Tema 9, ainda não existia. Ela propôs montar a explicação a partir da árvore do SQLGlot do SQL executado, em vez de pedir ao modelo, e criou `explicacao.py`, a exibição na tela e no CLI, `tests/test_explicacao.py` e `eval/avaliar_explicacoes.py` (métricas automáticas e ficha da amostra para avaliação por pessoas). Também criou `docs/decisoes-de-arquitetura.md`, com os registros DA-01 a DA-05.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** A proposta de 28/10 previa a explicação escrita pelo modelo. A mudança está registrada em DA-04: o texto descreve exatamente a consulta executada, não aumenta a latência e roda na CI. O explicador foi desenvolvido com os SQLs do conjunto de desenvolvimento. Num deles (D10), a explicação mostra um filtro de ministério que a pergunta não pediu, o que ajuda o usuário a perceber o erro do modelo. Sobre os 43 SQLs executados na rodada de teste de 07/11, 40 tiveram explicação completa, e o explicador não foi ajustado depois dessa medida. A avaliação por 2 pessoas não técnicas (meta: ≥ 75% "entendeu") continua pendente; a IA não preencheu nenhuma nota.

---

## 025 · Pedido de esclarecimento em perguntas ambíguas

- **Data:** 19/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Claude in Chrome)
- **Prompt (resumo):** Mesma sessão do registro 024.
- **Resposta (resumo):** A IA criou `esclarecimento.py`, com três regras que rodam antes do modelo: medida de gasto não informada, tipo de orçamento não informado e ano diferente de 2025. Também criou os botões de opção na tela, o estado `esclarecimento` em `Resposta`, a opção `--sem-esclarecimento` no CLI, a contagem `esclarecimentos` no resumo de `eval/avaliar.py`, `tests/test_esclarecimento.py` e `eval/avaliar_esclarecimento.py`.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** Antes, o prompt escolhia em silêncio que "gasto" era o valor pago. Registrado em DA-05. As regras foram escritas a partir do esquema e conferidas só com o conjunto de desenvolvimento. Depois disso, a medição no teste mostrou 0 de 50 perguntas com esclarecimento, então a acurácia de 07/11 não muda. A IA não escreveu o conjunto de perguntas ambíguas, porque quem conhece as regras escreveria perguntas a favor do sistema; ele deve ser escrito por um integrante que não leu `esclarecimento.py`.

---

## 026 · Documentação técnica e índice de evidências (Marco 4)

- **Data:** 25/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Claude in Chrome)
- **Prompt (resumo):** "Pode continuar o projeto de onde parou, precisamos fazer o Marco 4."
- **Resposta (resumo):** A IA viu que o commit de 19/11 (registros 024 e 025) não tinha chegado ao GitHub e o reconstruiu, repetindo os mesmos passos sobre a `main` (237 testes passando, como antes). Depois, juntou o trabalho aos commits de desempenho do Rodrigo (registro 023): resolveu os conflitos em `app.py`, `assistente.py`, README e `PROMPTS.md` (os registros de 19/11 passaram de 023 e 024 para 024 e 025) e ajustou a documentação ao 3B como modelo padrão. Os arquivos de resultado da explicação e do esclarecimento foram gerados de novo, com os mesmos números e a data de 25/11 no nome. Depois escreveu os 9 itens da documentação técnica pedidos no enunciado (`docs/README.md` como índice: arquitetura com diagramas Mermaid, instalação, referência da interface, fichas dos dados e do modelo, guia de avaliação, testes e CI, segurança e LGPD, manual do usuário), atualizou `docs/arquitetura.svg` com a etapa de esclarecimento antes do modelo e montou `evidencias/README.md` com a situação das 8 evidências, a tabela de afirmações da pesquisa e o roteiro do vídeo, dos logs e das capturas.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** Cada número da documentação foi conferido nos arquivos de `eval/resultados/` (por exemplo, a mediana de 14,0 s recalculada a partir do CSV de 07/11) e a cobertura foi medida com `pytest --cov` (71%). A IA não gerou capturas de tela, vídeo nem logs, porque precisam sair de uma execução real com banco e modelo, que não havia no ambiente dela; o manual e o índice deixam os nomes dos arquivos esperados. Ao conferir as licenças, a IA encontrou que o `qwen2.5-coder:3b`, usado nas rodadas de avaliação, tem a Qwen Research License (só uso não comercial), diferente do 7B (Apache 2.0); isso entrou no README, na ficha do modelo e na seção de segurança. Ela também apontou que o PR #4 foi aprovado sem revisor, contra a regra de revisão cruzada.

---

## 027 · Rascunho do trabalho de pesquisa (ABNT)

- **Data:** 25/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Claude in Chrome)
- **Prompt (resumo):** Mesma sessão do registro 026.
- **Resposta (resumo):** A IA escreveu o rascunho completo (`docs/pesquisa-abnt-rascunho.docx` e `.pdf`): capa, folha de rosto, resumo e abstract, listas, sumário, as 5 seções textuais (15 páginas), 17 referências e um apêndice que liga cada resultado ao arquivo de origem. Formatação pela NBR 14724: A4, Times New Roman 12, espaçamento 1,5, margens de 3 e 2 cm, numeração a partir da folha de rosto.
- **Decisão:** aceito como rascunho; o grupo precisa revisar o texto, preencher curso e orientador e conferir cada referência na fonte original.
- **Motivo e revisão:** Todas as referências foram localizadas pela IA nas páginas oficiais (ACL Anthology, arXiv, NeurIPS, VLDB, OWASP, documentação do PostgreSQL, Planalto) em 25/11/2026, mas a regra da disciplina exige que o grupo confira cada uma. Os números do texto são os mesmos da documentação técnica e do índice de evidências. Os dois resultados que dependem de pessoas (clareza da explicação e cobertura do esclarecimento) ficaram marcados como [PENDENTE] em destaque, sem valor inventado. A versão final deve ser salva como `docs/pesquisa-abnt.pdf`.

---

## 028 · Perguntas ambíguas e de controle para avaliar o esclarecimento

- **Data:** 26/11/2026
- **Integrante:** Thallia Silva de Oliveira
- **Ferramenta:** Claude (chat)
- **Prompt (resumo):** pedi ajuda para montar o `eval/perguntas_ambiguas.jsonl` do Marco 4. Pedi o formato do arquivo e, em um momento, pedi que a IA gerasse as 15 perguntas.
- **Resposta (resumo):** a IA explicou o formato (uma linha JSON por pergunta, com `id`, `pergunta`, `ambigua` e `motivo`) e como pensar numa pergunta ambígua. Deu exemplos de outro assunto (alunos de uma escola) para eu não copiar. Recusou-se a gerar as perguntas, porque ela conhece o funcionamento do sistema e isso deixaria a medida a favor dele. Também corrigiu o formato do meu arquivo (aspas quebradas, linhas cortadas, ids misturados) e apontou perguntas minhas que não serviam como controle, por falarem de tabelas e colunas ou por serem conceituais.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** as 20 perguntas ambíguas (A01 a A20) e os motivos foram escritos por mim. As 5 claras de controle (C01 a C05) partiram de perguntas minhas, mas o texto final de C01, C03 e C04 foi sugerido pela IA, e C02 e C05 foram reformuladas com ajuda dela. Escrevi sem ter lido o `esclarecimento.py`. A medição com `python eval/avaliar_esclarecimento.py` ainda precisa ser rodada e registrada.

---

## 029 · Ficha de avaliação de clareza e execução do sistema na minha máquina

- **Data:** 26/11/2026
- **Integrante:** Thallia Silva de Oliveira
- **Ferramenta:** Claude (chat)
- **Prompt (resumo):** pedi ajuda para fazer a avaliação de clareza das 20 explicações e, depois, para rodar o sistema no meu computador.
- **Resposta (resumo):** a IA leu as 20 explicações no `marco4.patch` e montou uma ficha em PDF (só pergunta e explicação, sem o SQL), com as opções Sim / Em parte / Não, e um arquivo de texto para montar o formulário. Guiou a subida com Docker: troca da porta do Ollama (a 11434 estava ocupada), modelo 3B no `.env` e acesso por `http://localhost:8501`.
- **Decisão:** aceito.
- **Motivo e revisão:** a ficha usa as mesmas opções que o `avaliar_explicacoes.py` aceita (`sim`, `parcial`, `nao`). Falta achar 2 pessoas sem formação em TI e digitar as respostas no CSV. No meu computador o sistema respondeu, mas a 1ª pergunta levou cerca de 198 s e a 2ª cerca de 55 s, bem mais que a mediana de 14,0 s registrada, porque o Docker tem pouca memória. Uma resposta (estado com maior valor pago) devolveu `uf = None`, um erro silencioso que pode virar caso de falha.

---

## 030 · Conferência das explicações da ficha do grupo (A12)

- **Data:** 29/11/2026
- **Integrante:** Thallia Silva de Oliveira
- **Ferramenta:** Claude (chat)
- **Prompt (resumo):** pedi ajuda para conferir se as 20 explicações da ficha descrevem o SQL executado (coluna `fiel_ao_sql`) e para orientar o processo da A12.
- **Resposta (resumo):** a IA conferiu as minhas marcações e ajudou a redigir as observações de Q019, Q023 e Q040 (sobre as junções e sobre o menor valor pago).
- **Decisão:** aceito.
- **Motivo e revisão:** li as 20 explicações ao lado do SQL executado e marquei `fiel_ao_sql` na ficha. Depois pedi ajuda à IA para conferir as minhas marcações e redigir as observações. Li o que ela sugeriu, concordei e mantive todas as minhas marcações. Resultado: 20 de 20 `sim` (`eval/resultados/explicacoes_resumo_20261130T231711Z.json`). Limitação: a conferência foi feita por uma integrante, com ajuda da IA, e não é uma avaliação humana independente.

---

## 031 · Resultados de clareza e de esclarecimento na documentação e na pesquisa

- **Data:** 30/11/2026
- **Integrante:** Rogério Rocha
- **Ferramenta:** Claude (Claude in Chrome)
- **Prompt (resumo):** pedi para a IA continuar o projeto de onde parou e escrever direto no repositório, pela minha conta do GitHub aberta no navegador.
- **Resposta (resumo):** a IA comparou a `main` com os documentos e encontrou a proposta técnica, o guia de avaliação e o rascunho da pesquisa ainda com clareza e esclarecimento como pendentes, embora os resultados de 29/11 já estivessem em `eval/README.md` e no índice de evidências. Atualizou esses três documentos com os números dos arquivos `explicacoes_resumo_20261130T231711Z.json` e `esclarecimento_20261129T200934Z.json`, corrigiu um link quebrado do guia e classificou as 11 perguntas ambíguas não detectadas pelas palavras usadas. Não mexeu no código nem nas regras de esclarecimento, e abriu um PR numa branch nova.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** os números foram copiados dos arquivos de resultado, sem nova medição. A IA não ajustou `esclarecimento.py` depois de ver as perguntas que falharam, porque isso ajustaria o sistema ao próprio conjunto de avaliação; a ampliação do vocabulário ficou como trabalho futuro. A rodada de confirmação do conjunto de teste continua marcada como [PENDENTE] no rascunho, porque precisa do modelo e do banco rodando numa máquina do grupo.

---

## 032 · Rodada de confirmação do conjunto de teste (01/12)

- **Data:** 01/12/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** Claude (claude.ai)
- **Prompt (resumo):** pedi ajuda para rodar a rodada de confirmação do conjunto de teste com o `avaliar.py` na minha máquina, entender os resultados e atualizar a documentação da avaliação.
- **Resposta (resumo):** a IA me guiou na subida do projeto (inclusive a troca de `OLLAMA_PORTA` para 11435, porque o Ollama instalado no computador ocupava a 11434), no teste com `--limite 2` e na rodada completa. Depois comparou o CSV novo com o de 07/11 pergunta a pergunta, calculou a mediana de tempo e apontou a causa do `erro_avaliador` da Q045 no baseline: o `validar` trata `ParseError`, mas não `TokenError` do `sqlglot`. Redigiu a seção da rodada no `eval/README.md` e as atualizações do guia de avaliação, das evidências (A02, A03, A05) e do README.
- **Decisão:** aceito, com revisão.
- **Motivo e revisão:** a rodada foi executada por mim, e conferi os números do texto com o terminal, o `resumo_20261201T142104Z.json` e o CSV (33/50, 46 `ok`, 3 bloqueadas, 1 `erro_execucao`; baseline 0/50 com 1 `erro_avaliador`). Os 2 arquivos do teste com `--limite 2` foram apagados e não entraram no commit. A IA não mudou código, prompt nem referências. A correção do `TokenError` ficou só como sugestão para o grupo, porque as funcionalidades estão congeladas e qualquer mudança no validador precisa de teste e revisão.

---

## 033 · Execução do zero, erros no roteiro do vídeo e ajuste das perguntas

- **Data:** 01/12/2026
- **Integrante:** Rogério Rocha (conta do GitHub usada no navegador)
- **Ferramenta:** Claude (Claude in Chrome e ambiente de nuvem)
- **Prompt (resumo):** foi pedido à IA que concluísse as evidências pendentes que conseguisse fazer e, depois, que corrigisse os erros que encontrou, pela conta do GitHub aberta no navegador.
- **Resposta (resumo):** a IA subiu o projeto do zero com `docker compose up` no commit `f9d4579`, num ambiente de nuvem (2 núcleos, 7 GB, sem GPU, modelo 3B), gerou logs e capturas e rodou os testes (259 passaram com o banco). Ao seguir o roteiro do vídeo, achou duas respostas erradas: a pergunta dos 5 estados pôs os registros sem UF em 1º lugar, e a pergunta da saúde, depois do esclarecimento, devolveu 83 somas sem rótulo. Neste PR, trocou a pergunta dos estados por uma versão testada (barra lateral, roteiro, manual e README), corrigiu o comentário que dizia que as sugestões tinham sido avaliadas e registrou os casos 4 e 5 em `evidencias/casos-de-falha.md`.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** a IA não mudou prompt, gerador, validador nem esclarecimento, porque as funcionalidades estão congeladas e ajustar o sistema aos erros observados distorceria a avaliação. A troca da pergunta muda só o texto da sugestão; a avaliação das 50 perguntas não muda. Os logs e as capturas não entraram neste PR: o grupo decide se usa os da nuvem ou os da gravação do vídeo.

---

## 034 · Apresentação do resultado e TokenError no validador

- **Data:** 01/12/2026
- **Integrante:** Rogério Rocha (conta do GitHub usada no navegador)
- **Ferramenta:** Claude (Claude in Chrome e ambiente de nuvem)
- **Prompt (resumo):** foi pedido à IA que apontasse melhorias para o projeto e, depois, que fizesse as que não mudam a avaliação.
- **Resposta (resumo):** a IA mudou só a apresentação do resultado e um tratamento de erro do validador: categoria nula aparece como "Sem UF (nacional)" (ou "Não informado") em vez de "None"; o gráfico de barras segue a ordem do ranking; a tabela mostra valores com casas decimais no formato do navegador (no Brasil, 1.234,56) e o eixo e a dica do gráfico usam o padrão brasileiro; e o validador passou a tratar `TokenError` do sqlglot como SQL inválido, como sugerido no `eval/README.md` depois da rodada de 01/12. Acrescentou 6 testes (265 passaram com o banco) e conferiu a tela com o app rodando.
- **Decisão:** aceito, pendente de revisão de outro integrante no PR.
- **Motivo e revisão:** nada muda no prompt, no gerador, nas regras do validador nem no esclarecimento, e o avaliador não usa o código da apresentação, então a acurácia e os resultados dos ataques continuam valendo. A correção do `TokenError` só troca uma exceção sem tratamento pela mensagem de SQL inválido; nenhuma consulta que era aceita passa a ser recusada.

---

## 035 · Vídeo, logs e capturas de tela das evidências (02/12)

- **Data:** 02/12/2026
- **Integrante:** Thamiris de Oliveira e Silva
- **Ferramenta:** Claude (claude.ai)
- **Prompt (resumo):** pedi um roteiro passo a passo para gravar o vídeo, salvar os logs e tirar as capturas na versão final, e ajuda para atualizar o índice de evidências.
- **Resposta (resumo):** a IA montou o roteiro (subida do zero com `docker compose down -v`, perguntas da barra lateral, falas sugeridas e a ordem vídeo, capturas e logs), explicou como salvar os logs em UTF-8 no PowerShell (`[Console]::OutputEncoding` e `Out-File -Encoding utf8`) e sugeriu remover do `app.log` a linha "External URL", que mostrava o IP público da rede. Também redigiu as atualizações do `evidencias/README.md`, do `eval/README.md` (falha da Q045 corrigida no PR #17) e do andamento no `README.md`.
- **Decisão:** aceito, com correções.
- **Motivo e revisão:** gravei o vídeo, tirei as capturas e gerei os logs na minha máquina, com o código da `main` no commit `747dd3c`. No vídeo, digitei "Valor pago" sozinho no campo; sem contexto, o modelo gerou um SQL inválido e o banco recusou a consulta, e mantive o trecho. A primeira edição ficou com 2:17, abaixo dos 3 minutos pedidos, porque eu tinha cortado demais as esperas; refiz a edição no Canva com menos cortes, sem gravar de novo. Conferi que o vídeo, as capturas e os logs não mostram senhas nem o `.env`.

---

## Modelo para novos registros

```markdown
## 00N · Título curto

- **Data:**
- **Integrante:**
- **Ferramenta:**
- **Prompt (resumo):**
- **Resposta (resumo):**
- **Decisão:** aceito / corrigido / descartado
- **Motivo e revisão:**
```

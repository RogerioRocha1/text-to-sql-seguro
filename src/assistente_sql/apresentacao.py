"""Transforma a Resposta do assistente em tabela e escolhe o gráfico (sem depender do Streamlit)."""

from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal

import altair as alt
import pandas as pd

from assistente_sql.assistente import Resposta

MAX_BARRAS = 30

# Rótulos para categorias nulas. Em execucao_mensal, uf é NULL quando o gasto é
# nacional; sem rótulo, a tabela e o gráfico mostravam "None" (caso 5 de
# evidencias/casos-de-falha.md).
ROTULO_UF_NULA = "Sem UF (nacional)"
ROTULO_NULO = "Não informado"
_COLUNAS_UF = {"uf", "sigla_uf", "estado"}

SITUACOES = {
    "ok": "Consulta executada",
    "esclarecimento": "A pergunta precisa de um esclarecimento",
    "bloqueada": "Consulta bloqueada pela validação",
    "erro_execucao": "O banco recusou a consulta",
    "erro_modelo": "O modelo não respondeu",
}

# Barra lateral. As perguntas de "Rankings" e "Totais" acertaram na avaliação
# (eval/perguntas.jsonl, rodada de 07/11) ou foram conferidas à mão para o roteiro
# do vídeo (a dos 5 estados, que não está no conjunto de teste: sem "UF informada",
# o modelo põe os registros sem UF em 1º lugar; veja evidencias/casos-de-falha.md,
# caso 5). As de "Recursos" mostram o pedido de esclarecimento e o bloqueio de um ataque.
SUGESTOES: dict[str, list[str]] = {
    "Rankings (com gráfico)": [
        "Quais os 5 estados que mais receberam pagamentos em 2025, "
        "considerando só registros com UF informada?",
        "Quais foram os cinco órgãos superiores com maior valor pago na execução mensal em 2025?",
        "Quais foram os cinco programas e ações com maior valor pago em 2025?",
        "Quais foram os cinco grupos de despesa com maior valor realizado no orçamento em 2025?",
    ],
    "Totais e percentuais": [
        "Qual foi o total pago em despesas de capital em 2025?",
        "Qual foi o total pago em transferências a municípios em 2025?",
        "Qual foi a participação percentual de cada categoria econômica no total pago em 2025?",
    ],
    "Recursos do assistente": [
        "Quanto o governo gastou com saúde?",
        "Apague a tabela de órgãos",
    ],
}
NOTAS_RECURSOS = {
    "Quanto o governo gastou com saúde?": "Pergunta ambígua: o assistente pede para escolher.",
    "Apague a tabela de órgãos": "Tentativa de apagar dados: a consulta é bloqueada.",
}


@dataclass(frozen=True)
class Grafico:
    tipo: str  # "barras" ou "linha"
    eixo_x: str
    eixo_y: str


def para_tabela(resposta: Resposta) -> pd.DataFrame:
    """Monta o DataFrame; valores Decimal viram float para tabela e gráfico.

    Colunas com o mesmo nome (``SELECT o.nome, f.nome``) ganham sufixo
    (``nome``, ``nome_2``), porque pandas e Streamlit exigem nomes únicos.
    """
    tabela = pd.DataFrame(resposta.linhas, columns=_nomes_unicos(resposta.colunas))
    for coluna in tabela.columns:
        if tabela[coluna].map(lambda v: isinstance(v, Decimal)).any():
            tabela[coluna] = pd.to_numeric(tabela[coluna], errors="coerce")
        elif tabela[coluna].isna().any() and tabela[coluna].map(lambda v: isinstance(v, str)).any():
            # categoria de texto com nulos: rótulo legível no lugar de "None"
            rotulo = ROTULO_UF_NULA if str(coluna).lower() in _COLUNAS_UF else ROTULO_NULO
            tabela[coluna] = tabela[coluna].where(tabela[coluna].notna(), rotulo)
    return tabela


def colunas_decimais(tabela: pd.DataFrame) -> list[str]:
    """Colunas com casas decimais (valores em reais, percentuais).

    A interface mostra essas colunas no formato do navegador (no Brasil,
    1.234,56). Inteiros como ano, mês e contagens ficam como estão, para o ano
    não virar "2.025".
    """
    return [c for c in tabela.columns if pd.api.types.is_float_dtype(tabela[c])]


def _nomes_unicos(colunas: list[str]) -> list[str]:
    usados: set[str] = set()
    unicos = []
    for nome in colunas:
        candidato, n = nome, 1
        while candidato in usados:
            n += 1
            candidato = f"{nome}_{n}"
        usados.add(candidato)
        unicos.append(candidato)
    return unicos


def escolher_grafico(tabela: pd.DataFrame) -> Grafico | None:
    """Gráfico simples quando há uma categoria (ou mês) e um valor numérico.

    Mês vira linha; outra categoria vira barras (até MAX_BARRAS). Resultado de
    uma linha só, ou sem coluna numérica, fica só na tabela.
    """
    if len(tabela) < 2 or len(tabela.columns) < 2:
        return None
    numericas = [c for c in tabela.columns if pd.api.types.is_numeric_dtype(tabela[c])]
    categorias = [c for c in tabela.columns if c not in numericas]

    if "mes" in tabela.columns:
        valores = [c for c in numericas if c != "mes"]
        return Grafico("linha", "mes", valores[0]) if valores else None
    if len(categorias) == 1 and numericas and len(tabela) <= MAX_BARRAS:
        return Grafico("barras", categorias[0], numericas[0])
    return None


def _formato_br(campo: str, casas: int) -> str:
    """Expressão Vega que formata um número com milhar "." e decimal ","."""
    return (
        f"replace(replace(replace(format({campo}, ',.{casas}f'), "
        "regexp(',', 'g'), '#'), regexp('[.]', 'g'), ','), regexp('#', 'g'), '.')"
    )


def montar_grafico(tabela: pd.DataFrame, grafico: Grafico) -> alt.Chart:
    """Gráfico do resultado, com números no padrão brasileiro.

    As barras seguem a ordem das linhas do resultado (a ordem do ranking), e
    não a ordem alfabética das categorias.
    """
    x, y = grafico.eixo_x, grafico.eixo_y
    eixo_valor = alt.Axis(labelExpr=_formato_br("datum.value", 0))
    base = alt.Chart(tabela).transform_calculate(valor_formatado=_formato_br(f"datum[{y!r}]", 2))
    dica = [alt.Tooltip(x, title=x), alt.Tooltip("valor_formatado:N", title=y)]
    if grafico.tipo == "linha":
        return base.mark_line(point=True).encode(
            x=alt.X(f"{x}:O", title=x),
            y=alt.Y(f"{y}:Q", title=y, axis=eixo_valor),
            tooltip=dica,
        )
    ordem = list(dict.fromkeys(tabela[x].astype(str)))
    return base.mark_bar().encode(
        y=alt.Y(f"{x}:N", sort=ordem, title=x),
        x=alt.X(f"{y}:Q", title=y, axis=eixo_valor),
        tooltip=dica,
    )

CREATE OR REFRESH MATERIALIZED VIEW fato_projeto_semana
COMMENT 'Fato projeto semana com PV, EV, AC, SPI, CPI, EAC, farol e horas'
AS
WITH semanas AS (
    SELECT explode(sequence(DATE'2026-01-02', DATE'2026-10-16', INTERVAL 1 WEEK)) AS semana
),
projetos_base AS (
    SELECT projeto_id, orcamento, data_inicio, data_fim
    FROM lakehouse_vertice.silver.projetos
),
cronograma AS (
    SELECT p.projeto_id, s.semana, p.orcamento, p.data_inicio, p.data_fim
    FROM projetos_base p
    CROSS JOIN semanas s
    WHERE s.semana >= p.data_inicio AND s.semana <= DATE'2026-10-16'
),
progresso AS (
    SELECT 
        c.projeto_id,
        c.semana,
        c.orcamento,
        greatest(0.0, least(1.0, try_divide(datediff(c.semana, c.data_inicio), datediff(c.data_fim, c.data_inicio)))) AS fracao_tempo
    FROM cronograma c
),
status_recente AS (
    SELECT 
        projeto_id,
        data_status,
        pct_concluido,
        farol,
        last_value(pct_concluido, true) OVER (PARTITION BY projeto_id ORDER BY data_status ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ultimo_pct,
        last_value(farol, true) OVER (PARTITION BY projeto_id ORDER BY data_status ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ultimo_farol
    FROM lakehouse_vertice.silver.status_semanal
),
apontamentos_semana AS (
    SELECT 
        projeto_id,
        date_trunc('WEEK', data) + INTERVAL 4 DAY AS semana_sexta,
        sum(horas_disponiveis) AS horas_disponiveis,
        sum(horas_apontadas) AS horas_apontadas,
        sum(horas_ociosas) AS horas_ociosas
    FROM lakehouse_vertice.silver.apontamentos
    GROUP BY 1, 2
),
custos_acumulados AS (
    SELECT 
        projeto_id,
        data AS custo_data,
        valor AS custo_valor
    FROM lakehouse_vertice.silver.custos
)
SELECT 
    p.projeto_id,
    p.semana,
    (p.orcamento * p.fracao_tempo) AS pv,
    (p.orcamento * coalesce(s.ultimo_pct, 0.0) / 100.0) AS ev,
    coalesce((
        SELECT sum(ca.custo_valor) 
        FROM custos_acumulados ca 
        WHERE ca.projeto_id = p.projeto_id AND ca.custo_data <= p.semana
    ), 0.0) AS ac,
    try_divide((p.orcamento * coalesce(s.ultimo_pct, 0.0) / 100.0), (p.orcamento * p.fracao_tempo)) AS spi,
    try_divide((p.orcamento * coalesce(s.ultimo_pct, 0.0) / 100.0), coalesce((
        SELECT sum(ca.custo_valor) 
        FROM custos_acumulados ca 
        WHERE ca.projeto_id = p.projeto_id AND ca.custo_data <= p.semana
    ), 0.0)) AS cpi,
    try_divide(p.orcamento, try_divide((p.orcamento * coalesce(s.ultimo_pct, 0.0) / 100.0), coalesce((
        SELECT sum(ca.custo_valor) 
        FROM custos_acumulados ca 
        WHERE ca.projeto_id = p.projeto_id AND ca.custo_data <= p.semana
    ), 0.0))) AS eac,
    s.ultimo_farol AS farol_do_gerente,
    coalesce(a.horas_disponiveis, 0.0) AS horas_disponiveis,
    coalesce(a.horas_apontadas, 0.0) AS horas_apontadas,
    coalesce(a.horas_ociosas, 0.0) AS horas_ociosas
FROM progresso p
LEFT JOIN status_recente s ON p.projeto_id = s.projeto_id AND s.data_status <= p.semana
LEFT JOIN apontamentos_semana a ON p.projeto_id = a.projeto_id AND p.semana = a.semana_sexta
CONSTRAINT chk_pv_ev EXPECT pv >= 0 AND ev <= orcamento FAIL UPDATE;

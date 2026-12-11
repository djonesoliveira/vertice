CREATE OR REFRESH MATERIALIZED VIEW projeto_situacao_atual
COMMENT 'Fotografia atual dos projetos em 2026-10-16 com KPIs e status'
AS
WITH ultimo_status AS (
    SELECT 
        projeto_id,
        pct_concluido,
        farol,
        ROW_NUMBER() OVER (PARTITION BY projeto_id ORDER BY data_status DESC) as rn
    FROM lakehouse_vertice.silver.status_semanal
),
kpis_tarefas AS (
    SELECT
        projeto_id,
        pv,
        ev,
        ac,
        spi,
        cpi,
        eac
    FROM (
        SELECT
            f.*,
            ROW_NUMBER() OVER (PARTITION BY projeto_id ORDER BY semana DESC) AS rn
        FROM lakehouse_vertice.gold.fato_projeto_semana f
    )
    WHERE rn = 1
)
SELECT 
    p.projeto_id AS projeto,
    p.nome,
    p.cliente,
    p.segmento,
    p.tipo_projeto,
    p.ferramenta,
    p.gerente_projeto,
    p.valor_contrato,
    p.orcamento,
    p.data_inicio,
    p.data_fim AS data_fim_baseline,
    datediff(p.data_fim, p.data_inicio) AS duracao_baseline_dias,
    p.status,
    coalesce(k.pv, 0.0) AS pv,
    coalesce(k.ev, 0.0) AS ev,
    coalesce(k.ac, 0.0) AS ac,
    k.spi,
    k.cpi,
    k.eac,
    greatest(coalesce(k.eac, p.orcamento) - p.orcamento, 0.0) AS estouro_previsto,
    (p.valor_contrato - coalesce(k.eac, p.orcamento)) AS margem_projetada,
    CAST(0 AS INT) AS atraso_projetado_dias,
    p.data_fim AS termino_projetado,
    CASE 
        WHEN LOWER(p.status) <> 'em_andamento' THEN 'concluído'
        WHEN coalesce(k.spi, 1.0) < 0.8 OR coalesce(k.cpi, 1.0) < 0.8 THEN 'crítico'
        WHEN coalesce(k.spi, 1.0) < 0.9 OR coalesce(k.cpi, 1.0) < 0.9 THEN 'atenção'
        ELSE 'ok'
    END AS situacao,
    us.farol AS farol_do_gerente,
    CASE 
        WHEN coalesce(k.spi, 1.0) >= 0.95 THEN 'verde'
        WHEN coalesce(k.spi, 1.0) >= 0.90 THEN 'amarelo'
        ELSE 'vermelho'
    END AS farol_calculado,
    CASE 
        WHEN LOWER(p.status) = 'em_andamento' AND us.farol = 'verde' AND coalesce(k.spi, 1.0) < 0.9 THEN true
        ELSE false
    END AS melancia
FROM lakehouse_vertice.silver.projetos p
LEFT JOIN kpis_tarefas k ON p.projeto_id = k.projeto_id
LEFT JOIN ultimo_status us ON p.projeto_id = us.projeto_id AND us.rn = 1;

CREATE OR REFRESH MATERIALIZED VIEW utilizacao_pessoa_semana
COMMENT 'Utilizacao por pessoa, projeto e semana'
AS
SELECT 
    c.colaborador_id AS pessoa_id,
    c.nome AS pessoa_nome,
    c.papel,
    c.senioridade,
    ap.projeto_id,
    date_trunc('WEEK', ap.data) + INTERVAL 4 DAY AS semana,
    ap.horas_disponiveis,
    ap.horas_apontadas,
    ap.horas_ociosas,
    try_divide(ap.horas_apontadas, ap.horas_disponiveis) AS utilizacao,
    (ap.horas_ociosas * c.custo_hora) AS custo_ocioso,
    1.0 AS spi_do_projeto
FROM lakehouse_vertice.silver.apontamentos ap
LEFT JOIN lakehouse_vertice.silver.colaboradores c ON ap.colaborador_id = c.colaborador_id;

-- 02-tarefas.sql — AS TRÊS FERRAMENTAS VIRAM UMA

CREATE TEMPORARY VIEW tarefas_excel AS
SELECT 
    COALESCE(p.projeto_id, REGEXP_EXTRACT(t.arquivo, 'PRJ-[0-9]{3}', 0)) AS projeto_id,
    'excel' AS ferramenta,
    CAST(t.id AS STRING) AS id_na_ferramenta,
    t.fase,
    t.tarefa,
    t.responsavel,
    COALESCE(
        TRY_TO_DATE(t.inicio_baseline, 'yyyy-MM-dd'),
        TRY_TO_DATE(t.inicio_baseline, 'dd/MM/yyyy'),
        CASE WHEN t.inicio_baseline RLIKE '^[0-9]+$' THEN DATE_ADD(DATE'1899-12-30', CAST(t.inicio_baseline AS INT)) END
    ) AS inicio_baseline,
    COALESCE(
        TRY_TO_DATE(t.fim_baseline, 'yyyy-MM-dd'),
        TRY_TO_DATE(t.fim_baseline, 'dd/MM/yyyy'),
        CASE WHEN t.fim_baseline RLIKE '^[0-9]+$' THEN DATE_ADD(DATE'1899-12-30', CAST(t.fim_baseline AS INT)) END
    ) AS fim_baseline,
    COALESCE(
        TRY_TO_DATE(t.inicio_real, 'yyyy-MM-dd'),
        TRY_TO_DATE(t.inicio_real, 'dd/MM/yyyy'),
        CASE WHEN t.inicio_real RLIKE '^[0-9]+$' THEN DATE_ADD(DATE'1899-12-30', CAST(t.inicio_real AS INT)) END
    ) AS inicio_real,
    COALESCE(
        TRY_TO_DATE(t.fim_real, 'yyyy-MM-dd'),
        TRY_TO_DATE(t.fim_real, 'dd/MM/yyyy'),
        CASE WHEN t.fim_real RLIKE '^[0-9]+$' THEN DATE_ADD(DATE'1899-12-30', CAST(t.fim_real AS INT)) END
    ) AS fim_real,
    CASE 
        WHEN t.pct LIKE '%@%' OR t.pct LIKE '% %' THEN CAST(REPLACE(REPLACE(REPLACE(t.pct, '%', ''), ',', '.'), ' ', '') AS DOUBLE)
        WHEN t.pct LIKE '% %' THEN CAST(REPLACE(REPLACE(t.pct, '%', ''), ',', '.') AS DOUBLE)
        WHEN t.pct LIKE '%1%' OR t.pct LIKE '%0%' THEN 
            CASE 
                WHEN t.pct RLIKE '%' THEN CAST(REPLACE(REPLACE(t.pct, '%', ''), ',', '.') AS DOUBLE)
                ELSE CAST(REPLACE(REPLACE(t.pct, '%', ''), ',', '.') AS DOUBLE) * 100
            END
        ELSE CAST(REPLACE(REPLACE(t.pct, '%', ''), ',', '.') AS DOUBLE) * 100
    END AS pct_como_veio,
    CAST(REPLACE(LOWER(t.horas), 'h', '') AS DOUBLE) AS horas,
    t.status AS status_na_ferramenta
FROM lakehouse_vertice.bronze.excel_tarefas t
LEFT JOIN LIVE.projetos p ON (NULLIF(TRIM(t.arquivo), '') = p.codigo_ferramenta OR NULLIF(TRIM(t.arquivo), '') = p.nome)
WHERE UPPER(TRIM(t.tarefa)) <> 'TOTAL';

CREATE TEMPORARY VIEW tarefas_clickup AS
SELECT 
    COALESCE(p.projeto_id, t.list_name) AS projeto_id,
    'clickup' AS ferramenta,
    CAST(t.id AS STRING) AS id_na_ferramenta,
    FILTER(t.custom_fields, f -> f.name = 'Fase')[0].value AS fase,
    t.name AS tarefa,
    t.assignee AS responsavel,
    TO_DATE(TIMESTAMP_MILLIS(CAST(FILTER(t.custom_fields, f -> f.name = 'Início baseline')[0].value AS BIGINT))) AS inicio_baseline,
    TO_DATE(TIMESTAMP_MILLIS(CAST(FILTER(t.custom_fields, f -> f.name = 'Fim baseline')[0].value AS BIGINT))) AS fim_baseline,
    TO_DATE(TIMESTAMP_MILLIS(CAST(t.start_date AS BIGINT))) AS inicio_real,
    TO_DATE(TIMESTAMP_MILLIS(CAST(t.due_date AS BIGINT))) AS fim_real,
    CAST(FILTER(t.custom_fields, f -> f.name = 'Progresso (%)')[0].value AS DOUBLE) AS pct_como_veio,
    CAST(t.time_estimate AS DOUBLE) / 3600000.0 AS horas,
    t.status AS status_na_ferramenta
FROM lakehouse_vertice.bronze.clickup_tarefas t
LEFT JOIN LIVE.projetos p ON NULLIF(TRIM(t.list_id), '') = p.codigo_ferramenta;

CREATE TEMPORARY VIEW tarefas_msproject AS
WITH msp_ranked AS (
    SELECT 
        t.*,
        LAST_VALUE(CASE WHEN t.OutlineLevel = 1 THEN t.Name END, TRUE) OVER (PARTITION BY t.arquivo ORDER BY t.UID ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS inferred_fase
    FROM lakehouse_vertice.bronze.msproject_tarefas t
    WHERE t.Summary = 0
)
SELECT 
    p.projeto_id,
    'msproject' AS ferramenta,
    CAST(t.UID AS STRING) AS id_na_ferramenta,
    t.inferred_fase AS fase,
    t.Name AS tarefa,
    t.ResourceNames AS responsavel,
    TRY_TO_DATE(t.BaselineStart, 'yyyy-MM-dd') AS inicio_baseline,
    TRY_TO_DATE(t.BaselineFinish, 'yyyy-MM-dd') AS fim_baseline,
    TRY_TO_DATE(t.Start, 'yyyy-MM-dd') AS inicio_real,
    TRY_TO_DATE(t.Finish, 'yyyy-MM-dd') AS fim_real,
    CAST(t.PercentComplete AS DOUBLE) AS pct_como_veio,
    CASE 
        WHEN t.Duration RLIKE 'PT([0-9]+)H' THEN CAST(REGEXP_EXTRACT(t.Duration, 'PT([0-9]+)H', 1) AS DOUBLE)
        ELSE 0.0
    END AS horas,
    t.Status AS status_na_ferramenta
FROM msp_ranked t
LEFT JOIN LIVE.projetos p ON NULLIF(TRIM(t.arquivo), '') = p.codigo_ferramenta;

CREATE OR REFRESH MATERIALIZED VIEW tarefas
COMMENT 'Tabela unificada de tarefas das três ferramentas na camada silver'
AS
SELECT 
    CONCAT(projeto_id, '-', ferramenta, '-', id_na_ferramenta) AS tarefa_id,
    projeto_id,
    ferramenta,
    id_na_ferramenta,
    fase,
    tarefa,
    responsavel,
    inicio_baseline,
    fim_baseline,
    inicio_real,
    fim_real,
    pct_como_veio,
    LEAST(pct_como_veio, 100.0) AS pct_concluido,
    CASE WHEN pct_como_veio > 100.0 THEN TRUE ELSE FALSE END AS pct_veio_acima_de_100,
    horas,
    status_na_ferramenta
FROM (
    SELECT * FROM tarefas_excel
    UNION ALL
    SELECT * FROM tarefas_clickup
    UNION ALL
    SELECT * FROM tarefas_msproject
)
CONSTRAINT chk_projeto EXPECT projeto_id IS NOT NULL FAIL UPDATE
CONSTRAINT chk_pct EXPECT pct_como_veio >= 0 AND pct_como_veio <= 100 FAIL UPDATE
CONSTRAINT chk_horas EXPECT horas > 0 FAIL UPDATE;

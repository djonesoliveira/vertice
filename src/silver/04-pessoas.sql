-- 04-pessoas.sql

CREATE OR REFRESH MATERIALIZED VIEW colaboradores
COMMENT 'Colaboradores deduplicados e tipados na camada silver'
AS
WITH ranked_collab AS (
    SELECT 
        colaborador_id,
        nome,
        LOWER(TRIM(papel)) AS papel,
        senioridade,
        TRY_CAST(REPLACE(custo_hora, ',', '.') AS DOUBLE) AS custo_hora,
        TRY_TO_DATE(data_admissao, 'yyyy-MM-dd') AS data_admissao,
        TRY_TO_DATE(data_desligamento, 'yyyy-MM-dd') AS data_desligamento,
        ROW_NUMBER() OVER (PARTITION BY colaborador_id ORDER BY papel DESC) AS rn
    FROM lakehouse_vertice.bronze.colaboradores
)
SELECT 
    colaborador_id,
    nome,
    papel,
    senioridade,
    custo_hora,
    data_admissao,
    data_desligamento
FROM ranked_collab
WHERE rn = 1;

CREATE OR REFRESH MATERIALIZED VIEW apontamentos
COMMENT 'Apontamentos de horas com semanas normalizadas na camada silver'
AS
SELECT 
    colaborador_id,
    projeto_id,
    TRY_TO_DATE(semana_inicio, 'yyyy-MM-dd') AS data,
    DATE_ADD(TRY_TO_DATE(semana_inicio, 'yyyy-MM-dd'), 4) AS semana,
    TRY_CAST(REPLACE(horas_disponiveis, ',', '.') AS DOUBLE) AS horas_disponiveis,
    TRY_CAST(REPLACE(horas_apontadas, ',', '.') AS DOUBLE) AS horas_apontadas,
    TRY_CAST(REPLACE(horas_disponiveis, ',', '.') AS DOUBLE) - TRY_CAST(REPLACE(horas_apontadas, ',', '.') AS DOUBLE) AS horas_ociosas
FROM lakehouse_vertice.bronze.apontamentos;

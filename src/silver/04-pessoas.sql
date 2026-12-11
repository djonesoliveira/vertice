-- 04-pessoas.sql

CREATE OR REFRESH MATERIALIZED VIEW colaboradores
COMMENT 'Colaboradores deduplicados e tipados na camada silver'
AS
WITH ranked_collab AS (
    SELECT 
        id,
        nome,
        LOWER(TRIM(papel)) AS papel,
        email,
        ROW_NUMBER() OVER (PARTITION BY id ORDER BY papel) AS rn
    FROM lakehouse_vertice.bronze.colaboradores
)
SELECT 
    id AS colaborador_id,
    nome,
    papel,
    email
FROM ranked_collab
WHERE rn = 1;

CREATE OR REFRESH MATERIALIZED VIEW apontamentos
COMMENT 'Apontamentos de horas com semanas normalizadas na camada silver'
AS
SELECT 
    colaborador_id,
    projeto_id,
    TRY_TO_DATE(data, 'yyyy-MM-dd') AS data,
    DATE_ADD(TRY_TO_DATE(semana_inicio, 'yyyy-MM-dd'), 4) AS semana,
    CAST(horas AS DOUBLE) AS horas,
    atividade
FROM lakehouse_vertice.bronze.apontamentos;

-- 03-status-e-custos.sql

CREATE OR REFRESH MATERIALIZED VIEW status_semanal (
    CONSTRAINT chk_farol EXPECT (farol IN ('verde', 'amarelo', 'vermelho')) ON VIOLATION FAIL UPDATE
)
COMMENT 'Status semanal dos projetos na camada silver'
AS
SELECT 
    projeto_id,
    TRY_TO_DATE(data_status, 'yyyy-MM-dd') AS data_status,
    LOWER(TRIM(farol)) AS farol,
    TRY_CAST(REPLACE(pct_concluido, ',', '.') AS DOUBLE) AS pct_concluido,
    texto_status,
    CASE WHEN LOWER(TRIM(texto_status)) IN ('', 'n/a', 'ver ata da reunião', 'null') THEN TRUE ELSE FALSE END AS status_vazio
FROM lakehouse_vertice.bronze.status_semanal;

CREATE OR REFRESH MATERIALIZED VIEW custos
COMMENT 'Custos dos projetos na camada silver com estornos e semanas normalizadas'
AS
SELECT 
    projeto_id,
    TRY_TO_DATE(data, 'yyyy-MM-dd') AS data,
    DATE_ADD(DATE_TRUNC('WEEK', TRY_TO_DATE(data, 'yyyy-MM-dd')), 4) AS semana,
    CAST(REPLACE(valor, ',', '.') AS DECIMAL(18,2)) AS valor,
    CASE WHEN CAST(REPLACE(valor, ',', '.') AS DECIMAL(18,2)) < 0 THEN TRUE ELSE FALSE END AS estorno,
    categoria,
    descricao
FROM lakehouse_vertice.bronze.custos;

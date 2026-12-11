-- 01-projetos.sql — o cadastro do PMO (de-para da integração)
CREATE OR REFRESH MATERIALIZED VIEW projetos
COMMENT 'Cadastro de projetos PMO limpo e tipado na camada silver'
AS
SELECT 
    id AS projeto_id,
    nome,
    coalesce(
        try_to_date(data_inicio, 'yyyy-MM-dd'),
        try_to_date(data_inicio, 'dd/MM/yyyy')
    ) AS data_inicio,
    coalesce(
        try_to_date(data_fim, 'yyyy-MM-dd'),
        try_to_date(data_fim, 'dd/MM/yyyy')
    ) AS data_fim,
    LOWER(TRIM(ferramenta)) AS ferramenta_como_veio,
    CASE LOWER(TRIM(ferramenta))
        WHEN 'excel' THEN 'excel'
        WHEN 'clickup' THEN 'clickup'
        WHEN 'msproject' THEN 'msproject'
        WHEN 'ms project' THEN 'msproject'
        WHEN 'microsoft project' THEN 'msproject'
        WHEN 'planilha' THEN 'excel'
        WHEN 'sheets' THEN 'excel'
        ELSE LOWER(TRIM(ferramenta))
    END AS ferramenta,
    NULLIF(TRIM(codigo_ferramenta), '') AS codigo_ferramenta,
    status
FROM lakehouse_vertice.bronze.projetos
CONSTRAINT chk_data_inicio EXPECT data_inicio IS NOT NULL FAIL UPDATE;

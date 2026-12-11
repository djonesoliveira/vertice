-- 01-projetos.sql — o cadastro do PMO (de-para da integração)
CREATE OR REFRESH MATERIALIZED VIEW projetos
COMMENT 'Cadastro de projetos PMO limpo e tipado na camada silver'
AS
SELECT 
    projeto_id,
    nome_projeto AS nome,
    cliente,
    segmento,
    tipo_projeto,
    gerente_projeto,
    CAST(valor_contrato AS DECIMAL(18,2)) AS valor_contrato,
    CAST(orcamento_custo AS DECIMAL(18,2)) AS orcamento,
    COALESCE(
        try_to_date(data_inicio, 'yyyy-MM-dd'),
        try_to_date(data_inicio, 'dd/MM/yyyy')
    ) AS data_inicio,
    COALESCE(
        try_to_date(data_fim_baseline, 'yyyy-MM-dd'),
        try_to_date(data_fim_baseline, 'dd/MM/yyyy')
    ) AS data_fim,
    LOWER(TRIM(ferramenta)) AS ferramenta_como_veio,
    CASE
        WHEN LOWER(TRIM(ferramenta)) LIKE '%clickup%' THEN 'clickup'
        WHEN LOWER(TRIM(ferramenta)) LIKE '%project%' THEN 'msproject'
        WHEN LOWER(TRIM(ferramenta)) LIKE '%excel%'
            OR LOWER(TRIM(ferramenta)) LIKE '%planilha%'
            OR LOWER(TRIM(ferramenta)) LIKE '%sheets%' THEN 'excel'
        ELSE LOWER(TRIM(ferramenta))
    END AS ferramenta,
    NULLIF(TRIM(codigo_ferramenta), '') AS codigo_ferramenta,
    status
FROM lakehouse_vertice.bronze.projetos;


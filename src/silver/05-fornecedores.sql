-- 05-fornecedores.sql

CREATE OR REFRESH MATERIALIZED VIEW entregas_fornecedor
COMMENT 'Entregas de fornecedores normalizadas na camada silver'
AS
SELECT 
    entrega_id,
    projeto_id,
    fornecedor AS fornecedor_como_veio,
    CASE 
        WHEN REPLACE(LOWER(fornecedor), ' ', '') LIKE '%codeforge%' THEN 'CodeForge Consultoria Ltda'
        ELSE fornecedor
    END AS fornecedor,
    item,
    TRY_CAST(REPLACE(valor, ',', '.') AS DECIMAL(18,2)) AS valor,
    TRY_TO_DATE(data_pedido, 'yyyy-MM-dd') AS data_pedido,
    TRY_TO_DATE(data_prometida, 'yyyy-MM-dd') AS data_prometida,
    TRY_TO_DATE(data_entrega, 'yyyy-MM-dd') AS data_entrega,
    CAST(prazo_contratado_dias AS INT) AS prazo_contratado_dias,
    CASE WHEN data_entrega IS NOT NULL AND TRIM(data_entrega) <> ''
        THEN DATEDIFF(TRY_TO_DATE(data_entrega, 'yyyy-MM-dd'), TRY_TO_DATE(data_pedido, 'yyyy-MM-dd'))
        ELSE NULL
    END AS prazo_real_dias,
    CASE WHEN data_entrega IS NULL OR TRIM(data_entrega) = '' THEN TRUE ELSE FALSE END AS em_aberto,
    CASE 
        WHEN (data_entrega IS NULL OR TRIM(data_entrega) = '') AND TRY_TO_DATE(data_prometida, 'yyyy-MM-dd') < DATE'2026-10-16' THEN TRUE 
        ELSE FALSE 
    END AS em_atraso,
    CASE 
        WHEN data_entrega IS NOT NULL AND TRIM(data_entrega) <> '' THEN DATEDIFF(TRY_TO_DATE(data_entrega, 'yyyy-MM-dd'), TRY_TO_DATE(data_prometida, 'yyyy-MM-dd'))
        ELSE NULL
    END AS dias_de_atraso_na_entrega
FROM lakehouse_vertice.bronze.entregas_fornecedor;

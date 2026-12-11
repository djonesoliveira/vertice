-- 00-conferencia-bronze.sql
-- Validação das 9 tabelas da camada bronze contra contagem esperada (seed 42)

WITH expected AS (
    SELECT 'projetos' AS tabela, 60 AS esperado
    UNION ALL SELECT 'status_semanal', 3911
    UNION ALL SELECT 'excel_tarefas', 1663
    UNION ALL SELECT 'clickup_tarefas', 2119
    UNION ALL SELECT 'msproject_tarefas', 1260
    UNION ALL SELECT 'colaboradores', 523
    UNION ALL SELECT 'apontamentos', 30883
    UNION ALL SELECT 'custos', 23640
    UNION ALL SELECT 'entregas_fornecedor', 640
),
actual AS (
    SELECT 'projetos' AS tabela, COUNT(*) AS obtido FROM lakehouse_vertice.bronze.projetos
    UNION ALL SELECT 'status_semanal', COUNT(*) FROM lakehouse_vertice.bronze.status_semanal
    UNION ALL SELECT 'excel_tarefas', COUNT(*) FROM lakehouse_vertice.bronze.excel_tarefas
    UNION ALL SELECT 'clickup_tarefas', COUNT(*) FROM lakehouse_vertice.bronze.clickup_tarefas
    UNION ALL SELECT 'msproject_tarefas', COUNT(*) FROM lakehouse_vertice.bronze.msproject_tarefas
    UNION ALL SELECT 'colaboradores', COUNT(*) FROM lakehouse_vertice.bronze.colaboradores
    UNION ALL SELECT 'apontamentos', COUNT(*) FROM lakehouse_vertice.bronze.apontamentos
    UNION ALL SELECT 'custos', COUNT(*) FROM lakehouse_vertice.bronze.custos
    UNION ALL SELECT 'entregas_fornecedor', COUNT(*) FROM lakehouse_vertice.bronze.entregas_fornecedor
),
comparison AS (
    SELECT 
        e.tabela,
        e.esperado,
        COALESCE(a.obtido, 0) AS obtido
    FROM expected e
    LEFT JOIN actual a ON e.tabela = a.tabela
),
divergences AS (
    SELECT * FROM comparison WHERE esperado <> obtido
)
SELECT 
    CASE 
        WHEN (SELECT COUNT(*) FROM divergences) > 0 THEN 
            -- Força erro informando qual tabela divergiu e onde olhar (ingestao_data_lake)
            raise_error(CONCAT('Divergência encontrada na tabela bronze: ', (SELECT tabela FROM divergences LIMIT 1), '. Esperado: ', (SELECT esperado FROM divergences LIMIT 1), ', Obtido: ', (SELECT obtido FROM divergences LIMIT 1), '. Olhe a saída da tarefa ingestao_data_lake.'))
        ELSE 'Conferência Bronze OK: Todas as 9 tabelas batem com a contagem esperada.'
    END AS status_conferencia;

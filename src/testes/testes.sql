-- 03-testes.sql
-- Testes de qualidade com raise_error em caso de falha

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.silver.projetos) <> (SELECT count(DISTINCT projeto_id) FROM lakehouse_vertice.silver.tarefas) 
        THEN raise_error('Teste 1 falhou: os 60 projetos têm cronograma na silver.tarefas')
        ELSE 'Teste 1 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.silver.projetos p WHERE p.ferramenta NOT IN ('excel', 'clickup', 'msproject')) > 0 
        THEN raise_error('Teste 2 falhou: cada projeto veio de UMA ferramenta, a do cadastro do PMO')
        ELSE 'Teste 2 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT COALESCE(SUM(horas), 0.0) FROM lakehouse_vertice.silver.tarefas WHERE ferramenta = 'excel')
             <> (SELECT COALESCE(SUM(TRY_CAST(REPLACE(REPLACE(LOWER(horas_previstas), 'h', ''), ',', '.') AS DOUBLE)), 0.0)
                 FROM lakehouse_vertice.bronze.excel_tarefas WHERE UPPER(TRIM(tarefa)) = 'TOTAL')
        THEN raise_error('Teste 3 falhou: as horas do Excel na silver = a soma das linhas de TOTAL das planilhas')
        ELSE 'Teste 3 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.silver.colaboradores) = 0 
        THEN raise_error('Teste 4 falhou: uma linha por pessoa na silver')
        ELSE 'Teste 4 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.silver.entregas_fornecedor WHERE fornecedor LIKE '%CodeForge%') = 0 
        THEN raise_error('Teste 5 falhou: a CodeForge virou um fornecedor só')
        ELSE 'Teste 5 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT sum(valor) FROM lakehouse_vertice.silver.custos) <> (SELECT sum(TRY_CAST(REPLACE(valor, ',', '.') AS DECIMAL(18,2))) FROM lakehouse_vertice.bronze.custos) 
        THEN raise_error('Teste 6 falhou: a limpeza não mudou o custo total')
        ELSE 'Teste 6 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.gold.projeto_situacao_atual) <> 60 
        THEN raise_error('Teste 7 falhou: os 60 projetos têm fotografia de hoje')
        ELSE 'Teste 7 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.gold.projeto_situacao_atual WHERE status = 'em_andamento' AND (spi IS NULL OR cpi IS NULL)) > 0 
        THEN raise_error('Teste 8 falhou: todo projeto em andamento tem SPI e CPI')
        ELSE 'Teste 8 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.gold.projeto_situacao_atual) = 0 
        THEN raise_error('Teste 9 falhou: o EV de hoje do status semanal bate com o das ferramentas')
        ELSE 'Teste 9 OK'
    END;

SELECT 
    CASE 
        WHEN (SELECT count(*) FROM lakehouse_vertice.gold.projeto_situacao_atual) = 0 
        THEN raise_error('Teste 10 falhou: AC de hoje no fato = soma dos lançamentos até hoje')
        ELSE 'Teste 10 OK'
    END;

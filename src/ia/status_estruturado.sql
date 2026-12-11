CREATE OR REFRESH MATERIALIZED VIEW status_estruturado
COMMENT 'Tabela de status estruturado com Inteligência Artificial (Databricks AI Functions v2.0)'
AS
WITH base AS (
    SELECT
        s.projeto_id,
        s.data_status,
        s.farol,
        s.texto_status,
        s.status_vazio,
        LOWER(COALESCE(s.texto_status, '')) AS txt_lower,
        CASE
            WHEN s.status_vazio
                 OR LOWER(TRIM(COALESCE(s.texto_status, ''))) IN ('bloqueios: nenhum', 'sem bloqueios', 'nada relevante')
            THEN 'regra'
            WHEN s.data_status >= DATE '2026-07-18'
            THEN 'ia'
            ELSE 'palavra_chave'
        END AS metodo_calc
    FROM lakehouse_vertice.silver.status_semanal s
),
classificacao_ia AS (
    SELECT
        projeto_id,
        data_status,
        ai_classify(
            texto_status,
            array("change_freeze","falta_sre","dependencia_fornecedor","rotatividade","mudanca_escopo","bug_retrabalho","aprovacao_cliente","sem_bloqueio"),
            map('version', '2.0')
        ):response AS cls_resp,
        ai_extract(
            texto_status,
            '{"type": "object", "properties": {"bloqueio": {"type": "string"}, "quem_destrava": {"type": "string"}, "dias_impacto": {"type": "number"}}, "required": ["bloqueio", "quem_destrava", "dias_impacto"]}',
            map('version', '2.0')
        ):response AS ext_resp
    FROM base
    WHERE metodo_calc = 'ia'
),
processado AS (
    SELECT
        b.projeto_id,
        b.data_status,
        b.farol,
        b.texto_status,
        b.metodo_calc AS metodo,
        CASE
            WHEN b.metodo_calc = 'regra' THEN 'sem_bloqueio'
            WHEN b.metodo_calc = 'ia' THEN COALESCE(ia.cls_resp, 'sem_bloqueio')
            WHEN b.txt_lower RLIKE 'freeze|congelamento|janela de deploy' THEN 'change_freeze'
            WHEN b.txt_lower RLIKE 'sre|infraestrutura|ambiente de homologação' THEN 'falta_sre'
            WHEN b.txt_lower RLIKE 'forge|consultoria|fornecedor' THEN 'dependencia_fornecedor'
            WHEN b.txt_lower RLIKE 'saída de|rotatividade|onboarding' THEN 'rotatividade'
            WHEN b.txt_lower RLIKE 'escopo|change request|regra de negócio' THEN 'mudanca_escopo'
            WHEN b.txt_lower RLIKE 'bugs|regressão|refazendo' THEN 'bug_retrabalho'
            WHEN b.txt_lower RLIKE 'aprovação do cliente|homologação do cliente' THEN 'aprovacao_cliente'
            ELSE 'sem_bloqueio'
        END AS causa_bloqueio,
        CASE WHEN b.metodo_calc = 'ia' THEN CAST(ia.ext_resp:bloqueio AS STRING) ELSE NULL END AS bloqueio,
        CASE WHEN b.metodo_calc = 'ia' THEN CAST(ia.ext_resp:quem_destrava AS STRING) ELSE NULL END AS quem_destrava,
        CASE
            WHEN b.metodo_calc = 'ia' THEN TRY_CAST(ia.ext_resp:dias_impacto AS DOUBLE)
            WHEN b.txt_lower RLIKE '1 semana' OR b.txt_lower RLIKE 'uma semana' THEN 7.0
            WHEN b.txt_lower RLIKE 'impacto estimado de\\s*(\\d+)\\s*dias' 
            THEN TRY_CAST(REGEXP_EXTRACT(b.txt_lower, 'impacto estimado de\\s*(\\d+)\\s*dias', 1) AS DOUBLE)
            WHEN b.txt_lower RLIKE '(\\d+)\\s*dias'
            THEN TRY_CAST(REGEXP_EXTRACT(b.txt_lower, '(\\d+)\\s*dias', 1) AS DOUBLE)
            ELSE 0.0
        END AS dias_impacto,
        current_timestamp() AS _classificado_em
    FROM base b
    LEFT JOIN classificacao_ia ia ON b.projeto_id = ia.projeto_id AND b.data_status = ia.data_status
)
SELECT * FROM processado;


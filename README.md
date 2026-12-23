# Vértice - Data Lakehouse & PMO Analytics

Plataforma unificada de governança, ingestão de dados e inteligência de projetos baseada em **Databricks Asset Bundles (DABs)**, **Lakeflow Declarative Pipelines**, **Arquitetura Medalhão**, **Genie Agents (IA Conversacional)** e **Dashboards Gerenciais**.

---

## 1. Visão Geral do Projeto

O **Vértice** é um sistema corporativo de Gestão de Projetos (PMO Analytics) que integra e consolida informações de múltiplas ferramentas de mercado e fontes operacionais (Planilhas Excel, ClickUp, MS Project, sistemas de apontamento de horas, custos e entregas de fornecedores), permitindo também o acesso aos dados por gestores através de uma **conversação em chat com IA (Genie Agents)** e visualização por meio de **dashboards dedicados** com diversas visões analíticas.

### Arquitetura Adotada
- **Databricks Asset Bundles (DABs):** Orquestração e versionamento de infraestrutura como código (IaC) para implantação automatizada de jobs, pipelines e recursos no Databricks.
- **Lakeflow Declarative Pipelines & Arquitetura Medalhão:** Organização em três camadas lógicas no Unity Catalog (`lakehouse_vertice`), garantindo rastreabilidade, limpeza, modelagem dimensional e aplicação de Inteligência Artificial sobre os dados.
- **Genie Agents & Dashboards:** 
  - **Genie Agent:** Assistente inteligente integrado que possibilita aos gestores consultarem dados, indicadores e métricas dos projetos através de linguagem natural em uma simples conversa de chat.
  - **Dashboards Gerenciais:** Painéis interativos gerados com diversas visões estratégicas e operacionais dos dados consolidados do PMO.
- **Fontes de Dados Integradas:**
  - **Excel / Planilhas de Cronograma e Controle** (`excel_tarefas`, `projetos`, `status_semanal`)
  - **ClickUp** (`clickup_tarefas`)
  - **MS Project** (`msproject_tarefas`)
  - **Apontamentos de Horas e Colaboradores** (`colaboradores`, `apontamentos`)
  - **Controle Financeiro e Custos** (`custos`, `entregas_fornecedor`)
  - **Feriados e Integrações de API** (dados externos via ingestão Python/Boto3)
<img width="1093" height="513" alt="image" src="https://github.com/user-attachments/assets/00d47929-66b9-4e79-b66b-91fb1fb78995" />



---

## 2. Estrutura de Diretórios


Abaixo está a árvore comentada explicativa do repositório:

```text
c:\Users\djone\projetos\vertice\
├── databricks.yml                      # Configuração principal do Databricks Asset Bundle (DABs) e variáveis globais/targets
├── resources/
│   └── vertice.job.yml                 # Definição do Workflow (Job) 'vertice_farol' e do Pipeline 'vertice_medalhao'
├── src/
│   ├── bronze/                         # Scripts e artefatos de ingestão / conferência da camada bronze
│   ├── conferencia/
│   │   └── 00-conferencia-bronze.sql     # Script SQL de conferência e contagem das 9 tabelas da camada bronze
│   ├── silver/                         # Views materializadas da Camada Silver (Limpeza, unificação e tipagem)
│   │   ├── 01-projetos.sql               # Limpeza e unificação do cadastro de projetos do PMO
│   │   ├── 02-tarefas.sql                # Unificação de cronogramas (Excel, ClickUp, MS Project)
│   │   ├── 03-status-e-custos.sql        # Tratamento de status semanal e custos (com detecção de estornos)
│   │   ├── 04-pessoas.sql                # Deduplicação de colaboradores e normalização de apontamentos de horas
│   │   └── 05-fornecedores.sql           # Normalização de entregas de fornecedores e cálculo de atrasos
│   ├── gold/                           # Views materializadas da Camada Gold (Analytics, EVM e Indicadores)
│   │   ├── 01-fato-projeto-semana.sql    # Fato projeto-semana com EVM (PV, EV, AC, SPI, CPI, EAC) e horas
│   │   └── 02-situacao-e-pessoas.sql     # Fotografia atual (projeto_situacao_atual) e utilização de pessoas
│   ├── ia/
│   │   └── status_estruturado.sql        # Classificação de causas de bloqueio e extração de insights usando IA (Databricks AI Functions)
│   └── testes/
│       └── testes.sql                    # Suíte de testes de qualidade e assertividade com raise_error()
├── scripts/
│   ├── run_sql.py                      # Utilitário Python para execução de arquivos .sql statement por statement no Databricks
│   └── gerar_dashboard.py              # Script utilitário auxiliar de relatórios/dashboards
├── tests/
│   └── conftest.py                     # Configuração de testes unitários Python
└── fixtures/                           # Massa de dados e fixtures auxiliares
```

---

## 3. Arquitetura de Dados (Camadas)

O Lakehouse Vértice utiliza o Unity Catalog sob o catálogo `lakehouse_vertice` e divide-se em três camadas principais:

### Camada Bronze (Ingestão Bruta)
Armazena os dados brutos oriundos das fontes operacionais (armazenados em bucket S3 compatível / Supabase e populados por notebooks de ingestão).
- **Tabelas Ingeridas:**
  1. `projetos` (60 registros)
  2. `status_semanal` (3.911 registros)
  3. `excel_tarefas` (1.663 registros)
  4. `clickup_tarefas` (2.119 registros)
  5. `msproject_tarefas` (1.260 registros)
  6. `colaboradores` (523 registros)
  7. `apontamentos` (30.883 registros)
  8. `custos` (23.640 registros)
  9. `entregas_fornecedor` (640 registros)

### Camada Silver (Limpeza e Unificação)
Materializa tabelas limpas, tipadas e consolidadas, aplicando regras de negócio essenciais e expectativas de qualidade:
- **`projetos`**: Padroniza identificadores, datas (`yyyy-MM-dd` / `dd/MM/yyyy`), valores financeiros e identifica a ferramenta de origem (`excel`, `clickup`, `msproject`).
- **`tarefas`**: Unifica cronogramas das 3 ferramentas em um único esquema padronizado, tratando percentuais de conclusão, horas previstas e chaves compostas (`tarefa_id`).
- **`status_semanal`**: Valida a coluna `farol` através de expectativa explícita:
  - `CONSTRAINT chk_farol EXPECT (farol IN ('verde', 'amarelo', 'vermelho')) ON VIOLATION FAIL UPDATE`
- **`custos`**: Normaliza datas para a semana correspondente e identifica estornos (`estorno = TRUE` quando `valor < 0`).
- **`colaboradores`**: Deduplica colaboradores (mantendo o registro mais relevante por `colaborador_id`) e tipa custos e datas.
- **`apontamentos`**: Calcula horas ociosas por colaborador e projeto por semana.
- **`entregas_fornecedor`**: Padroniza nomes de fornecedores (ex.: normalizando variações de "CodeForge"), calcula prazos reais e identifica itens em atraso (`em_atraso`).

### Camada Gold (Analytics e Indicadores)
Materializa as visões de negócio consolidadas para suporte à decisão executiva e relatórios:
- **`fato_projeto_semana`**: Fato dimensional granelizada por projeto e semana (`2026-01-02` a `2026-10-16`), calculando as métricas de Gestão de Valor Agregado (EVM):
  - **PV (Planned Value)**: Valor Planejado (`orcamento * fracao_tempo`)
  - **EV (Earned Value)**: Valor Agregado (`orcamento * ultimo_pct / 100`)
  - **AC (Actual Cost)**: Custo Real acumulado até a semana
  - **SPI (Schedule Performance Index)**: `EV / PV`
  - **CPI (Cost Performance Index)**: `EV / AC`
  - **EAC (Estimate at Completion)**: `Orcamento / CPI`
  - Horas disponíveis, apontadas e ociosas consolidadas.
- **`projeto_situacao_atual`**: Fotografia executiva atual (data de referência `2026-10-16`), avaliando margem projetada, estouro previsto, dias de atraso e status geral (`ok`, `atenção`, `crítico`, `concluído`), além de detectar divergências de "Melancia" (projeto com farol do gerente verde mas SPI < 0.9).
- **`utilizacao_pessoa_semana`**: Visão de utilização de capacidade por colaborador, papel, senioridade e projeto por semana, calculando custo ocioso.


---

## 4. Orquestração (Jobs e Pipelines)

O workflow principal é definido em `resources/vertice.job.yml` sob o nome **`vertice_farol`**, sendo composto por um pipeline Lakeflow e um Job sequencial:

### Pipeline: `vertice_medalhao`
- **Catálogo:** `${var.catalog}` (`lakehouse_vertice`)
- **Target Schema:** `silver`
- **Configuração:** Computação Serverless com otimização Photon ativada.
- **Bibliotecas executadas em ordem:**
  1. `src/silver/01-projetos.sql`
  2. `src/silver/02-tarefas.sql`
  3. `src/silver/03-status-e-custos.sql`
  4. `src/silver/04-pessoas.sql`
  5. `src/silver/05-fornecedores.sql`
  6. `src/gold/01-fato-projeto-semana.sql`
  7. `src/gold/02-situacao-e-pessoas.sql`
  8. `src/ia/status_estruturado.sql`

### Job Sequencial: `vertice_farol`
Orquestra a ingestão, conferência, processamento e homologação em 5 tarefas encadeadas com dependência estrita (`ALL_SUCCESS`):

1. **`ingestao_feriados`** (`notebook_task`):
   - Executa o notebook `../src/ingestao/01-IngestãoAPI-bronze.ipynb`.
   - Ingestão de dados de feriados e APIs externas para a camada bronze.
2. **`ingestao_data_lake`** (`notebook_task`):
   - Depende de `ingestao_feriados`.
   - Executa o notebook `../src/ingestao/02-ingestao_boto3.ipynb` passando parâmetros de conexão S3.
3. **`conferencia_bronze`** (`sql_task`):
   - Depende de `ingestao_data_lake`.
   - Executa o script `../src/conferencia/00-conferencia-bronze.sql`. Valida se todas as 9 tabelas da camada bronze possuem exatamente a contagem esperada de registros (seeder 42). Em caso de divergência, dispara um `raise_error()` interrompendo o pipeline.
4. **`medalhao`** (`pipeline_task`):
   - Depende de `conferencia_bronze`.
   - Aciona o pipeline declarativo `vertice_medalhao` para atualizar todas as visões da Silver, Gold e Inteligência Artificial.
5. **`testes_de_qualidade`** (`sql_task`):
   - Depende de `medalhao`.
   - Executa o script `../src/testes/testes.sql`. Realiza 10 validações corporativas críticas (consistência de cronogramas, integridade de custos, integridade de EVM e chaves). Se qualquer teste falhar, aciona `raise_error()`.

**Agendamento:** Agendado via expressão CRON diária (`0 0 6 * * ?` em UTC), pausado por padrão no target `dev`.
<img width="1267" height="807" alt="Jobs2" src="https://github.com/user-attachments/assets/8423d410-ab3f-46a6-b0a9-c74fb0986f53" />

---

## 5. Acesso Inteligente e Dashboards

O projeto conta com ferramentas avançadas para consulta e visualização executiva:
- **Genie Agent (IA Conversacional):** Configurado para permitir que gestores e analistas acessem e consultem dados do projeto por meio de conversas em linguagem natural (chat), obtendo respostas e insights instantâneos sem precisar escrever código SQL.
- **Dashboards Gerenciais:** Painéis interativos desenvolvidos para apresentar diversas visões e recortes dos dados (desempenho de projetos, custos, utilização de equipes e indicadores EVM).
<img width="1770" height="811" alt="AiAgent3" src="https://github.com/user-attachments/assets/39d755af-520c-4657-a8f7-8c19ab672d9a" />
Genie Agent
<img width="2354" height="865" alt="Dashboard" src="https://github.com/user-attachments/assets/f102a599-a31d-43cf-82e7-aea9f8c8d6b6" />
Dashboards Gerenciais

---

## 6. Pré-requisitos e Configuração

### Ferramentas Necessárias
- **Databricks CLI** (versão >= 1.0.0) devidamente instalada.
- Perfil configurado no arquivo `~/.databrickscfg` com o nome **`DEFAULT`**.
- Acesso ao Unity Catalog com permissões de criação no catálogo `lakehouse_vertice`.

### Variáveis Configuradas (`databricks.yml`)
O bundle utiliza variáveis parametrizadas com valores padrão (com placeholders de segurança para credenciais de storage):
- `catalog`: `lakehouse_vertice`
- `warehouse_id`: `dccd48337aa5f02c`
- `AWS_ACCESS_KEY_ID`: `<AWS_ACCESS_KEY_ID>`
- `AWS_SECRET_ACCESS_KEY`: `<AWS_SECRET_ACCESS_KEY>`
- `AWS_DEFAULT_REGION`: `sa-east-1`
- `S3_ENDPOINT`: `<S3_ENDPOINT>`

---

## 7. Como Validar, Implantar e Executar

Execute os comandos abaixo diretamente no **PowerShell** utilizando sempre o perfil explícito `--profile DEFAULT`:

### 1. Validar o Bundle
Verifica a sintaxe e a consistência do Databricks Asset Bundle:
```powershell
databricks bundle validate --profile DEFAULT
```

### 2. Implantar no Workspace (Deploy)
Empacota e implanta os arquivos de configuração, jobs e pipelines no workspace do Databricks:
```powershell
databricks bundle deploy --profile DEFAULT
```

### 3. Executar o Job Principal (`vertice_farol`)
Dispara a execução completa do workflow orquestrado:
```powershell
databricks bundle run vertice_farol --profile DEFAULT
```

### 4. Executar o Pipeline Declarativo (`vertice_medalhao`) isoladamente
```powershell
databricks bundle run vertice_medalhao --profile DEFAULT
```

- **`status_estruturado`**: Tabela enriquecida com Inteligência Artificial (**Databricks AI Functions v2.0**), utilizando `ai_classify` para classificar causas raiz de bloqueio (ex.: `change_freeze`, `falta_sre`, `dependencia_fornecedor`, `rotatividade`, `mudanca_escopo`, `bug_retrabalho`, `aprovacao_cliente`, `sem_bloqueio`) e `ai_extract` para extrair detalhes estruturados de impedimentos.

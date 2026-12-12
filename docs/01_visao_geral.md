# 1. Visão geral

- Projeto: Projeto Guardian — base sintética de ERP para treinamento profissional (100% pessoal, sem dados reais).
- Empresa fictícia: Guardian Distribuidora de EPI.
- Banco: GuardianEPI (Microsoft SQL Server). Versão/edição do SQL Server, host e SO: não definido.
- Caso funcional principal: Contas a Receber (vendas, NF, títulos, parcelas, recebimentos, prorrogações, perdas, entregas, devoluções, fechamento).
- Objetivo atual (decisão do usuário): conhecer as tabelas e treinar SQL nas tabelas originais. Warehouse, ETL, Power BI e Databricks estão ADIADOS.
- Arquitetura-alvo SQL Server → Databricks (landing/bronze/silver/gold) → modelo dimensional → Power BI: apenas intenção de longo prazo. Databricks foi reservado para fase futura. Nada além disso foi definido: camadas, catálogos, notebooks, ingestão = não definido.
- Tecnologias efetivamente usadas: SQL Server (T-SQL). Versões: não definido. Power BI/DAX/PySpark/Databricks: não construídos.
- Collation Latin1_General_100_CI_AI; recovery SIMPLE; READ_COMMITTED_SNAPSHOT ON; AUTO_UPDATE_STATISTICS ON (script 01).
- Schemas: dbo (operacional), stg (geração/parâmetros), audit (log/validação), dw (apenas dw.DimCalendario), mart (criado, sem objetos definidos).

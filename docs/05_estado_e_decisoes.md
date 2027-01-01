# 5. Estado atual, decisões e problemas

## Pronto
- Banco GuardianEPI populado por scripts 01–29B, com cadeia comercial, logística e financeira.
- Fechamento gerencial de 31/10/2026 executado (script 30), FECHADO_COM_RESSALVAS.
- Dicionário de tabelas/FKs (catálogo 29A) e treino SQL iniciado.

## Parcial
- Preservação: backup .bak NÃO confirmado como gerado/copiado/restaurado.
- Recriação por scripts: NÃO validada em ambiente separado (issue #1). O script 30 está no repositório, em `sql/06_fechamento/30_Close_Month.sql`.
- Script 31 (DDL consolidado): pausado.
- Limpeza do 16 não contempla tabelas dos scripts 27, 29 e 30 (não usar reset real).

## Apenas planejado
Databricks, camadas medalhão, modelo dimensional, Power BI/DAX, ETL.

## Pendências de negócio
Calibração do aging 3–5%; triagem da quarentena; destino dos créditos pendentes; recuperação de perdas; devoluções de NFs com perda; reparcelamento; estornos/trocas; trava e reabertura de competência.

## Decisões
- Treinar SQL nas tabelas originais; views reservadas ao futuro Power BI — foco do usuário em aprender estrutura estilo Protheus.
- Warehouse/Power BI adiados para priorizar SQL.
- Não alterar constraints para forçar cargas (27 usa BAIXA/BAIXADO).
- Crédito pendente não reduz carteira; abatimento sim.
- Saldo atual já deduz perdas/abatimentos.
- Script 31 pausado para focar no aprendizado.

## Problemas e soluções
- Erro 2628 (CondicaoCodigo curto) → hotfix VARCHAR(20).
- Erro 8622 (HASH JOIN forçado) → 21 revisão 3.
- CHECK rejeitou BAIXA_PERDA → 27 R2 com BAIXA/BAIXADO.
- Exportação truncada em célula → 28A/29A em partes de 2.000 caracteres.
- Msg 467 no 31 → correção proposta (cálculo fora da CTE recursiva), não executada.
- Cabeçalhos antigos de 09/10/11 com numeração desatualizada → seguir nomes atuais.

## Treinamento SQL (estado)
Usuário é analista (Power BI intermediário, SQL em evolução; domina JOIN). Exercício 1 (top 20 saldo por cliente) acertado. Exercício de faturamento (top 10 clientes por NF) enviado, sem resposta registrada. Exercício de último evento (ROW_NUMBER) considerado avançado; plano: introduzir CTE gradualmente. Preferências: exercícios só com tabelas/campos, queries comentadas e padronizadas.

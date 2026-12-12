# 2. Banco de dados SQL Server (GuardianEPI)

## Parâmetros de geração (stg.Gen_Parametro, script 06)
| Parâmetro | Valor |
|---|---|
| SEED | 20260101 |
| DATA_INICIO | 2024-01-01 |
| DATA_FIM | 2026-10-31 |
| DATA_REFERENCIA | 2026-10-31 |
| QTD_CLIENTES | 1200 |
| QTD_PRODUTOS | 2100 |
| QTD_VENDEDORES | 56 |
| QTD_GERENTES | 8 |
| QTD_DIRETORES | 3 |
| QTD_FORNECEDORES | 120 |
| PCT_CLIENTE_PEQUENO_MEDIO | 0.80 |
| PCT_CLIENTE_GRANDE | 0.15 |
| PCT_CLIENTE_ESTRATEGICO | 0.05 |
| PCT_TITULOS_90MAIS_MIN | 0.03 |
| PCT_TITULOS_90MAIS_MAX | 0.05 |

Obs.: os nomes PCT_TITULOS_90MAIS_* falam em títulos, mas as análises usaram parcelas; a meta de 3%–5% não foi calibrada.

## Volumes (catálogo 29A, antes do 29B)
| Entidade | Qtde |
|---|---|
| Clientes | 1.200 |
| Produtos | 2.100 |
| Vendedores | 56 |
| Gerentes / Diretores | 8 / 3 |
| Fornecedores | 120 |
| Cotações / itens | 50.000 / 225.150 |
| Pedidos / itens | 45.000 / 132.958 |
| Compras / itens | 60.146 / 60.905 |
| Expedições | 258.421 |
| NFs / itens | 52.407 / 221.565 |
| Vendas / itens | 52.407 / 221.565 |
| Títulos / parcelas | 52.407 / 109.442 |
| Recebimentos (baixas de pagamento) | 107.494 |
| Perdas | 168 |
| Entregas | 52.407 |
| Movimentos de estoque | 282.470 (283.475 após 29B) |

## Tabelas, colunas, tipos, PKs e FKs
Ver docs/dicionario_tabelas.md (60 tabelas, 645 colunas) e docs/relacionamentos.md (105 FKs lógicas, 111 colunas de FK; catálogo 29A).
Tabelas posteriores ao catálogo (colunas completas estão no SQL dos scripts, não no catálogo): dbo.DevolucaoAjusteFinanceiro (29B), dw.DimCalendario (08), FechamentoMensal, FechamentoMensalMetrica, FechamentoMensalValidacao, FechamentoMensalSnapshot (30; nomes das tabelas filhas conforme descrição na conversa; DDL não anexado).

## Scripts em ordem de execução
Código completo: arquivos nas pastas sql/ (não repetido aqui).

| Ordem | Arquivo | Função |
|---|---|---|
| 01 | sql/01_estrutura/01_CreateDatabase.sql | Cria banco e opções |
| 02 | sql/01_estrutura/02_CreateSchemas.sql | Schemas stg, dw, mart, audit |
| 03 | sql/01_estrutura/03_CreateTables_OLTP.sql | Tabelas OLTP |
| 04 | sql/01_estrutura/04_CreateConstraints.sql | UNIQUE, CHECK, FK |
| 05 | sql/01_estrutura/05_CreateIndexes.sql | Índices |
| 06 | sql/01_estrutura/06_CreateDimensions.sql | Parâmetros, Tally, funções, log (NÃO cria dimensões de DW) |
| 06A | sql/01_estrutura/correcao-da-7.sql | Hotfix CondicaoCodigo VARCHAR(20); rodar antes do 07 |
| 07 | sql/02_cadastros/07_Insert_MasterData.sql | Dados mestres de apoio |
| 08 | sql/01_estrutura/08_CreateCalendar.sql | dw.DimCalendario 2024-01-01..2026-10-31 |
| 09 | sql/02_cadastros/09_Insert_SalesStructure.sql | Estrutura comercial |
| 10 | sql/02_cadastros/10_Insert_Clients.sql | Clientes |
| 11 | sql/02_cadastros/11_Insert_Products.sql | Produtos |
| 12 | sql/02_cadastros/12_Insert_Suppliers.sql | Fornecedores |
| 13 | sql/02_cadastros/13_Insert_SalesTargets.sql | Metas |
| 14 | sql/02_cadastros/14_Insert_GenerationProfiles.sql | Perfis de geração |
| 15 | sql/02_cadastros/15_Insert_History.sql | Históricos retroativos |
| 16 | sql/01_estrutura/16_Maintenance_And_Validation.sql | Manutenção protegida + validação (substitui limpeza do 06) |
| 17 | sql/03_transacoes/17_Insert_Quotations.sql | Cotações |
| 18 | sql/03_transacoes/18_Insert_Orders.sql | Pedidos PAI/FILHO |
| 19 | sql/03_transacoes/19_Insert_Purchases.sql | Compras |
| 20 | sql/03_transacoes/20_Insert_Stock.sql | Entradas de estoque + fn_EstoquePosicao |
| 21 | sql/03_transacoes/21_Insert_Dispatch.sql | Expedições e saídas (revisão 3) |
| 22 | sql/03_transacoes/22_Insert_Invoices.sql | Notas fiscais |
| 23 | sql/03_transacoes/23_Insert_Sales.sql | Vendas |
| 24 | sql/04_financeiro/24_Insert_Receivables.sql | Títulos e parcelas |
| 25 | sql/04_financeiro/25_Insert_Receipts.sql | Recebimentos |
| 26 | sql/04_financeiro/26_Insert_Renegotiations.sql | Prorrogações de prazo |
| 27 | sql/04_financeiro/27_Insert_WriteOffs_R2.sql | Perdas (BAIXA/BAIXADO) |
| 28B | sql/05_logistica_devolucoes/28B_Insert_Deliveries.sql | Entregas |
| 29B | sql/05_logistica_devolucoes/29B_Insert_Returns.sql | Devoluções, quarentena, ajustes financeiros |
| 30 | (arquivo NÃO anexado na conversa) | Fechamento mensal gerencial 31/10/2026 — código não disponível aqui; usuário deve copiar o arquivo local |
| 31 | (pausado) | Consolidação de DDL — falhou (Msg 467), correção proposta, não executada; fora do escopo atual |

## Regras de negócio e geração (resumo dos cabeçalhos dos scripts)
- Gerador determinístico: stg.fn_U/fn_RandInt (SHA2_256 de seed|stream|chave); mesma seed e mesmos arquivos ⇒ mesmos dados (reprodução exata não foi testada).
- Venda: uma por NF AUTORIZADA (simulação interna); receita líquida = bruto − desconto − impostos; frete destacado; vendedor vem do pedido.
- Título: base = NotaFiscal.ValorTotal; parcelas pela condição do PEDIDO; última parcela absorve centavos; à vista = vencimento na emissão.
- Recebimento.ValorRecebido = principal liquidado (inclui desconto); caixa = ValorRecebido − Desconto + Juros + Multa.
- 26: só prorrogação de prazo (~15% das elegíveis, atraso ≥30 dias, novo vencimento +30..90 dias).
- 27 R2: baixa integral de ~10% dos saldos com ≥180 dias de atraso; tabela TituloReceberPerda; eventos BAIXA/status BAIXADO.
- 28B: uma entrega por NF; previsão 2..10 dias; EntregaCompleta sintética.
- 29B: ~2% das NFs elegíveis; uma linha fiscal inteira; depósito Q29<Filial> tipo QUARENTENA; ABATIMENTO + CREDITO_PENDENTE em DevolucaoAjusteFinanceiro.
- Identidade: Original = ValorPago + Perdas + Abatimentos + SaldoAberto.
- Origem polimórfica em EstoqueMovimentacao: COMPRA_ITEM→CompraItemID; EXPEDICAO→ExpedicaoID; DEVOLUCAO→DevolucaoItemID.
- Custo = referência estimada (não FIFO/contábil). Documentos fiscais são simulados.

## Resultados de referência (execuções relatadas pelo usuário)
| Etapa | Resultado |
|---|---|
| 24 | 52.407 títulos; 109.442 parcelas; R$ 480.746.959,50 |
| 25 | 107.494 recebimentos; principal liquidado R$ 439.404.826,82; caixa total R$ 441.318.621,25 |
| 26 | 397 prorrogações; R$ 1.424.877,91 |
| 27 R2 | 168 perdas; R$ 647.531,32; carteira R$ 40.694.601,36 |
| 28B | 52.407 entregas; OTIF NF 84,2875% |
| 29B | 1.005 devoluções; R$ 2.174.661,65; abatimentos R$ 149.439,68; crédito pendente R$ 2.025.221,97; carteira R$ 40.545.161,68 |
| 30 | Fechamento 31/10/2026: FECHADO_COM_RESSALVAS; ponte sem diferença; snapshots 109.442 parcelas / 52.407 entregas / 6.528 posições de estoque / 945 créditos |

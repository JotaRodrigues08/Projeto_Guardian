# Dicionário de tabelas — GuardianEPI

Fonte: catálogo exportado pelo script 29A (corte 2026-10-31, antes do 29B). Contagens de linhas são desse catálogo.
Não incluídas aqui: dbo.DevolucaoAjusteFinanceiro (29B), dw.DimCalendario (08), tabelas de fechamento (30) — ver seção própria em 02_banco_dados.md.


## audit.ExecucaoLog  (25 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ExecucaoLogID | bigint | N | PK | S |  |  |
| 2 | Script | varchar(100) | N |  |  |  |  |
| 3 | Etapa | varchar(100) | S |  |  |  |  |
| 4 | InicioEm | datetime2 | N |  |  |  |  |
| 5 | FimEm | datetime2 | S |  |  |  |  |
| 6 | Status | varchar(12) | N |  |  |  |  |
| 7 | LinhasAfetadas | bigint | S |  |  |  |  |
| 8 | Mensagem | varchar(500) | S |  |  |  |  |

## audit.ValidacaoResultado  (0 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ValidacaoResultadoID | bigint | N | PK | S |  |  |
| 2 | ExecutadoEm | datetime2 | N |  |  |  |  |
| 3 | CodigoRegra | varchar(10) | N |  |  |  |  |
| 4 | Categoria | varchar(30) | N |  |  |  |  |
| 5 | Descricao | varchar(200) | N |  |  |  |  |
| 6 | QtdInconsistencias | bigint | N |  |  |  |  |
| 7 | Severidade | varchar(10) | N |  |  |  |  |

## dbo.Banco  (4 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | BancoID | int | N | PK | S |  |  |
| 2 | CodigoBanco | char(3) | N |  |  |  |  |
| 3 | NomeBanco | varchar(80) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CanalVenda  (5 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CanalVendaID | int | N | PK | S |  |  |
| 2 | CanalCodigo | varchar(10) | N |  |  |  |  |
| 3 | NomeCanal | varchar(60) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CategoriaProduto  (10 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CategoriaID | int | N | PK | S |  |  |
| 2 | Nome | varchar(60) | N |  |  |  |  |
| 3 | DataCriacao | datetime2 | N |  |  |  |  |
| 4 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 5 | RegistroAtivo | bit | N |  |  |  |  |
| 6 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Cliente  (1.200 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ClienteID | int | N | PK | S |  |  |
| 2 | ClienteCodigo | varchar(10) | N |  |  |  |  |
| 3 | CNPJ | char(14) | N |  |  |  |  |
| 4 | RazaoSocial | varchar(150) | N |  |  |  |  |
| 5 | NomeFantasia | varchar(100) | N |  |  |  |  |
| 6 | TipoCliente | varchar(15) | N |  |  |  |  |
| 7 | SubsegmentoID | int | N |  |  |  | dbo.Subsegmento.SubsegmentoID |
| 8 | Cidade | varchar(80) | N |  |  |  |  |
| 9 | Estado | char(2) | N |  |  |  |  |
| 10 | RegiaoID | int | N |  |  |  | dbo.Regiao.RegiaoID |
| 11 | CEP | char(8) | N |  |  |  |  |
| 12 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 13 | DataCadastro | date | N |  |  |  |  |
| 14 | DataInativacao | date | S |  |  |  |  |
| 15 | Status | varchar(10) | N |  |  |  |  |
| 16 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 17 | CanalVendaID | int | N |  |  |  | dbo.CanalVenda.CanalVendaID |
| 18 | LimiteCredito | decimal(18,2) | N |  |  |  |  |
| 19 | CondicaoPagamentoID | int | N |  |  |  | dbo.CondicaoPagamento.CondicaoPagamentoID |
| 20 | DataCriacao | datetime2 | N |  |  |  |  |
| 21 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 22 | RegistroAtivo | bit | N |  |  |  |  |
| 23 | RowVersion | timestamp | N |  |  |  |  |

## dbo.ClienteRiscoRegra  (5 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ClienteRiscoRegraID | int | N | PK | S |  |  |
| 2 | ClasseRisco | varchar(12) | N |  |  |  |  |
| 3 | Ordem | tinyint | N |  |  |  |  |
| 4 | DiasVencidoMin | int | N |  |  |  |  |
| 5 | DiasVencidoMax | int | S |  |  |  |  |
| 6 | PercVencidoMin | decimal(9,4) | N |  |  |  |  |
| 7 | PercVencidoMax | decimal(9,4) | S |  |  |  |  |
| 8 | Descricao | varchar(200) | S |  |  |  |  |
| 9 | DataCriacao | datetime2 | N |  |  |  |  |
| 10 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 11 | RegistroAtivo | bit | N |  |  |  |  |
| 12 | RowVersion | timestamp | N |  |  |  |  |

## dbo.ClienteSituacaoHistorico  (1.224 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ClienteSituacaoHistoricoID | int | N | PK | S |  |  |
| 2 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 3 | Status | varchar(10) | N |  |  |  |  |
| 4 | DataInicio | date | N |  |  |  |  |
| 5 | DataFim | date | S |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.ClienteVendedorHistorico  (1.260 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ClienteVendedorHistoricoID | int | N | PK | S |  |  |
| 2 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 3 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 4 | DataInicio | date | N |  |  |  |  |
| 5 | DataFim | date | S |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.Compra  (60.146 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CompraID | int | N | PK | S |  |  |
| 2 | FornecedorID | int | N |  |  |  | dbo.Fornecedor.FornecedorID |
| 3 | FilialID | int | N |  |  |  | dbo.Deposito.FilialID |
| 4 | DepositoID | int | N |  |  |  | dbo.Deposito.DepositoID |
| 5 | DataCompra | date | N |  |  |  |  |
| 6 | DataPrevistaEntrega | date | S |  |  |  |  |
| 7 | DataRecebimento | date | S |  |  |  |  |
| 8 | NumeroDocumento | varchar(20) | N |  |  |  |  |
| 9 | StatusCompra | varchar(12) | N |  |  |  |  |
| 10 | ValorTotal | decimal(18,2) | N |  |  |  |  |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CompraItem  (60.905 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CompraItemID | bigint | N | PK | S |  |  |
| 2 | CompraID | int | N |  |  |  | dbo.Compra.CompraID |
| 3 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 4 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 5 | CustoUnitario | decimal(18,4) | N |  |  |  |  |
| 6 | ValorTotal | decimal(18,2) | N |  |  |  |  |
| 7 | DataCriacao | datetime2 | N |  |  |  |  |
| 8 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 9 | RegistroAtivo | bit | N |  |  |  |  |
| 10 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CondicaoPagamento  (10 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CondicaoPagamentoID | int | N | PK | S |  |  |
| 2 | CondicaoCodigo | varchar(20) | N |  |  |  |  |
| 3 | Descricao | varchar(60) | N |  |  |  |  |
| 4 | QtdParcelas | tinyint | N |  |  |  |  |
| 5 | AVista | bit | N |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |
| 7 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 8 | RegistroAtivo | bit | N |  |  |  |  |
| 9 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CondicaoPagamentoParcela  (18 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CondicaoPagamentoParcelaID | int | N | PK | S |  |  |
| 2 | CondicaoPagamentoID | int | N |  |  |  | dbo.CondicaoPagamento.CondicaoPagamentoID |
| 3 | NumeroParcela | tinyint | N |  |  |  |  |
| 4 | PrazoDias | smallint | N |  |  |  |  |
| 5 | Percentual | decimal(9,4) | N |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |
| 7 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 8 | RegistroAtivo | bit | N |  |  |  |  |
| 9 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Cotacao  (50.000 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CotacaoID | int | N | PK | S |  |  |
| 2 | CotacaoCodigo | varchar(15) | N |  |  |  |  |
| 3 | DataCotacao | date | N |  |  |  |  |
| 4 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 5 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 6 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 7 | StatusCotacao | varchar(20) | N |  |  |  |  |
| 8 | Validade | date | N |  |  |  |  |
| 9 | ValorCotacao | decimal(18,2) | N |  |  |  |  |
| 10 | MotivoCancelamentoID | int | S |  |  |  | dbo.MotivoCancelamento.MotivoCancelamentoID |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |

## dbo.CotacaoItem  (225.150 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | CotacaoItemID | bigint | N | PK | S |  |  |
| 2 | CotacaoID | int | N |  |  |  | dbo.Cotacao.CotacaoID |
| 3 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 4 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 5 | PrecoUnitario | decimal(18,4) | N |  |  |  |  |
| 6 | Desconto | decimal(18,2) | N |  |  |  |  |
| 7 | ValorBruto | decimal(18,2) | N |  |  |  |  |
| 8 | ValorLiquido | decimal(18,2) | N |  |  |  |  |
| 9 | MargemEstimada | decimal(18,2) | N |  |  |  |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |
| 11 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 12 | RegistroAtivo | bit | N |  |  |  |  |
| 13 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Deposito  (5 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | DepositoID | int | N | PK | S |  |  |
| 2 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 3 | DepositoCodigo | varchar(10) | N |  |  |  |  |
| 4 | NomeDeposito | varchar(80) | N |  |  |  |  |
| 5 | TipoDeposito | varchar(20) | N |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |
| 7 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 8 | RegistroAtivo | bit | N |  |  |  |  |
| 9 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Devolucao  (0 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | DevolucaoID | int | N | PK | S |  |  |
| 2 | DevolucaoCodigo | varchar(15) | N |  |  |  |  |
| 3 | NotaFiscalOriginalID | bigint | N |  |  |  | dbo.NotaFiscal.NotaFiscalID |
| 4 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 5 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 6 | DataDevolucao | date | N |  |  |  |  |
| 7 | MotivoDevolucaoID | int | N |  |  |  | dbo.MotivoDevolucao.MotivoDevolucaoID |
| 8 | StatusDevolucao | varchar(12) | N |  |  |  |  |
| 9 | ValorDevolucao | decimal(18,2) | N |  |  |  |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |
| 11 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 12 | RegistroAtivo | bit | N |  |  |  |  |
| 13 | RowVersion | timestamp | N |  |  |  |  |

## dbo.DevolucaoItem  (0 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | DevolucaoItemID | bigint | N | PK | S |  |  |
| 2 | DevolucaoID | int | N |  |  |  | dbo.Devolucao.DevolucaoID |
| 3 | NotaFiscalItemID | bigint | N |  |  |  | dbo.NotaFiscalItem.NotaFiscalItemID |
| 4 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 5 | DepositoID | int | N |  |  |  | dbo.Deposito.DepositoID |
| 6 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 7 | ValorUnitario | decimal(18,4) | N |  |  |  |  |
| 8 | ValorTotal | decimal(18,2) | N |  |  |  |  |
| 9 | Custo | decimal(18,2) | N |  |  |  |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |
| 11 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 12 | RegistroAtivo | bit | N |  |  |  |  |
| 13 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Diretor  (3 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | DiretorID | int | N | PK | S |  |  |
| 2 | DiretorCodigo | varchar(10) | N |  |  |  |  |
| 3 | Nome | varchar(100) | N |  |  |  |  |
| 4 | DataAdmissao | date | N |  |  |  |  |
| 5 | DataDesligamento | date | S |  |  |  |  |
| 6 | Status | varchar(10) | N |  |  |  |  |
| 7 | DataCriacao | datetime2 | N |  |  |  |  |
| 8 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 9 | RegistroAtivo | bit | N |  |  |  |  |
| 10 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Empresa  (1 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | EmpresaID | int | N | PK | S |  |  |
| 2 | EmpresaCodigo | varchar(10) | N |  |  |  |  |
| 3 | RazaoSocial | varchar(150) | N |  |  |  |  |
| 4 | NomeFantasia | varchar(100) | N |  |  |  |  |
| 5 | CNPJ | char(14) | N |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |
| 7 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 8 | RegistroAtivo | bit | N |  |  |  |  |
| 9 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Entrega  (52.407 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | EntregaID | int | N | PK | S |  |  |
| 2 | PedidoID | int | N |  |  |  | dbo.Pedido.PedidoID |
| 3 | NotaFiscalID | bigint | N |  |  |  | dbo.NotaFiscal.NotaFiscalID |
| 4 | TransportadoraID | int | N |  |  |  | dbo.Transportadora.TransportadoraID |
| 5 | DataExpedicao | date | S |  |  |  |  |
| 6 | DataPrevistaEntrega | date | N |  |  |  |  |
| 7 | DataEntrega | date | S |  |  |  |  |
| 8 | StatusEntrega | varchar(22) | N |  |  |  |  |
| 9 | PrazoEntrega | int | S |  |  | S |  |
| 10 | EntregaCompleta | bit | S |  |  |  |  |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |

## dbo.EstoqueMovimentacao  (282.470 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | EstoqueMovimentacaoID | bigint | N | PK | S |  |  |
| 2 | DataMovimentacao | date | N |  |  |  |  |
| 3 | FilialID | int | N |  |  |  | dbo.Deposito.FilialID |
| 4 | DepositoID | int | N |  |  |  | dbo.Deposito.DepositoID |
| 5 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 6 | TipoMovimentacao | varchar(15) | N |  |  |  |  |
| 7 | DocumentoOrigemTipo | varchar(20) | S |  |  |  |  |
| 8 | DocumentoOrigemID | bigint | S |  |  |  |  |
| 9 | TransferenciaGrupoID | bigint | S |  |  |  |  |
| 10 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 11 | CustoUnitario | decimal(18,4) | N |  |  |  |  |
| 12 | ValorMovimentacao | decimal(18,2) | S |  |  | S |  |
| 13 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.Expedicao  (258.421 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ExpedicaoID | bigint | N | PK | S |  |  |
| 2 | PedidoID | int | N |  |  |  | dbo.PedidoItem.PedidoID |
| 3 | PedidoItemID | bigint | N |  |  |  | dbo.PedidoItem.PedidoItemID |
| 4 | FilialID | int | N |  |  |  | dbo.Deposito.FilialID; dbo.Filial.FilialID |
| 5 | DepositoID | int | N |  |  |  | dbo.Deposito.DepositoID |
| 6 | DataSeparacao | date | S |  |  |  |  |
| 7 | DataExpedicao | date | S |  |  |  |  |
| 8 | QuantidadeSeparada | decimal(18,3) | N |  |  |  |  |
| 9 | QuantidadeExpedida | decimal(18,3) | N |  |  |  |  |
| 10 | StatusExpedicao | varchar(15) | N |  |  |  |  |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |
| 15 | NumeroLote | smallint | S |  |  |  |  |

## dbo.Fabricante  (15 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | FabricanteID | int | N | PK | S |  |  |
| 2 | Nome | varchar(100) | N |  |  |  |  |
| 3 | DataCriacao | datetime2 | N |  |  |  |  |
| 4 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 5 | RegistroAtivo | bit | N |  |  |  |  |
| 6 | RowVersion | timestamp | N |  |  |  |  |

## dbo.FamiliaProduto  (26 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | FamiliaID | int | N | PK | S |  |  |
| 2 | CategoriaID | int | N |  |  |  | dbo.CategoriaProduto.CategoriaID |
| 3 | Nome | varchar(60) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Filial  (3 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | FilialID | int | N | PK | S |  |  |
| 2 | EmpresaID | int | N |  |  |  | dbo.Empresa.EmpresaID |
| 3 | RegiaoID | int | N |  |  |  | dbo.Regiao.RegiaoID |
| 4 | FilialCodigo | varchar(10) | N |  |  |  |  |
| 5 | NomeFilial | varchar(80) | N |  |  |  |  |
| 6 | TipoFilial | varchar(10) | N |  |  |  |  |
| 7 | CNPJ | char(14) | N |  |  |  |  |
| 8 | Cidade | varchar(80) | N |  |  |  |  |
| 9 | Estado | char(2) | N |  |  |  |  |
| 10 | DataAbertura | date | N |  |  |  |  |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |

## dbo.FormaPagamento  (5 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | FormaPagamentoID | int | N | PK | S |  |  |
| 2 | Codigo | varchar(10) | N |  |  |  |  |
| 3 | Descricao | varchar(60) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Fornecedor  (120 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | FornecedorID | int | N | PK | S |  |  |
| 2 | FornecedorCodigo | varchar(10) | N |  |  |  |  |
| 3 | CNPJ | char(14) | N |  |  |  |  |
| 4 | RazaoSocial | varchar(150) | N |  |  |  |  |
| 5 | NomeFantasia | varchar(100) | N |  |  |  |  |
| 6 | CategoriaFornecedor | varchar(40) | N |  |  |  |  |
| 7 | Cidade | varchar(80) | N |  |  |  |  |
| 8 | Estado | char(2) | N |  |  |  |  |
| 9 | DataCadastro | date | N |  |  |  |  |
| 10 | Status | varchar(10) | N |  |  |  |  |
| 11 | DataCriacao | datetime2 | N |  |  |  |  |
| 12 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 13 | RegistroAtivo | bit | N |  |  |  |  |
| 14 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Gerente  (8 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | GerenteID | int | N | PK | S |  |  |
| 2 | GerenteCodigo | varchar(10) | N |  |  |  |  |
| 3 | DiretorID | int | N |  |  |  | dbo.Diretor.DiretorID |
| 4 | RegiaoID | int | N |  |  |  | dbo.Regiao.RegiaoID |
| 5 | Nome | varchar(100) | N |  |  |  |  |
| 6 | DataAdmissao | date | N |  |  |  |  |
| 7 | DataDesligamento | date | S |  |  |  |  |
| 8 | Status | varchar(10) | N |  |  |  |  |
| 9 | DataCriacao | datetime2 | N |  |  |  |  |
| 10 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 11 | RegistroAtivo | bit | N |  |  |  |  |
| 12 | RowVersion | timestamp | N |  |  |  |  |

## dbo.LinhaProduto  (28 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | LinhaID | int | N | PK | S |  |  |
| 2 | FamiliaID | int | N |  |  |  | dbo.FamiliaProduto.FamiliaID |
| 3 | Nome | varchar(80) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Marca  (12 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | MarcaID | int | N | PK | S |  |  |
| 2 | Nome | varchar(60) | N |  |  |  |  |
| 3 | DataCriacao | datetime2 | N |  |  |  |  |
| 4 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 5 | RegistroAtivo | bit | N |  |  |  |  |
| 6 | RowVersion | timestamp | N |  |  |  |  |

## dbo.MetaVendedor  (1.904 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | MetaID | int | N | PK | S |  |  |
| 2 | Ano | smallint | N |  |  |  |  |
| 3 | Mes | tinyint | N |  |  |  |  |
| 4 | Periodo | date | N |  |  | S |  |
| 5 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 6 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 7 | MetaFaturamento | decimal(18,2) | N |  |  |  |  |
| 8 | MetaMargemPercentual | decimal(9,4) | N |  |  |  |  |
| 9 | MetaMargem | decimal(18,2) | S |  |  | S |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |
| 11 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 12 | RegistroAtivo | bit | N |  |  |  |  |
| 13 | RowVersion | timestamp | N |  |  |  |  |

## dbo.MotivoCancelamento  (12 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | MotivoCancelamentoID | int | N | PK | S |  |  |
| 2 | Codigo | varchar(10) | N |  |  |  |  |
| 3 | Descricao | varchar(100) | N |  |  |  |  |
| 4 | Origem | varchar(10) | N |  |  |  |  |
| 5 | DataCriacao | datetime2 | N |  |  |  |  |
| 6 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 7 | RegistroAtivo | bit | N |  |  |  |  |
| 8 | RowVersion | timestamp | N |  |  |  |  |

## dbo.MotivoDevolucao  (8 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | MotivoDevolucaoID | int | N | PK | S |  |  |
| 2 | Codigo | varchar(10) | N |  |  |  |  |
| 3 | Descricao | varchar(100) | N |  |  |  |  |
| 4 | Responsavel | varchar(20) | N |  |  |  |  |
| 5 | DataCriacao | datetime2 | N |  |  |  |  |
| 6 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 7 | RegistroAtivo | bit | N |  |  |  |  |
| 8 | RowVersion | timestamp | N |  |  |  |  |

## dbo.NotaFiscal  (52.407 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | NotaFiscalID | bigint | N | PK | S |  |  |
| 2 | NumeroNF | int | N |  |  |  |  |
| 3 | Serie | smallint | N |  |  |  |  |
| 4 | ChaveNFe | char(44) | N |  |  |  |  |
| 5 | DataEmissao | date | N |  |  |  |  |
| 6 | DataSaida | date | S |  |  |  |  |
| 7 | PedidoID | int | N |  |  |  | dbo.Pedido.PedidoID |
| 8 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 9 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 10 | StatusNF | varchar(12) | N |  |  |  |  |
| 11 | ValorProdutos | decimal(18,2) | N |  |  |  |  |
| 12 | ValorDesconto | decimal(18,2) | N |  |  |  |  |
| 13 | ValorFrete | decimal(18,2) | N |  |  |  |  |
| 14 | ValorImpostos | decimal(18,2) | N |  |  |  |  |
| 15 | ValorTotal | decimal(18,2) | N |  |  |  |  |
| 16 | DataCriacao | datetime2 | N |  |  |  |  |
| 17 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 18 | RegistroAtivo | bit | N |  |  |  |  |
| 19 | RowVersion | timestamp | N |  |  |  |  |

## dbo.NotaFiscalItem  (221.565 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | NotaFiscalItemID | bigint | N | PK | S |  |  |
| 2 | NotaFiscalID | bigint | N |  |  |  | dbo.NotaFiscal.NotaFiscalID |
| 3 | PedidoItemID | bigint | N |  |  |  | dbo.PedidoItem.PedidoItemID |
| 4 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 5 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 6 | ValorUnitario | decimal(18,4) | N |  |  |  |  |
| 7 | ValorDesconto | decimal(18,2) | N |  |  |  |  |
| 8 | ValorTotal | decimal(18,2) | N |  |  |  |  |
| 9 | DataCriacao | datetime2 | N |  |  |  |  |
| 10 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 11 | RegistroAtivo | bit | N |  |  |  |  |
| 12 | RowVersion | timestamp | N |  |  |  |  |
| 13 | ExpedicaoID | bigint | S |  |  |  | dbo.Expedicao.ExpedicaoID |

## dbo.Pedido  (45.000 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | PedidoID | int | N | PK | S |  |  |
| 2 | PedidoCodigo | varchar(15) | N |  |  |  |  |
| 3 | PedidoPaiID | int | S |  |  |  | dbo.Pedido.PedidoID |
| 4 | PedidoTipo | varchar(5) | N |  |  |  |  |
| 5 | PedidoPaiTipo | varchar(5) | S |  |  | S | dbo.Pedido.PedidoTipo |
| 6 | CotacaoID | int | S |  |  |  | dbo.Cotacao.CotacaoID |
| 7 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 8 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 9 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 10 | CondicaoPagamentoID | int | N |  |  |  | dbo.CondicaoPagamento.CondicaoPagamentoID |
| 11 | DataPedido | date | N |  |  |  |  |
| 12 | StatusPedido | varchar(25) | N |  |  |  |  |
| 13 | ValorPedido | decimal(18,2) | N |  |  |  |  |
| 14 | MotivoCancelamentoID | int | S |  |  |  | dbo.MotivoCancelamento.MotivoCancelamentoID |
| 15 | DataCriacao | datetime2 | N |  |  |  |  |
| 16 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 17 | RegistroAtivo | bit | N |  |  |  |  |
| 18 | RowVersion | timestamp | N |  |  |  |  |

## dbo.PedidoItem  (132.958 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | PedidoItemID | bigint | N | PK | S |  |  |
| 2 | PedidoID | int | N |  |  |  | dbo.Pedido.PedidoID |
| 3 | PedidoTipo | varchar(5) | N |  |  |  | dbo.Pedido.PedidoTipo |
| 4 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 5 | DepositoID | int | S |  |  |  | dbo.Deposito.DepositoID |
| 6 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 7 | PrecoUnitario | decimal(18,4) | N |  |  |  |  |
| 8 | Desconto | decimal(18,2) | N |  |  |  |  |
| 9 | ValorBruto | decimal(18,2) | N |  |  |  |  |
| 10 | ValorLiquido | decimal(18,2) | N |  |  |  |  |
| 11 | Custo | decimal(18,2) | N |  |  |  |  |
| 12 | Margem | decimal(18,2) | S |  |  | S |  |
| 13 | StatusItem | varchar(15) | N |  |  |  |  |
| 14 | DataCriacao | datetime2 | N |  |  |  |  |
| 15 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 16 | RegistroAtivo | bit | N |  |  |  |  |
| 17 | RowVersion | timestamp | N |  |  |  |  |
| 18 | CotacaoItemID | bigint | S |  |  |  | dbo.CotacaoItem.CotacaoItemID |

## dbo.Produto  (2.100 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ProdutoID | int | N | PK | S |  |  |
| 2 | ProdutoCodigo | varchar(10) | N |  |  |  |  |
| 3 | SKU | varchar(20) | N |  |  |  |  |
| 4 | DescricaoProduto | varchar(200) | N |  |  |  |  |
| 5 | LinhaID | int | N |  |  |  | dbo.LinhaProduto.LinhaID |
| 6 | MarcaID | int | N |  |  |  | dbo.Marca.MarcaID |
| 7 | FabricanteID | int | N |  |  |  | dbo.Fabricante.FabricanteID |
| 8 | CA | varchar(10) | S |  |  |  |  |
| 9 | UnidadeMedida | varchar(5) | N |  |  |  |  |
| 10 | Peso | decimal(9,3) | N |  |  |  |  |
| 11 | CustoMedio | decimal(18,4) | N |  |  |  |  |
| 12 | PrecoTabela | decimal(18,2) | N |  |  |  |  |
| 13 | MargemAlvo | decimal(9,4) | N |  |  |  |  |
| 14 | ClasseGiro | char(1) | N |  |  |  |  |
| 15 | DataCadastro | date | N |  |  |  |  |
| 16 | DataDescontinuacao | date | S |  |  |  |  |
| 17 | Status | varchar(15) | N |  |  |  |  |
| 18 | DataCriacao | datetime2 | N |  |  |  |  |
| 19 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 20 | RegistroAtivo | bit | N |  |  |  |  |
| 21 | RowVersion | timestamp | N |  |  |  |  |

## dbo.ProdutoPrecoHistorico  (2.310 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ProdutoPrecoHistoricoID | int | N | PK | S |  |  |
| 2 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 3 | DataInicio | date | N |  |  |  |  |
| 4 | DataFim | date | S |  |  |  |  |
| 5 | PrecoTabela | decimal(18,2) | N |  |  |  |  |
| 6 | CustoMedio | decimal(18,4) | N |  |  |  |  |
| 7 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.ProdutoSituacaoHistorico  (2.142 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ProdutoSituacaoHistoricoID | int | N | PK | S |  |  |
| 2 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 3 | Status | varchar(15) | N |  |  |  |  |
| 4 | DataInicio | date | N |  |  |  |  |
| 5 | DataFim | date | S |  |  |  |  |
| 6 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.Recebimento  (107.494 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | RecebimentoID | bigint | N | PK | S |  |  |
| 2 | TituloReceberParcelaID | bigint | N |  |  |  | dbo.TituloReceberParcela.TituloReceberParcelaID |
| 3 | DataRecebimento | date | N |  |  |  |  |
| 4 | ValorRecebido | decimal(18,2) | N |  |  |  |  |
| 5 | Juros | decimal(18,2) | N |  |  |  |  |
| 6 | Multa | decimal(18,2) | N |  |  |  |  |
| 7 | DescontoFinanceiro | decimal(18,2) | N |  |  |  |  |
| 8 | ValorLiquidoRecebido | decimal(18,2) | S |  |  | S |  |
| 9 | FormaPagamentoID | int | S |  |  |  | dbo.FormaPagamento.FormaPagamentoID |
| 10 | BancoID | int | S |  |  |  | dbo.Banco.BancoID |
| 11 | StatusRecebimento | varchar(12) | N |  |  |  |  |
| 12 | TipoEvento | varchar(22) | N |  |  |  |  |
| 13 | DevolucaoID | int | S |  |  |  | dbo.Devolucao.DevolucaoID |
| 14 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.Regiao  (8 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | RegiaoID | int | N | PK | S |  |  |
| 2 | RegiaoCodigo | varchar(10) | N |  |  |  |  |
| 3 | NomeRegiao | varchar(60) | N |  |  |  |  |
| 4 | MacroRegiao | varchar(20) | N |  |  |  |  |
| 5 | DataCriacao | datetime2 | N |  |  |  |  |
| 6 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 7 | RegistroAtivo | bit | N |  |  |  |  |
| 8 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Renegociacao  (0 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | RenegociacaoID | int | N | PK | S |  |  |
| 2 | RenegociacaoCodigo | varchar(15) | N |  |  |  |  |
| 3 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 4 | DataRenegociacao | date | N |  |  |  |  |
| 5 | ValorOriginalTotal | decimal(18,2) | N |  |  |  |  |
| 6 | DescontoConcedido | decimal(18,2) | N |  |  |  |  |
| 7 | ValorNegociado | decimal(18,2) | N |  |  |  |  |
| 8 | QtdParcelas | tinyint | N |  |  |  |  |
| 9 | DataCriacao | datetime2 | N |  |  |  |  |
| 10 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 11 | RegistroAtivo | bit | N |  |  |  |  |
| 12 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Segmento  (10 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | SegmentoID | int | N | PK | S |  |  |
| 2 | Nome | varchar(60) | N |  |  |  |  |
| 3 | DataCriacao | datetime2 | N |  |  |  |  |
| 4 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 5 | RegistroAtivo | bit | N |  |  |  |  |
| 6 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Subsegmento  (30 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | SubsegmentoID | int | N | PK | S |  |  |
| 2 | SegmentoID | int | N |  |  |  | dbo.Segmento.SegmentoID |
| 3 | Nome | varchar(60) | N |  |  |  |  |
| 4 | DataCriacao | datetime2 | N |  |  |  |  |
| 5 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 6 | RegistroAtivo | bit | N |  |  |  |  |
| 7 | RowVersion | timestamp | N |  |  |  |  |

## dbo.TituloReceber  (52.407 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | TituloReceberID | bigint | N | PK | S |  |  |
| 2 | NumeroTitulo | varchar(20) | N |  |  |  |  |
| 3 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 4 | VendaID | bigint | N |  |  |  | dbo.Venda.VendaID |
| 5 | NotaFiscalID | bigint | N |  |  |  | dbo.NotaFiscal.NotaFiscalID |
| 6 | PedidoID | int | N |  |  |  | dbo.Pedido.PedidoID |
| 7 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 8 | TipoTitulo | varchar(15) | N |  |  |  |  |
| 9 | DataEmissao | date | N |  |  |  |  |
| 10 | ValorOriginal | decimal(18,2) | N |  |  |  |  |
| 11 | CondicaoPagamentoID | int | N |  |  |  | dbo.CondicaoPagamento.CondicaoPagamentoID |
| 12 | DataCriacao | datetime2 | N |  |  |  |  |
| 13 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 14 | RegistroAtivo | bit | N |  |  |  |  |
| 15 | RowVersion | timestamp | N |  |  |  |  |

## dbo.TituloReceberHistorico  (217.501 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | TituloReceberHistoricoID | bigint | N | PK | S |  |  |
| 2 | TituloReceberParcelaID | bigint | N |  |  |  | dbo.TituloReceberParcela.TituloReceberParcelaID |
| 3 | DataEvento | date | N |  |  |  |  |
| 4 | TipoEvento | varchar(15) | N |  |  |  |  |
| 5 | StatusAnterior | varchar(20) | S |  |  |  |  |
| 6 | StatusNovo | varchar(20) | S |  |  |  |  |
| 7 | DataVencimentoAnterior | date | S |  |  |  |  |
| 8 | DataVencimentoNovo | date | S |  |  |  |  |
| 9 | Observacao | varchar(200) | S |  |  |  |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.TituloReceberParcela  (109.442 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | TituloReceberParcelaID | bigint | N | PK | S |  |  |
| 2 | TituloReceberID | bigint | N |  |  |  | dbo.TituloReceber.TituloReceberID |
| 3 | NumeroParcela | tinyint | N |  |  |  |  |
| 4 | NumeroTituloParcela | varchar(25) | N |  |  |  |  |
| 5 | DataEmissao | date | N |  |  |  |  |
| 6 | DataVencimento | date | N |  |  |  |  |
| 7 | DataVencimentoOriginal | date | N |  |  |  |  |
| 8 | DataProrrogacao | date | S |  |  |  |  |
| 9 | ValorOriginal | decimal(18,2) | N |  |  |  |  |
| 10 | ValorAtualizado | decimal(18,2) | N |  |  |  |  |
| 11 | ValorPago | decimal(18,2) | N |  |  |  |  |
| 12 | SaldoAberto | decimal(18,2) | N |  |  |  |  |
| 13 | DataPagamento | date | S |  |  |  |  |
| 14 | StatusTitulo | varchar(20) | N |  |  |  |  |
| 15 | FormaPagamentoID | int | S |  |  |  | dbo.FormaPagamento.FormaPagamentoID |
| 16 | BancoID | int | S |  |  |  | dbo.Banco.BancoID |
| 17 | RenegociacaoOrigemID | int | S |  |  |  | dbo.Renegociacao.RenegociacaoID |
| 18 | RenegociacaoDestinoID | int | S |  |  |  | dbo.Renegociacao.RenegociacaoID |
| 19 | DataCriacao | datetime2 | N |  |  |  |  |
| 20 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 21 | RegistroAtivo | bit | N |  |  |  |  |
| 22 | RowVersion | timestamp | N |  |  |  |  |

## dbo.TituloReceberPerda  (168 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | TituloReceberPerdaID | bigint | N | PK | S |  |  |
| 2 | TituloReceberParcelaID | bigint | N |  |  |  | dbo.TituloReceberParcela.TituloReceberParcelaID |
| 3 | DataPerda | date | N |  |  |  |  |
| 4 | ValorPerda | decimal(18,2) | N |  |  |  |  |
| 5 | Motivo | varchar(200) | N |  |  |  |  |
| 6 | OrigemCarga | varchar(100) | N |  |  |  |  |
| 7 | DataCriacao | datetime2 | N |  |  |  |  |

## dbo.Transportadora  (8 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | TransportadoraID | int | N | PK | S |  |  |
| 2 | TransportadoraCodigo | varchar(10) | N |  |  |  |  |
| 3 | CNPJ | char(14) | N |  |  |  |  |
| 4 | RazaoSocial | varchar(150) | N |  |  |  |  |
| 5 | NomeFantasia | varchar(100) | N |  |  |  |  |
| 6 | Status | varchar(10) | N |  |  |  |  |
| 7 | DataCriacao | datetime2 | N |  |  |  |  |
| 8 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 9 | RegistroAtivo | bit | N |  |  |  |  |
| 10 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Venda  (52.407 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | VendaID | bigint | N | PK | S |  |  |
| 2 | NotaFiscalID | bigint | N |  |  |  | dbo.NotaFiscal.NotaFiscalID |
| 3 | PedidoID | int | N |  |  |  | dbo.Pedido.PedidoID |
| 4 | ClienteID | int | N |  |  |  | dbo.Cliente.ClienteID |
| 5 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 6 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 7 | DataVenda | date | N |  |  |  |  |
| 8 | ValorBruto | decimal(18,2) | N |  |  |  |  |
| 9 | Desconto | decimal(18,2) | N |  |  |  |  |
| 10 | Impostos | decimal(18,2) | N |  |  |  |  |
| 11 | Frete | decimal(18,2) | N |  |  |  |  |
| 12 | ValorLiquido | decimal(18,2) | N |  |  |  |  |
| 13 | Custo | decimal(18,2) | N |  |  |  |  |
| 14 | MargemBruta | decimal(18,2) | S |  |  | S |  |
| 15 | MargemBrutaPercentual | decimal(9,4) | S |  |  | S |  |
| 16 | DataCriacao | datetime2 | N |  |  |  |  |
| 17 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 18 | RegistroAtivo | bit | N |  |  |  |  |
| 19 | RowVersion | timestamp | N |  |  |  |  |

## dbo.VendaItem  (221.565 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | VendaItemID | bigint | N | PK | S |  |  |
| 2 | VendaID | bigint | N |  |  |  | dbo.Venda.VendaID |
| 3 | NotaFiscalItemID | bigint | N |  |  |  | dbo.NotaFiscalItem.NotaFiscalItemID |
| 4 | ProdutoID | int | N |  |  |  | dbo.Produto.ProdutoID |
| 5 | Quantidade | decimal(18,3) | N |  |  |  |  |
| 6 | PrecoUnitario | decimal(18,4) | N |  |  |  |  |
| 7 | Desconto | decimal(18,2) | N |  |  |  |  |
| 8 | Impostos | decimal(18,2) | N |  |  |  |  |
| 9 | ValorBruto | decimal(18,2) | N |  |  |  |  |
| 10 | ValorLiquido | decimal(18,2) | N |  |  |  |  |
| 11 | CustoUnitario | decimal(18,4) | N |  |  |  |  |
| 12 | CustoTotal | decimal(18,2) | S |  |  | S |  |
| 13 | MargemBruta | decimal(18,2) | S |  |  | S |  |
| 14 | MargemPercentual | decimal(9,4) | S |  |  | S |  |
| 15 | DataCriacao | datetime2 | N |  |  |  |  |
| 16 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 17 | RegistroAtivo | bit | N |  |  |  |  |
| 18 | RowVersion | timestamp | N |  |  |  |  |

## dbo.Vendedor  (56 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | VendedorID | int | N | PK | S |  |  |
| 2 | VendedorCodigo | varchar(10) | N |  |  |  |  |
| 3 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 4 | RegiaoID | int | N |  |  |  | dbo.Regiao.RegiaoID |
| 5 | GerenteID | int | N |  |  |  | dbo.Gerente.GerenteID |
| 6 | Nome | varchar(100) | N |  |  |  |  |
| 7 | DataAdmissao | date | N |  |  |  |  |
| 8 | DataDesligamento | date | S |  |  |  |  |
| 9 | Status | varchar(10) | N |  |  |  |  |
| 10 | DataCriacao | datetime2 | N |  |  |  |  |
| 11 | DataAtualizacao | datetime2 | S |  |  |  |  |
| 12 | RegistroAtivo | bit | N |  |  |  |  |
| 13 | RowVersion | timestamp | N |  |  |  |  |

## dbo.VendedorHistorico  (64 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | VendedorHistoricoID | int | N | PK | S |  |  |
| 2 | VendedorID | int | N |  |  |  | dbo.Vendedor.VendedorID |
| 3 | FilialID | int | N |  |  |  | dbo.Filial.FilialID |
| 4 | RegiaoID | int | N |  |  |  | dbo.Regiao.RegiaoID |
| 5 | GerenteID | int | N |  |  |  | dbo.Gerente.GerenteID |
| 6 | DataInicio | date | N |  |  |  |  |
| 7 | DataFim | date | S |  |  |  |  |
| 8 | MotivoAlteracao | varchar(100) | S |  |  |  |  |
| 9 | DataCriacao | datetime2 | N |  |  |  |  |

## stg.Gen_ClientePerfil  (1.200 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ClienteID | int | N | PK |  |  | dbo.Cliente.ClienteID |
| 2 | Seed | int | N |  |  |  |  |
| 3 | PerfilPagamento | varchar(20) | N |  |  |  |  |
| 4 | FatorDemanda | decimal(9,4) | N |  |  |  |  |
| 5 | ProbAtraso | decimal(9,4) | N |  |  |  |  |
| 6 | ProbPagamentoParcial | decimal(9,4) | N |  |  |  |  |
| 7 | AtrasoTipicoDias | smallint | N |  |  |  |  |

## stg.Gen_Parametro  (16 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ParametroID | int | N | PK | S |  |  |
| 2 | ParametroNome | varchar(60) | N |  |  |  |  |
| 3 | ParametroValor | varchar(200) | N |  |  |  |  |
| 4 | Descricao | varchar(200) | S |  |  |  |  |

## stg.Gen_ProdutoPerfil  (2.100 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | ProdutoID | int | N | PK |  |  | dbo.Produto.ProdutoID |
| 2 | Seed | int | N |  |  |  |  |
| 3 | PesoSelecao | decimal(9,4) | N |  |  |  |  |
| 4 | LoteBaseUnidades | int | N |  |  |  |  |
| 5 | PrazoReposicaoDias | smallint | N |  |  |  |  |
| 6 | CoberturaAlvoDias | smallint | N |  |  |  |  |

## stg.Gen_VendedorPerfil  (56 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | VendedorID | int | N | PK |  |  | dbo.Vendedor.VendedorID |
| 2 | Seed | int | N |  |  |  |  |
| 3 | PerfilPotencial | varchar(10) | N |  |  |  |  |
| 4 | ProbConversao | decimal(9,4) | N |  |  |  |  |
| 5 | FatorVolume | decimal(9,4) | N |  |  |  |  |
| 6 | MargemReferencia | decimal(9,4) | N |  |  |  |  |

## stg.Tally  (2.000.000 linhas no catálogo)

| # | Coluna | Tipo | Nulo | PK | Identity | Calculada | FK → |
|---|---|---|---|---|---|---|---|
| 1 | N | int | N | PK |  |  |  |
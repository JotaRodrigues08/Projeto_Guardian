-- 05_CreateIndexes.sql | Guardian EPI | Indices nao-clusterizados (PK ja e clustered; UNIQUE ja cria indice).
-- Criterio: FK de alto uso + filtros por data/cliente/produto/vendedor/filial. Chaves compostas: igualdade primeiro, data depois.
-- Nao duplicamos o que UNIQUE ja cobre (ex.: CotacaoItem(CotacaoID,...), NotaFiscalItem(NotaFiscalID,...), MetaVendedor(VendedorID,...)).
USE GuardianEPI;
GO

-- Carteira do vendedor; apoia FK e filtros por responsavel.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Cliente_Vendedor' AND object_id = OBJECT_ID(N'dbo.Cliente'))
    CREATE NONCLUSTERED INDEX IX_Cliente_Vendedor ON dbo.Cliente (VendedorID) INCLUDE (Status);
-- Clientes ativos/novos por filial.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Cliente_Filial_Status' AND object_id = OBJECT_ID(N'dbo.Cliente'))
    CREATE NONCLUSTERED INDEX IX_Cliente_Filial_Status ON dbo.Cliente (FilialID, Status) INCLUDE (DataCadastro);
-- Navega a hierarquia Linha > Familia > Categoria.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Produto_Linha' AND object_id = OBJECT_ID(N'dbo.Produto'))
    CREATE NONCLUSTERED INDEX IX_Produto_Linha ON dbo.Produto (LinhaID) INCLUDE (Status, ClasseGiro);
-- Historico por cliente em faixa de datas.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Cotacao_Cliente_Data' AND object_id = OBJECT_ID(N'dbo.Cotacao'))
    CREATE NONCLUSTERED INDEX IX_Cotacao_Cliente_Data ON dbo.Cotacao (ClienteID, DataCotacao) INCLUDE (StatusCotacao, ValorCotacao);
-- Conversao de cotacao por vendedor/mes.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Cotacao_Vendedor_Data' AND object_id = OBJECT_ID(N'dbo.Cotacao'))
    CREATE NONCLUSTERED INDEX IX_Cotacao_Vendedor_Data ON dbo.Cotacao (VendedorID, DataCotacao) INCLUDE (StatusCotacao, ValorCotacao);
-- Analise de produto em cotacoes (CotacaoID ja e coberto pelo UNIQUE).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CotacaoItem_Produto' AND object_id = OBJECT_ID(N'dbo.CotacaoItem'))
    CREATE NONCLUSTERED INDEX IX_CotacaoItem_Produto ON dbo.CotacaoItem (ProdutoID) INCLUDE (Quantidade, ValorLiquido);
-- Pedidos por cliente e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Pedido_Cliente_Data' AND object_id = OBJECT_ID(N'dbo.Pedido'))
    CREATE NONCLUSTERED INDEX IX_Pedido_Cliente_Data ON dbo.Pedido (ClienteID, DataPedido) INCLUDE (StatusPedido, ValorPedido);
-- Pedidos por vendedor e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Pedido_Vendedor_Data' AND object_id = OBJECT_ID(N'dbo.Pedido'))
    CREATE NONCLUSTERED INDEX IX_Pedido_Vendedor_Data ON dbo.Pedido (VendedorID, DataPedido) INCLUDE (StatusPedido, ValorPedido);
-- Pedidos por filial e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Pedido_Filial_Data' AND object_id = OBJECT_ID(N'dbo.Pedido'))
    CREATE NONCLUSTERED INDEX IX_Pedido_Filial_Data ON dbo.Pedido (FilialID, DataPedido) INCLUDE (StatusPedido, ValorPedido);
-- Filhos de um pai (filtrado: so linhas com pai).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Pedido_Pai' AND object_id = OBJECT_ID(N'dbo.Pedido'))
    CREATE NONCLUSTERED INDEX IX_Pedido_Pai ON dbo.Pedido (PedidoPaiID) WHERE PedidoPaiID IS NOT NULL;
-- Pedidos originados de uma cotacao (filtrado).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Pedido_Cotacao' AND object_id = OBJECT_ID(N'dbo.Pedido'))
    CREATE NONCLUSTERED INDEX IX_Pedido_Cotacao ON dbo.Pedido (CotacaoID) WHERE CotacaoID IS NOT NULL;
-- Itens de um pedido (FK mais usada).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PedidoItem_Pedido' AND object_id = OBJECT_ID(N'dbo.PedidoItem'))
    CREATE NONCLUSTERED INDEX IX_PedidoItem_Pedido ON dbo.PedidoItem (PedidoID) INCLUDE (ProdutoID, Quantidade, ValorLiquido, Custo);
-- Demanda por produto.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PedidoItem_Produto' AND object_id = OBJECT_ID(N'dbo.PedidoItem'))
    CREATE NONCLUSTERED INDEX IX_PedidoItem_Produto ON dbo.PedidoItem (ProdutoID) INCLUDE (Quantidade, ValorLiquido, Custo);
-- Ciclo operacional por item.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Expedicao_PedidoItem' AND object_id = OBJECT_ID(N'dbo.Expedicao'))
    CREATE NONCLUSTERED INDEX IX_Expedicao_PedidoItem ON dbo.Expedicao (PedidoItemID) INCLUDE (StatusExpedicao);
-- Reconciliacao Pedido > NF.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_NotaFiscal_Pedido' AND object_id = OBJECT_ID(N'dbo.NotaFiscal'))
    CREATE NONCLUSTERED INDEX IX_NotaFiscal_Pedido ON dbo.NotaFiscal (PedidoID) INCLUDE (StatusNF, ValorTotal);
-- NFs por cliente e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_NotaFiscal_Cliente_Data' AND object_id = OBJECT_ID(N'dbo.NotaFiscal'))
    CREATE NONCLUSTERED INDEX IX_NotaFiscal_Cliente_Data ON dbo.NotaFiscal (ClienteID, DataEmissao) INCLUDE (StatusNF, ValorTotal);
-- NFs por filial e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_NotaFiscal_Filial_Data' AND object_id = OBJECT_ID(N'dbo.NotaFiscal'))
    CREATE NONCLUSTERED INDEX IX_NotaFiscal_Filial_Data ON dbo.NotaFiscal (FilialID, DataEmissao) INCLUDE (StatusNF, ValorTotal);
-- Quantidade faturada por item de pedido.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_NotaFiscalItem_PedidoItem' AND object_id = OBJECT_ID(N'dbo.NotaFiscalItem'))
    CREATE NONCLUSTERED INDEX IX_NotaFiscalItem_PedidoItem ON dbo.NotaFiscalItem (PedidoItemID) INCLUDE (Quantidade, ValorTotal);
-- Produto faturado.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_NotaFiscalItem_Produto' AND object_id = OBJECT_ID(N'dbo.NotaFiscalItem'))
    CREATE NONCLUSTERED INDEX IX_NotaFiscalItem_Produto ON dbo.NotaFiscalItem (ProdutoID) INCLUDE (Quantidade, ValorTotal);
-- Faturamento mensal: scan de faixa de datas (SARGable).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Venda_Data' AND object_id = OBJECT_ID(N'dbo.Venda'))
    CREATE NONCLUSTERED INDEX IX_Venda_Data ON dbo.Venda (DataVenda) INCLUDE (ValorLiquido, Custo, VendedorID, FilialID);
-- Faturamento/margem por vendedor.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Venda_Vendedor_Data' AND object_id = OBJECT_ID(N'dbo.Venda'))
    CREATE NONCLUSTERED INDEX IX_Venda_Vendedor_Data ON dbo.Venda (VendedorID, DataVenda) INCLUDE (ValorLiquido, Custo);
-- Faturamento/margem por cliente.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Venda_Cliente_Data' AND object_id = OBJECT_ID(N'dbo.Venda'))
    CREATE NONCLUSTERED INDEX IX_Venda_Cliente_Data ON dbo.Venda (ClienteID, DataVenda) INCLUDE (ValorLiquido, Custo);
-- Faturamento por filial.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Venda_Filial_Data' AND object_id = OBJECT_ID(N'dbo.Venda'))
    CREATE NONCLUSTERED INDEX IX_Venda_Filial_Data ON dbo.Venda (FilialID, DataVenda) INCLUDE (ValorLiquido, Custo);
-- Faturamento/margem por produto.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_VendaItem_Produto' AND object_id = OBJECT_ID(N'dbo.VendaItem'))
    CREATE NONCLUSTERED INDEX IX_VendaItem_Produto ON dbo.VendaItem (ProdutoID) INCLUDE (Quantidade, ValorLiquido, CustoUnitario);
-- Liga venda ao item da NF.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_VendaItem_NotaFiscalItem' AND object_id = OBJECT_ID(N'dbo.VendaItem'))
    CREATE NONCLUSTERED INDEX IX_VendaItem_NotaFiscalItem ON dbo.VendaItem (NotaFiscalItemID);
-- Devolucao por NF.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Devolucao_NFOriginal' AND object_id = OBJECT_ID(N'dbo.Devolucao'))
    CREATE NONCLUSTERED INDEX IX_Devolucao_NFOriginal ON dbo.Devolucao (NotaFiscalOriginalID) INCLUDE (StatusDevolucao, ValorDevolucao);
-- Devolucao por cliente e periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Devolucao_Cliente_Data' AND object_id = OBJECT_ID(N'dbo.Devolucao'))
    CREATE NONCLUSTERED INDEX IX_Devolucao_Cliente_Data ON dbo.Devolucao (ClienteID, DataDevolucao) INCLUDE (ValorDevolucao);
-- Devolvido por item faturado.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DevolucaoItem_NFItem' AND object_id = OBJECT_ID(N'dbo.DevolucaoItem'))
    CREATE NONCLUSTERED INDEX IX_DevolucaoItem_NFItem ON dbo.DevolucaoItem (NotaFiscalItemID) INCLUDE (Quantidade, ValorTotal);
-- Devolucao por produto.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_DevolucaoItem_Produto' AND object_id = OBJECT_ID(N'dbo.DevolucaoItem'))
    CREATE NONCLUSTERED INDEX IX_DevolucaoItem_Produto ON dbo.DevolucaoItem (ProdutoID) INCLUDE (Quantidade, ValorTotal);
-- Compras por fornecedor.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Compra_Fornecedor_Data' AND object_id = OBJECT_ID(N'dbo.Compra'))
    CREATE NONCLUSTERED INDEX IX_Compra_Fornecedor_Data ON dbo.Compra (FornecedorID, DataCompra) INCLUDE (StatusCompra, ValorTotal);
-- Compras por filial.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Compra_Filial_Data' AND object_id = OBJECT_ID(N'dbo.Compra'))
    CREATE NONCLUSTERED INDEX IX_Compra_Filial_Data ON dbo.Compra (FilialID, DataCompra) INCLUDE (StatusCompra, ValorTotal);
-- Compras por produto.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_CompraItem_Produto' AND object_id = OBJECT_ID(N'dbo.CompraItem'))
    CREATE NONCLUSTERED INDEX IX_CompraItem_Produto ON dbo.CompraItem (ProdutoID) INCLUDE (Quantidade, CustoUnitario);
-- Saldo/kardex por produto e deposito (principal da tabela).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_EstoqueMov_Produto_Dep_Data' AND object_id = OBJECT_ID(N'dbo.EstoqueMovimentacao'))
    CREATE NONCLUSTERED INDEX IX_EstoqueMov_Produto_Dep_Data ON dbo.EstoqueMovimentacao (ProdutoID, DepositoID, DataMovimentacao) INCLUDE (Quantidade, ValorMovimentacao, TipoMovimentacao);
-- Movimento por periodo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_EstoqueMov_Data' AND object_id = OBJECT_ID(N'dbo.EstoqueMovimentacao'))
    CREATE NONCLUSTERED INDEX IX_EstoqueMov_Data ON dbo.EstoqueMovimentacao (DataMovimentacao) INCLUDE (TipoMovimentacao, Quantidade);
-- Rastreia a movimentacao ate o documento.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_EstoqueMov_Documento' AND object_id = OBJECT_ID(N'dbo.EstoqueMovimentacao'))
    CREATE NONCLUSTERED INDEX IX_EstoqueMov_Documento ON dbo.EstoqueMovimentacao (DocumentoOrigemTipo, DocumentoOrigemID);
-- Agregacao de metas por mes (UNIQUE ja cobre vendedor).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_MetaVendedor_Periodo' AND object_id = OBJECT_ID(N'dbo.MetaVendedor'))
    CREATE NONCLUSTERED INDEX IX_MetaVendedor_Periodo ON dbo.MetaVendedor (Periodo) INCLUDE (MetaFaturamento, MetaMargem, VendedorID, FilialID);
-- Entrega por NF.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Entrega_NF' AND object_id = OBJECT_ID(N'dbo.Entrega'))
    CREATE NONCLUSTERED INDEX IX_Entrega_NF ON dbo.Entrega (NotaFiscalID) INCLUDE (StatusEntrega, DataEntrega);
-- Performance da transportadora.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Entrega_Transp_Prevista' AND object_id = OBJECT_ID(N'dbo.Entrega'))
    CREATE NONCLUSTERED INDEX IX_Entrega_Transp_Prevista ON dbo.Entrega (TransportadoraID, DataPrevistaEntrega) INCLUDE (DataEntrega, StatusEntrega);
-- Entregas por pedido (OTIF).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Entrega_Pedido' AND object_id = OBJECT_ID(N'dbo.Entrega'))
    CREATE NONCLUSTERED INDEX IX_Entrega_Pedido ON dbo.Entrega (PedidoID);
-- Carteira do cliente.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Titulo_Cliente' AND object_id = OBJECT_ID(N'dbo.TituloReceber'))
    CREATE NONCLUSTERED INDEX IX_Titulo_Cliente ON dbo.TituloReceber (ClienteID);
-- Rastreio Venda > Titulo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Titulo_Venda' AND object_id = OBJECT_ID(N'dbo.TituloReceber'))
    CREATE NONCLUSTERED INDEX IX_Titulo_Venda ON dbo.TituloReceber (VendaID);
-- Rastreio NF > Titulo.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Titulo_NF' AND object_id = OBJECT_ID(N'dbo.TituloReceber'))
    CREATE NONCLUSTERED INDEX IX_Titulo_NF ON dbo.TituloReceber (NotaFiscalID);
-- Aging e vencimentos em faixa de datas.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Parcela_Vencimento' AND object_id = OBJECT_ID(N'dbo.TituloReceberParcela'))
    CREATE NONCLUSTERED INDEX IX_Parcela_Vencimento ON dbo.TituloReceberParcela (DataVencimento) INCLUDE (TituloReceberID, ValorOriginal, SaldoAberto, StatusTitulo);
-- Saldo da parcela na data de referencia (D15).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Recebimento_Parcela_Data' AND object_id = OBJECT_ID(N'dbo.Recebimento'))
    CREATE NONCLUSTERED INDEX IX_Recebimento_Parcela_Data ON dbo.Recebimento (TituloReceberParcelaID, DataRecebimento) INCLUDE (ValorRecebido, Juros, Multa, DescontoFinanceiro, StatusRecebimento);
-- Recebimento mensal.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Recebimento_Data' AND object_id = OBJECT_ID(N'dbo.Recebimento'))
    CREATE NONCLUSTERED INDEX IX_Recebimento_Data ON dbo.Recebimento (DataRecebimento) INCLUDE (ValorRecebido, Juros, Multa, DescontoFinanceiro);
-- Reconstroi vencimento/status por data.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_TituloHist_Parcela_Data' AND object_id = OBJECT_ID(N'dbo.TituloReceberHistorico'))
    CREATE NONCLUSTERED INDEX IX_TituloHist_Parcela_Data ON dbo.TituloReceberHistorico (TituloReceberParcelaID, DataEvento) INCLUDE (TipoEvento, StatusNovo, DataVencimentoNovo);
GO
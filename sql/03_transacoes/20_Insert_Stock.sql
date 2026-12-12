-- GUARDIAN | 20_Insert_Stock.sql | Revisao 1 | SQL Server
-- Escopo: entradas fisicas de compras RECEBIDAS. UMA movimentacao por CompraItem.
-- Nao baixa estoque por pedido: saidas serao geradas uma unica vez na expedicao.
-- Nenhuma saida sera gerada novamente pela NF/venda.
-- Inventario inicial = ZERO; nao cria linha de quantidade zero (CHECK proibe).
-- Compras do 19, inclusive recebimentos em 01/01/2024, constituem as primeiras entradas.
-- Convencao DocumentoOrigemTipo='COMPRA_ITEM'; DocumentoOrigemID=CompraItemID.
-- Significado documentado: id do ITEM, nao CompraID. Rastrear cabecalho via CompraItem.
-- Tipos/origens sao polimorficos como aprovado: integridade validada explicitamente.
-- DataMovimentacao e DATE: no mesmo dia, recebimentos precedem futuras expedicoes.
-- Projecao de atendimento usa pedidos como simulacao, SEM persistir saidas.
-- Nenhum saldo e gravado no cadastro; e derivado do livro de movimentacoes.
-- Nao usa volume artificial de ajustes/inventarios para atingir 500000 linhas.
-- Reexecucao bloqueada se houver qualquer movimentacao (nao sobrescreve livro).
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
         @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Di IS NULL OR @Df IS NULL OR @Df<@Di THROW 52001,'Periodo historico invalido.',1;
 IF EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao)
    THROW 52002,'Estoque ja possui movimentacoes. Nao duplicar entradas; planeje recarga com manutencao.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Compra WHERE StatusCompra='RECEBIDA')
    THROW 52003,'Execute e valide primeiro o 19 de compras.',1;
 IF EXISTS(SELECT 1 FROM dbo.Compra WHERE StatusCompra<>'RECEBIDA')
    THROW 52004,'Esta revisao exige compras integralmente recebidas; recebimento parcial requer modelo especifico.',1;
 IF EXISTS(SELECT 1 FROM dbo.Compra c LEFT JOIN dbo.CompraItem i ON i.CompraID=c.CompraID
    GROUP BY c.CompraID,c.ValorTotal HAVING COUNT(i.CompraItemID)=0 OR SUM(i.ValorTotal)<>c.ValorTotal)
    THROW 52005,'Compras sem itens ou valores nao reconciliados.',1;
 IF EXISTS(SELECT 1 FROM dbo.Compra c JOIN dbo.CompraItem i ON i.CompraID=c.CompraID
    JOIN dbo.Produto p ON p.ProdutoID=i.ProdutoID JOIN dbo.Deposito d ON d.DepositoID=c.DepositoID
    JOIN dbo.Fornecedor f ON f.FornecedorID=c.FornecedorID
    WHERE c.DataRecebimento IS NULL OR c.DataRecebimento<c.DataCompra
       OR c.DataRecebimento<@Di OR c.DataRecebimento>@Df OR c.DataCompra<f.DataCadastro
       OR c.DataCompra<p.DataCadastro OR c.DataRecebimento>=p.DataDescontinuacao
       OR d.FilialID<>c.FilialID OR i.Quantidade<=0 OR i.CustoUnitario<=0
       OR ABS(i.ValorTotal-ROUND(i.Quantidade*i.CustoUnitario,2))>0.01)
    THROW 52006,'Datas, deposito, quantidade ou custo inconsistentes nas compras.',1;
 IF OBJECT_ID('tempdb..#Projecao20') IS NOT NULL DROP TABLE #Projecao20;
 BEGIN TRANSACTION;
 INSERT dbo.EstoqueMovimentacao(DataMovimentacao,FilialID,DepositoID,ProdutoID,TipoMovimentacao,
    DocumentoOrigemTipo,DocumentoOrigemID,TransferenciaGrupoID,Quantidade,CustoUnitario)
 SELECT c.DataRecebimento,c.FilialID,c.DepositoID,i.ProdutoID,'ENTRADA',
    'COMPRA_ITEM',i.CompraItemID,NULL,i.Quantidade,i.CustoUnitario
 FROM dbo.Compra c JOIN dbo.CompraItem i ON i.CompraID=c.CompraID WHERE c.StatusCompra='RECEBIDA';
 SET @Linhas=@@ROWCOUNT;
 IF @Linhas<>(SELECT COUNT_BIG(*) FROM dbo.CompraItem)
    THROW 52007,'Quantidade de entradas diferente da quantidade de itens recebidos.',1;
 IF EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao
    GROUP BY DocumentoOrigemTipo,DocumentoOrigemID HAVING COUNT(*)<>1)
    THROW 52008,'Origem de entrada duplicada.',1;
 IF EXISTS(SELECT 1 FROM dbo.CompraItem i JOIN dbo.Compra c ON c.CompraID=i.CompraID
    LEFT JOIN dbo.EstoqueMovimentacao m ON m.DocumentoOrigemTipo='COMPRA_ITEM' AND m.DocumentoOrigemID=i.CompraItemID
    WHERE m.EstoqueMovimentacaoID IS NULL OR m.TipoMovimentacao<>'ENTRADA'
       OR m.ProdutoID<>i.ProdutoID OR m.FilialID<>c.FilialID OR m.DepositoID<>c.DepositoID
       OR m.DataMovimentacao<>c.DataRecebimento OR m.Quantidade<>i.Quantidade
       OR m.CustoUnitario<>i.CustoUnitario OR ABS(m.ValorMovimentacao-i.ValorTotal)>0.01)
    THROW 52009,'Entrada nao reconciliada com sua compra original.',1;
 -- Simulacao de consumo da demanda, jamais inserida em EstoqueMovimentacao.
 -- Dois instantes logicos por dia: 0=recebimento, 1=demanda.
 ;WITH eventos AS(
    SELECT ProdutoID,FilialID,DepositoID,DataMovimentacao AS Data,0 AS OrdemDia,SUM(Quantidade) AS Delta
    FROM dbo.EstoqueMovimentacao GROUP BY ProdutoID,FilialID,DepositoID,DataMovimentacao
    UNION ALL
    SELECT i.ProdutoID,p.FilialID,i.DepositoID,p.DataPedido,1,-SUM(i.Quantidade)
    FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID
    WHERE p.PedidoTipo='FILHO' AND p.StatusPedido<>'CANCELADO' AND i.StatusItem<>'CANCELADO'
    GROUP BY i.ProdutoID,p.FilialID,i.DepositoID,p.DataPedido
 )
 SELECT *,SUM(Delta) OVER(PARTITION BY ProdutoID,FilialID,DepositoID
    ORDER BY Data,OrdemDia ROWS UNBOUNDED PRECEDING) AS SaldoProjetado
 INTO #Projecao20 FROM eventos;
 IF EXISTS(SELECT 1 FROM #Projecao20 WHERE SaldoProjetado<0)
    THROW 52010,'Entrada insuficiente antes de uma demanda. Nao antecipar saidas nem inventar ajustes.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '20_Insert_Stock.sql','Entradas de compras recebidas',@Inicio,'OK',@Linhas,NULL;
 SELECT 'Saldo projetado negativo contra demanda dos pedidos' AS Regra,
    COUNT_BIG(*) AS Ocorrencias FROM #Projecao20 WHERE SaldoProjetado<0;
 DROP TABLE #Projecao20;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#Projecao20') IS NOT NULL DROP TABLE #Projecao20;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '20_Insert_Stock.sql','Entradas de compras recebidas',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- CAMADA AUXILIAR: saldo quantitativo atual por produto/filial/deposito.
-- Sem valor monetario de estoque: definicao de custeio/estorno nao deve ser inferida
-- simplesmente da soma de custos estimados de venda.
CREATE OR ALTER VIEW mart.vw_EstoqueAtual
AS
 SELECT FilialID,DepositoID,ProdutoID,SUM(Quantidade) AS SaldoQuantidade,
    MAX(DataMovimentacao) AS UltimaDataMovimentacao,COUNT_BIG(*) AS QuantidadeMovimentacoes
 FROM dbo.EstoqueMovimentacao GROUP BY FilialID,DepositoID,ProdutoID;
GO
-- Posicao quantitativa por data parametrizavel. Nao contem demanda/reserva de pedidos.
CREATE OR ALTER FUNCTION dbo.fn_EstoquePosicao(@DataReferencia DATE)
RETURNS TABLE
AS RETURN
 SELECT FilialID,DepositoID,ProdutoID,SUM(Quantidade) AS SaldoQuantidade
 FROM dbo.EstoqueMovimentacao WHERE DataMovimentacao<=@DataReferencia
 GROUP BY FilialID,DepositoID,ProdutoID;
GO
-- VALIDACAO: quantidade de movimentos deve coincidir com quantidade de itens de compra.
SELECT (SELECT COUNT_BIG(*) FROM dbo.CompraItem) AS ItensCompra,
       (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao WHERE DocumentoOrigemTipo='COMPRA_ITEM') AS EntradasCompra;
SELECT TipoMovimentacao,COUNT_BIG(*) AS Movimentacoes,SUM(Quantidade) AS Quantidade,
       SUM(ValorMovimentacao) AS ValorMovimentado FROM dbo.EstoqueMovimentacao GROUP BY TipoMovimentacao;
SELECT f.FilialCodigo,d.DepositoCodigo,COUNT_BIG(*) AS ProdutosComSaldo,
       SUM(e.SaldoQuantidade) AS UnidadesAgregadas
FROM mart.vw_EstoqueAtual e JOIN dbo.Filial f ON f.FilialID=e.FilialID
JOIN dbo.Deposito d ON d.DepositoID=e.DepositoID WHERE e.SaldoQuantidade>0
GROUP BY f.FilialCodigo,d.DepositoCodigo ORDER BY f.FilialCodigo,d.DepositoCodigo;
-- UnidadesAgregadas mistura UN/PAR etc.; indicador tecnico, nao quantidade comercial comparavel.
SELECT 'Saldo atual negativo' AS Regra,COUNT_BIG(*) AS Ocorrencias
FROM mart.vw_EstoqueAtual WHERE SaldoQuantidade<0
UNION ALL
SELECT 'Origem sem item de compra',COUNT_BIG(*) FROM dbo.EstoqueMovimentacao m
LEFT JOIN dbo.CompraItem i ON i.CompraItemID=m.DocumentoOrigemID
WHERE m.DocumentoOrigemTipo='COMPRA_ITEM' AND i.CompraItemID IS NULL;
-- Exemplo de fechamento: apenas livro fisico carregado, nao saldo projetado.
DECLARE @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA'));
SELECT @Ref AS DataReferencia,COUNT_BIG(*) AS PosicoesProdutoDeposito
FROM dbo.fn_EstoquePosicao(@Ref);
GO

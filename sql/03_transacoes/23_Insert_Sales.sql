-- GUARDIAN | 23_Insert_Sales.sql | REVISAO 1 COMPLETA | SQL Server
-- SOMENTE Venda e VendaItem. Nenhum titulo/recebimento/movimento de estoque.
-- Dependencia: 22 concluido. Uma venda por NF AUTORIZADA, um item por item fiscal.
-- Receita liquida = bruto-desconto-impostos; frete destacado, nao integra receita de produtos.
-- Valor financeiro futuro = total da NF, NAO receita liquida comercial.
-- Custo = referencia estimada registrada na SAIDA da expedicao (nao FIFO/custeio contabil).
-- Impostos: rateio proporcional por valor fiscal liquido; ultimo item absorve centavos.
-- Vendedor = responsavel gravado no pedido; nao substitui pelo atual do cliente.
-- Cliente inativo: permitido cumprir pedido anterior a inativacao; proibida nova negociacao apos ela.
-- Produto descontinuado: NF/venda antes da descontinuacao, conforme regra anterior.
-- DDL existente suficiente. Nao cria/atualiza cadastros ou altera status de NF/pedido.
-- Executar isoladamente. Reexecucao bloqueada quando Venda/VendaItem ja possuem linhas.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Bad BIGINT=0,@NV BIGINT=0,@NI BIGINT=0,
 @Linhas BIGINT=0,@EstoqueAntes BIGINT=0;
IF @@TRANCOUNT<>0 THROW 52300,'Execute fora de uma transacao preexistente.',1;
BEGIN TRY
 DECLARE @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Df IS NULL THROW 52301,'DATA_FIM invalida.',1;
 IF EXISTS(SELECT 1 FROM dbo.Venda) OR EXISTS(SELECT 1 FROM dbo.VendaItem)
    THROW 52302,'Vendas ja existem. Nao duplicar nem sobrescrever.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.NotaFiscal WHERE StatusNF='AUTORIZADA')
    THROW 52303,'Execute e valide o 22 primeiro.',1;
 IF COL_LENGTH('dbo.NotaFiscalItem','ExpedicaoID') IS NULL
    THROW 52304,'Rastreabilidade NFItem/Expedicao ausente. Revisar script 22.',1;
 IF OBJECT_ID('tempdb..#N23') IS NOT NULL DROP TABLE #N23;
 IF OBJECT_ID('tempdb..#B23') IS NOT NULL DROP TABLE #B23;
 IF OBJECT_ID('tempdb..#I23') IS NOT NULL DROP TABLE #I23;
 IF OBJECT_ID('tempdb..#H23') IS NOT NULL DROP TABLE #H23;
 IF OBJECT_ID('tempdb..#V23') IS NOT NULL DROP TABLE #V23;
 RAISERROR('23 | 1/7 - Preparando notas autorizadas e responsaveis comerciais.',10,1) WITH NOWAIT;
 SELECT n.NotaFiscalID,n.PedidoID,n.ClienteID,n.FilialID,n.DataEmissao,
    n.ValorProdutos,n.ValorDesconto,n.ValorFrete,n.ValorImpostos,n.ValorTotal,p.VendedorID
 INTO #N23 FROM dbo.NotaFiscal n JOIN dbo.Pedido p ON p.PedidoID=n.PedidoID WHERE n.StatusNF='AUTORIZADA';
 CREATE UNIQUE CLUSTERED INDEX CX_N23 ON #N23(NotaFiscalID);
 SELECT @NV=COUNT_BIG(*) FROM #N23;
 IF @NV<>(SELECT COUNT_BIG(*) FROM dbo.NotaFiscal WHERE StatusNF='AUTORIZADA')
    THROW 52305,'NF sem pedido valido.',1;
 SELECT @Bad=COUNT_BIG(*) FROM #N23 n JOIN dbo.Pedido p ON p.PedidoID=n.PedidoID
 JOIN dbo.Cliente c ON c.ClienteID=n.ClienteID JOIN dbo.Vendedor v ON v.VendedorID=n.VendedorID
 WHERE n.DataEmissao<p.DataPedido OR n.DataEmissao>@Df OR n.DataEmissao<c.DataCadastro
    OR p.ClienteID<>n.ClienteID OR p.FilialID<>n.FilialID OR p.PedidoTipo<>'FILHO'
    OR p.DataPedido>=c.DataInativacao OR v.DataAdmissao>n.DataEmissao
    OR (v.DataDesligamento IS NOT NULL AND n.DataEmissao>v.DataDesligamento)
 OPTION(RECOMPILE);
 IF @Bad>0 THROW 52306,'Cliente, responsavel, filial ou datas incompativeis.',1;
 RAISERROR('23 | 2/7 - Snapshot de itens fiscais e custos das saidas.',10,1) WITH NOWAIT;
 CREATE TABLE #B23(
   NotaFiscalItemID BIGINT NOT NULL PRIMARY KEY,NotaFiscalID BIGINT NOT NULL,ProdutoID INT NOT NULL,
   ProdutoCodigo VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
   Quantidade DECIMAL(18,3) NOT NULL,PrecoUnitario DECIMAL(18,4) NOT NULL,
   Desconto DECIMAL(18,2) NOT NULL,Bruto DECIMAL(18,2) NOT NULL,LiquidoFiscal DECIMAL(18,2) NOT NULL,
   CustoUnitario DECIMAL(18,4) NOT NULL,ImpostoNF DECIMAL(18,2) NOT NULL
 );
 -- Escopo inferior: dependencia da coluna acrescentada no 22 e erros de compilacao trataveis.
 EXEC sys.sp_executesql N'
 INSERT #B23
 SELECT i.NotaFiscalItemID,i.NotaFiscalID,i.ProdutoID,p.ProdutoCodigo,i.Quantidade,i.ValorUnitario,
   i.ValorDesconto,CAST(ROUND(i.Quantidade*i.ValorUnitario,2) AS DECIMAL(18,2)),i.ValorTotal,
   m.CustoUnitario,n.ValorImpostos
 FROM dbo.NotaFiscalItem i JOIN #N23 n ON n.NotaFiscalID=i.NotaFiscalID
 JOIN dbo.Produto p ON p.ProdutoID=i.ProdutoID
 JOIN dbo.Expedicao e ON e.ExpedicaoID=i.ExpedicaoID AND e.StatusExpedicao=''EXPEDIDO''
   AND e.PedidoID=n.PedidoID AND e.PedidoItemID=i.PedidoItemID AND e.FilialID=n.FilialID
   AND e.QuantidadeExpedida=i.Quantidade AND e.DataExpedicao=n.DataEmissao
 JOIN dbo.EstoqueMovimentacao m ON m.DocumentoOrigemTipo=''EXPEDICAO'' AND m.DocumentoOrigemID=e.ExpedicaoID
   AND m.TipoMovimentacao=''SAIDA'' AND m.ProdutoID=i.ProdutoID AND m.FilialID=n.FilialID
   AND m.DepositoID=e.DepositoID AND m.Quantidade=-i.Quantidade AND m.DataMovimentacao=e.DataExpedicao
 WHERE n.DataEmissao>=p.DataCadastro AND (p.DataDescontinuacao IS NULL OR n.DataEmissao<p.DataDescontinuacao)
 OPTION(RECOMPILE);';
 SELECT @NI=COUNT_BIG(*) FROM #B23;
 IF @NI<>(SELECT COUNT_BIG(*) FROM dbo.NotaFiscalItem i JOIN #N23 n ON n.NotaFiscalID=i.NotaFiscalID)
    THROW 52307,'Item fiscal sem origem/custo reconciliado ou fora da vigencia.',1;
 CREATE INDEX IX_B23_NF ON #B23(NotaFiscalID,ProdutoCodigo,NotaFiscalItemID);
 IF EXISTS(SELECT 1 FROM #B23 WHERE Bruto-Desconto<>LiquidoFiscal OR Quantidade<=0 OR CustoUnitario<0 OR LiquidoFiscal<0)
    THROW 52308,'Valores fiscais ou custo invalidos.',1;
 RAISERROR('23 | 3/7 - Rateando impostos com residual de centavos.',10,1) WITH NOWAIT;
 ;WITH b AS(
 SELECT *,SUM(LiquidoFiscal) OVER(PARTITION BY NotaFiscalID) AS BaseNF,
   ROW_NUMBER() OVER(PARTITION BY NotaFiscalID ORDER BY ProdutoCodigo,NotaFiscalItemID) AS RN,
   COUNT(*) OVER(PARTITION BY NotaFiscalID) AS NItens FROM #B23
 ),r AS(
 SELECT *,CAST(CASE WHEN BaseNF=0 THEN 0 ELSE ROUND(ImpostoNF*LiquidoFiscal/NULLIF(BaseNF,0),2) END AS DECIMAL(18,2)) AS ImpostoBase FROM b
 ),a AS(
 SELECT *,SUM(ImpostoBase) OVER(PARTITION BY NotaFiscalID ORDER BY ProdutoCodigo,NotaFiscalItemID
   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS ImpostosAnteriores FROM r
 )
 SELECT NotaFiscalItemID,NotaFiscalID,ProdutoID,Quantidade,PrecoUnitario,Desconto,Bruto,LiquidoFiscal,CustoUnitario,
   CAST(CASE WHEN RN=NItens THEN ImpostoNF-ISNULL(ImpostosAnteriores,0) ELSE ImpostoBase END AS DECIMAL(18,2)) AS Impostos,
   CAST(ROUND(Quantidade*CustoUnitario,2) AS DECIMAL(18,2)) AS CustoTotal
 INTO #I23 FROM a OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_I23 ON #I23(NotaFiscalItemID);
 CREATE INDEX IX_I23_NF ON #I23(NotaFiscalID);
 IF EXISTS(SELECT 1 FROM #I23 WHERE Impostos<0 OR Impostos>LiquidoFiscal)
    THROW 52309,'Rateio tributario invalido: liquido negativo ou imposto excessivo.',1;
 SELECT NotaFiscalID,SUM(Bruto) AS Bruto,SUM(Desconto) AS Desconto,SUM(Impostos) AS Impostos,
   SUM(LiquidoFiscal-Impostos) AS Liquido,SUM(CustoTotal) AS Custo
 INTO #H23 FROM #I23 GROUP BY NotaFiscalID;
 CREATE UNIQUE CLUSTERED INDEX CX_H23 ON #H23(NotaFiscalID);
 SELECT @Bad=COUNT_BIG(*) FROM #N23 n LEFT JOIN #H23 h ON h.NotaFiscalID=n.NotaFiscalID
 WHERE h.NotaFiscalID IS NULL OR h.Bruto<>n.ValorProdutos OR h.Desconto<>n.ValorDesconto
    OR h.Impostos<>n.ValorImpostos OR h.Liquido+h.Impostos+n.ValorFrete<>n.ValorTotal
 OPTION(RECOMPILE);
 IF @Bad>0 THROW 52310,'Rateio/totais preparados nao fecham com o documento fiscal.',1;
 CREATE TABLE #V23(VendaID BIGINT NOT NULL PRIMARY KEY,NotaFiscalID BIGINT NOT NULL UNIQUE);
 SELECT @EstoqueAntes=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao;
 RAISERROR('23 | 4/7 - Inserindo cabecalhos de venda em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM dbo.Venda) OR EXISTS(SELECT 1 FROM dbo.VendaItem)
    THROW 52311,'Outra carga inseriu vendas durante a preparacao.',1;
 INSERT dbo.Venda(NotaFiscalID,PedidoID,ClienteID,VendedorID,FilialID,DataVenda,
   ValorBruto,Desconto,Impostos,Frete,ValorLiquido,Custo)
 OUTPUT inserted.VendaID,inserted.NotaFiscalID INTO #V23(VendaID,NotaFiscalID)
 SELECT n.NotaFiscalID,n.PedidoID,n.ClienteID,n.VendedorID,n.FilialID,n.DataEmissao,
   h.Bruto,h.Desconto,h.Impostos,n.ValorFrete,h.Liquido,h.Custo
 FROM #N23 n JOIN #H23 h ON h.NotaFiscalID=n.NotaFiscalID OPTION(RECOMPILE);
 RAISERROR('23 | 5/7 - Inserindo itens comerciais.',10,1) WITH NOWAIT;
 EXEC sys.sp_executesql N'
 INSERT dbo.VendaItem(VendaID,NotaFiscalItemID,ProdutoID,Quantidade,PrecoUnitario,Desconto,Impostos,
   ValorBruto,ValorLiquido,CustoUnitario)
 SELECT v.VendaID,i.NotaFiscalItemID,i.ProdutoID,i.Quantidade,i.PrecoUnitario,i.Desconto,i.Impostos,
   i.Bruto,i.LiquidoFiscal-i.Impostos,i.CustoUnitario
 FROM #I23 i JOIN #V23 v ON v.NotaFiscalID=i.NotaFiscalID OPTION(RECOMPILE);';
 RAISERROR('23 | 6/7 - Reconciliando vendas, itens e preservacao do estoque.',10,1) WITH NOWAIT;
 IF (SELECT COUNT_BIG(*) FROM dbo.Venda)<>@NV OR (SELECT COUNT_BIG(*) FROM dbo.VendaItem)<>@NI
    THROW 52312,'Contagem de vendas/itens divergente.',1;
 SELECT @Bad=COUNT_BIG(*) FROM dbo.Venda v JOIN(
   SELECT VendaID,SUM(ValorBruto) AS Bruto,SUM(Desconto) AS Desconto,SUM(Impostos) AS Impostos,
      SUM(ValorLiquido) AS Liquido,SUM(CustoTotal) AS Custo,SUM(MargemBruta) AS Margem
   FROM dbo.VendaItem GROUP BY VendaID) a ON a.VendaID=v.VendaID
 WHERE v.ValorBruto<>a.Bruto OR v.Desconto<>a.Desconto OR v.Impostos<>a.Impostos
    OR v.ValorLiquido<>a.Liquido OR v.Custo<>a.Custo OR v.MargemBruta<>a.Margem OPTION(RECOMPILE);
 IF @Bad>0 THROW 52313,'Cabecalho de venda divergente dos itens.',1;
 SELECT @Bad=COUNT_BIG(*) FROM dbo.VendaItem vi JOIN #I23 i ON i.NotaFiscalItemID=vi.NotaFiscalItemID
 JOIN dbo.Venda v ON v.VendaID=vi.VendaID
 WHERE v.NotaFiscalID<>i.NotaFiscalID OR vi.ProdutoID<>i.ProdutoID OR vi.Quantidade<>i.Quantidade
    OR vi.Impostos<>i.Impostos OR vi.CustoUnitario<>i.CustoUnitario OPTION(RECOMPILE);
 IF @Bad>0 THROW 52314,'Origem do item de venda inconsistente.',1;
 IF EXISTS(SELECT 1 FROM dbo.VendaItem GROUP BY NotaFiscalItemID HAVING COUNT(*)>1)
    THROW 52315,'Item fiscal comercializado duas vezes.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@EstoqueAntes
    THROW 52316,'Movimentacoes alteradas durante a carga. Revisar concorrencia/triggers.',1;
 COMMIT;
 SET @Linhas=@NV+@NI;
 EXEC audit.usp_RegistrarExecucao '23_Insert_Sales.sql','Venda comercial a partir de NF autorizada',@Inicio,'OK',@Linhas,NULL;
 RAISERROR('23 | 7/7 - COMMIT concluido. Nenhuma nova movimentacao de estoque.',10,1) WITH NOWAIT;
 SELECT @NV AS Vendas,@NI AS ItensVenda,@EstoqueAntes AS MovimentosEstoqueAntes,
   (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao) AS MovimentosEstoqueDepois;
 DROP TABLE #N23; DROP TABLE #B23; DROP TABLE #I23; DROP TABLE #H23; DROP TABLE #V23;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#N23') IS NOT NULL DROP TABLE #N23;
 IF OBJECT_ID('tempdb..#B23') IS NOT NULL DROP TABLE #B23;
 IF OBJECT_ID('tempdb..#I23') IS NOT NULL DROP TABLE #I23;
 IF OBJECT_ID('tempdb..#H23') IS NOT NULL DROP TABLE #H23;
 IF OBJECT_ID('tempdb..#V23') IS NOT NULL DROP TABLE #V23;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '23_Insert_Sales.sql','Venda comercial a partir de NF autorizada',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT COUNT_BIG(*) AS Vendas,SUM(ValorBruto) AS Bruto,SUM(Desconto) AS Descontos,SUM(Impostos) AS Impostos,
   SUM(ValorLiquido) AS ReceitaLiquida,SUM(Custo) AS CustoEstimado,SUM(MargemBruta) AS MargemBruta,
   CAST(SUM(MargemBruta)/NULLIF(SUM(ValorLiquido),0) AS DECIMAL(9,4)) AS MargemPonderada
FROM dbo.Venda;
SELECT f.FilialCodigo,COUNT_BIG(*) AS Vendas,SUM(v.ValorLiquido) AS ReceitaLiquida,SUM(v.MargemBruta) AS MargemBruta
FROM dbo.Venda v JOIN dbo.Filial f ON f.FilialID=v.FilialID GROUP BY f.FilialCodigo;
SELECT 'NF autorizada sem venda' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.NotaFiscal n
WHERE n.StatusNF='AUTORIZADA' AND NOT EXISTS(SELECT 1 FROM dbo.Venda v WHERE v.NotaFiscalID=n.NotaFiscalID)
UNION ALL SELECT 'Venda sem NF autorizada',COUNT_BIG(*) FROM dbo.Venda v JOIN dbo.NotaFiscal n ON n.NotaFiscalID=v.NotaFiscalID WHERE n.StatusNF<>'AUTORIZADA'
UNION ALL SELECT 'Reconciliacao fiscal/comercial divergente',COUNT_BIG(*) FROM dbo.Venda v JOIN dbo.NotaFiscal n ON n.NotaFiscalID=v.NotaFiscalID
WHERE v.ValorLiquido+v.Impostos+v.Frete<>n.ValorTotal
UNION ALL SELECT 'Quantidade comercial divergente',COUNT_BIG(*) FROM dbo.VendaItem v JOIN dbo.NotaFiscalItem i ON i.NotaFiscalItemID=v.NotaFiscalItemID WHERE v.Quantidade<>i.Quantidade;
GO

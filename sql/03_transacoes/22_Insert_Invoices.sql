-- GUARDIAN | 22_Insert_Invoices.sql | REVISAO 1 | SQL Server
-- Dependencia: 21 R3 concluido e validado. Executar isoladamente.
-- Gera SOMENTE NotaFiscal e NotaFiscalItem. NAO gera Venda, titulo ou movimento de estoque.
-- Status desta carga: AUTORIZADA (simulacao interna, SEM autorizacao real).
-- Cancelamentos/denegacoes exigem cenario especifico com tratamento logistico/financeiro;
-- nao sao inventados sobre mercadoria expedida para criar diversidade artificial.
-- Uma NF por pedido filho + numero de lote + data efetiva da expedicao.
-- Uma linha de NF por evento expedido. Novo campo NotaFiscalItem.ExpedicaoID BIGINT NULL,
-- FK e UNIQUE filtrado impedem faturar duas vezes o mesmo evento nesta revisao.
-- UNIQUE(NotaFiscalID,PedidoItemID) permanece: cada grupo inclui apenas um lote por item.
-- Emissao e saida = data efetiva de expedicao (mesmo dia; sem sequencia intradiaria).
-- Este e ambiente didatico, nao implementa legislacao/processamento de NF-e.
-- ChaveNFe numerica com prefixo '00' deliberadamente invalido; nunca enviar a SEFAZ.
-- Serie 900, numero sintetico sequencial GLOBAL e unico tambem por filial/serie.
-- Impostos sinteticos de 8% incluidos no preco, NAO somados novamente ao total.
-- Frete = zero nesta carga. ValorTotal=produtos-desconto; nao excede quantidade contratada.
-- Origem do preco/desconto = PedidoItem. Desconto proporcional a quantidade expedida,
-- com residual de centavos atribuido ao ultimo lote expedido do item.
-- Limpeza 16 continua compativel: NotaFiscalItem e excluido antes de Expedicao.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0,@Bad BIGINT=0,
 @QtdNF BIGINT=0,@QtdItens BIGINT=0,@EstoqueAntes BIGINT=0;
IF @@TRANCOUNT<>0 THROW 52200,'Execute fora de outra transacao.',1;
BEGIN TRY
 DECLARE @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Df IS NULL THROW 52201,'DATA_FIM invalida.',1;
 IF EXISTS(SELECT 1 FROM dbo.NotaFiscal) OR EXISTS(SELECT 1 FROM dbo.NotaFiscalItem)
    THROW 52202,'NFs existentes. Nao duplicar nem sobrescrever.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Expedicao WHERE StatusExpedicao='EXPEDIDO')
    THROW 52203,'Execute e valide o 21 R3 primeiro.',1;
 IF EXISTS(SELECT 1 FROM dbo.Venda) OR EXISTS(SELECT 1 FROM dbo.TituloReceber)
    THROW 52204,'Venda/financeiro ja carregados: revisar sequencia.',1;
 IF COL_LENGTH('dbo.NotaFiscalItem','ExpedicaoID') IS NULL ALTER TABLE dbo.NotaFiscalItem ADD ExpedicaoID BIGINT NULL;
 IF OBJECT_ID('dbo.FK_NotaFiscalItem_Expedicao_Origem','F') IS NULL
    EXEC(N'ALTER TABLE dbo.NotaFiscalItem WITH CHECK ADD CONSTRAINT FK_NotaFiscalItem_Expedicao_Origem FOREIGN KEY(ExpedicaoID) REFERENCES dbo.Expedicao(ExpedicaoID);');
 IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.NotaFiscalItem') AND name='UX_NotaFiscalItem_Expedicao')
    EXEC(N'CREATE UNIQUE INDEX UX_NotaFiscalItem_Expedicao ON dbo.NotaFiscalItem(ExpedicaoID) WHERE ExpedicaoID IS NOT NULL;');
 IF OBJECT_ID('tempdb..#E22') IS NOT NULL DROP TABLE #E22;
 IF OBJECT_ID('tempdb..#H22') IS NOT NULL DROP TABLE #H22;
 IF OBJECT_ID('tempdb..#I22') IS NOT NULL DROP TABLE #I22;
 IF OBJECT_ID('tempdb..#A22') IS NOT NULL DROP TABLE #A22;
 IF OBJECT_ID('tempdb..#F22') IS NOT NULL DROP TABLE #F22;
 RAISERROR('22 | 1/6 - Snapshot dos eventos efetivamente expedidos.',10,1) WITH NOWAIT;
 -- NumeroLote foi acrescentado pelo 21: verificar antes da compilacao dinamica.
 IF COL_LENGTH('dbo.Expedicao','NumeroLote') IS NULL THROW 52205,'NumeroLote ausente: revisar 21.',1;
 CREATE TABLE #E22(
   ExpedicaoID BIGINT NOT NULL PRIMARY KEY,PedidoID INT NOT NULL,PedidoItemID BIGINT NOT NULL,
   ProdutoID INT NOT NULL,ClienteID INT NOT NULL,FilialID INT NOT NULL,
   NumeroLote SMALLINT NOT NULL,DataEmissao DATE NOT NULL,Quantidade DECIMAL(18,3) NOT NULL,
   QuantidadePedida DECIMAL(18,3) NOT NULL,PrecoUnitario DECIMAL(18,4) NOT NULL,
   DescontoPedido DECIMAL(18,2) NOT NULL
 );
 EXEC sys.sp_executesql N'
 INSERT #E22
 SELECT e.ExpedicaoID,p.PedidoID,i.PedidoItemID,i.ProdutoID,p.ClienteID,p.FilialID,
   e.NumeroLote,e.DataExpedicao,e.QuantidadeExpedida,i.Quantidade,i.PrecoUnitario,i.Desconto
 FROM dbo.Expedicao e JOIN dbo.PedidoItem i ON i.PedidoItemID=e.PedidoItemID
 JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID WHERE e.StatusExpedicao=''EXPEDIDO'' OPTION(RECOMPILE);';
 IF (SELECT COUNT_BIG(*) FROM #E22)<>(SELECT COUNT_BIG(*) FROM dbo.Expedicao WHERE StatusExpedicao='EXPEDIDO')
    THROW 52206,'Snapshot incompleto.',1;
 CREATE INDEX IX_E22_Item ON #E22(PedidoItemID,DataEmissao,ExpedicaoID);
 SELECT @Bad=COUNT_BIG(*) FROM #E22 e JOIN dbo.Pedido p ON p.PedidoID=e.PedidoID
 JOIN dbo.Produto pr ON pr.ProdutoID=e.ProdutoID
 WHERE p.PedidoTipo<>'FILHO' OR e.Quantidade<=0 OR e.DataEmissao<p.DataPedido OR e.DataEmissao>@Df
   OR e.DataEmissao<pr.DataCadastro OR e.DataEmissao>=pr.DataDescontinuacao OPTION(RECOMPILE);
 IF @Bad>0 THROW 52207,'Evento com data/quantidade incompativel.',1;
 -- Relacionar cada evento a exatamente uma saida fisica.
 SELECT @Bad=COUNT_BIG(*) FROM(
 SELECT e.ExpedicaoID,e.Quantidade,e.ProdutoID,e.FilialID,e.DataEmissao,
   COUNT(m.EstoqueMovimentacaoID) AS N,SUM(m.Quantidade) AS Q,
   MIN(m.ProdutoID) AS ProdutoMov,MIN(m.FilialID) AS FilialMov,MIN(m.DataMovimentacao) AS DataMov
 FROM #E22 e LEFT JOIN dbo.EstoqueMovimentacao m ON m.DocumentoOrigemTipo='EXPEDICAO' AND m.DocumentoOrigemID=e.ExpedicaoID
 GROUP BY e.ExpedicaoID,e.Quantidade,e.ProdutoID,e.FilialID,e.DataEmissao) x
 WHERE N<>1 OR Q<>-Quantidade OR ProdutoMov<>ProdutoID OR FilialMov<>FilialID OR DataMov<>DataEmissao OPTION(RECOMPILE);
 IF @Bad>0 THROW 52208,'Evento expedido sem saida fisica reconciliada.',1;
 RAISERROR('22 | 2/6 - Agrupando documentos e rateando descontos.',10,1) WITH NOWAIT;
 SELECT PedidoItemID,SUM(Quantidade) AS QtdExpedida,MAX(QuantidadePedida) AS QtdPedida
 INTO #A22 FROM #E22 GROUP BY PedidoItemID;
 CREATE UNIQUE CLUSTERED INDEX CX_A22 ON #A22(PedidoItemID);
 IF EXISTS(SELECT 1 FROM #A22 WHERE QtdExpedida>QtdPedida) THROW 52209,'Expedido acima do pedido.',1;
 ;WITH grupos AS(SELECT DISTINCT PedidoID,ClienteID,FilialID,NumeroLote,DataEmissao FROM #E22)
 SELECT ROW_NUMBER() OVER(ORDER BY DataEmissao,FilialID,PedidoID,NumeroLote) AS N,* INTO #H22 FROM grupos;
 CREATE UNIQUE CLUSTERED INDEX CX_H22 ON #H22(PedidoID,NumeroLote,DataEmissao);
 CREATE UNIQUE INDEX UX_H22_N ON #H22(N);
 ;WITH base AS(
 SELECT e.*,h.N,
   ROW_NUMBER() OVER(PARTITION BY e.PedidoItemID ORDER BY e.DataEmissao,e.ExpedicaoID) AS RN,
   COUNT(*) OVER(PARTITION BY e.PedidoItemID) AS NLotes,
   CAST(ROUND(e.DescontoPedido*a.QtdExpedida/e.QuantidadePedida,2) AS DECIMAL(18,2)) AS DescontoAlvo,
   CAST(ROUND(e.DescontoPedido*e.Quantidade/e.QuantidadePedida,2) AS DECIMAL(18,2)) AS DescontoBase
 FROM #E22 e JOIN #A22 a ON a.PedidoItemID=e.PedidoItemID
 JOIN #H22 h ON h.PedidoID=e.PedidoID AND h.NumeroLote=e.NumeroLote AND h.DataEmissao=e.DataEmissao
 ),rateio AS(
 SELECT *,SUM(DescontoBase) OVER(PARTITION BY PedidoItemID ORDER BY DataEmissao,ExpedicaoID
   ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS DescontosAnteriores FROM base
 )
 SELECT N,ExpedicaoID,PedidoItemID,ProdutoID,Quantidade,PrecoUnitario,
   CAST(CASE WHEN RN=NLotes THEN DescontoAlvo-ISNULL(DescontosAnteriores,0) ELSE DescontoBase END AS DECIMAL(18,2)) AS Desconto,
   CAST(ROUND(Quantidade*PrecoUnitario,2) AS DECIMAL(18,2)) AS Bruto
 INTO #I22 FROM rateio OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_I22 ON #I22(ExpedicaoID);
 CREATE INDEX IX_I22_N ON #I22(N);
 IF EXISTS(SELECT 1 FROM #I22 WHERE Desconto<0 OR Desconto>Bruto) THROW 52210,'Desconto rateado invalido.',1;
 IF EXISTS(SELECT 1 FROM #I22 GROUP BY N,PedidoItemID HAVING COUNT(*)>1)
    THROW 52211,'Mesmo item repetido no documento: revisar agrupamento.',1;
 SELECT N,SUM(Bruto) AS Produtos,SUM(Desconto) AS Desconto,
    CAST(ROUND(SUM(Bruto-Desconto)*0.08,2) AS DECIMAL(18,2)) AS Impostos,
    SUM(Bruto-Desconto) AS Total INTO #F22 FROM #I22 GROUP BY N;
 CREATE UNIQUE CLUSTERED INDEX CX_F22 ON #F22(N);
 SELECT @QtdNF=COUNT_BIG(*) FROM #H22;
 SELECT @QtdItens=COUNT_BIG(*) FROM #I22;
 SELECT @EstoqueAntes=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao;
 RAISERROR('22 | 3/6 - Inserindo cabecalhos em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM dbo.NotaFiscal) THROW 52212,'Outra carga inseriu NFs durante preparacao.',1;
 INSERT dbo.NotaFiscal(NumeroNF,Serie,ChaveNFe,DataEmissao,DataSaida,PedidoID,ClienteID,FilialID,StatusNF,
    ValorProdutos,ValorDesconto,ValorFrete,ValorImpostos,ValorTotal)
 SELECT CONVERT(INT,h.N),900,'00'+RIGHT(REPLICATE('0',42)+CONVERT(VARCHAR(20),h.N),42),h.DataEmissao,h.DataEmissao,
    h.PedidoID,h.ClienteID,h.FilialID,'AUTORIZADA',f.Produtos,f.Desconto,0,f.Impostos,f.Total
 FROM #H22 h JOIN #F22 f ON f.N=h.N OPTION(RECOMPILE);
 RAISERROR('22 | 4/6 - Inserindo itens com origem na expedicao.',10,1) WITH NOWAIT;
 EXEC sys.sp_executesql N'
 INSERT dbo.NotaFiscalItem(NotaFiscalID,PedidoItemID,ProdutoID,Quantidade,ValorUnitario,ValorDesconto,ValorTotal,ExpedicaoID)
 SELECT nf.NotaFiscalID,i.PedidoItemID,i.ProdutoID,i.Quantidade,i.PrecoUnitario,i.Desconto,i.Bruto-i.Desconto,i.ExpedicaoID
 FROM #I22 i JOIN dbo.NotaFiscal nf ON nf.NumeroNF=i.N AND nf.Serie=900 OPTION(RECOMPILE);';
 RAISERROR('22 | 5/6 - Reconciliando documentos, quantidades e estoque preservado.',10,1) WITH NOWAIT;
 IF (SELECT COUNT_BIG(*) FROM dbo.NotaFiscal)<>@QtdNF OR (SELECT COUNT_BIG(*) FROM dbo.NotaFiscalItem)<>@QtdItens
    THROW 52213,'Contagem fiscal divergente.',1;
 SELECT @Bad=COUNT_BIG(*) FROM dbo.NotaFiscal nf JOIN(
    SELECT NotaFiscalID,SUM(ValorTotal) AS Total,SUM(ValorDesconto) AS Desconto FROM dbo.NotaFiscalItem GROUP BY NotaFiscalID) a
 ON a.NotaFiscalID=nf.NotaFiscalID WHERE nf.ValorTotal<>a.Total OR nf.ValorDesconto<>a.Desconto OPTION(RECOMPILE);
 IF @Bad>0 THROW 52214,'Cabecalho fiscal divergente dos itens.',1;
 -- Checagem de origem em escopo inferior (coluna criada nesta execucao).
 EXEC sys.sp_executesql N'
 SELECT @B=COUNT_BIG(*) FROM #E22 e LEFT JOIN dbo.NotaFiscalItem i ON i.ExpedicaoID=e.ExpedicaoID
 LEFT JOIN dbo.NotaFiscal nf ON nf.NotaFiscalID=i.NotaFiscalID
 WHERE i.NotaFiscalItemID IS NULL OR i.Quantidade<>e.Quantidade OR i.PedidoItemID<>e.PedidoItemID
   OR i.ProdutoID<>e.ProdutoID OR nf.PedidoID<>e.PedidoID OR nf.ClienteID<>e.ClienteID
   OR nf.FilialID<>e.FilialID OR nf.DataEmissao<>e.DataEmissao OPTION(RECOMPILE);',N'@B BIGINT OUTPUT',@B=@Bad OUTPUT;
 IF @Bad>0 THROW 52215,'Item fiscal sem origem reconciliada.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@EstoqueAntes
    THROW 52216,'Estoque foi alterado durante emissao. Revisar concorrencia/triggers.',1;
 -- Nesta revisao faturamento operacional = NF autorizada; venda comercial sera carga posterior.
 ;WITH f AS(SELECT i.PedidoItemID,SUM(i.Quantidade) AS Quantidade FROM dbo.NotaFiscalItem i
    JOIN dbo.NotaFiscal n ON n.NotaFiscalID=i.NotaFiscalID WHERE n.StatusNF='AUTORIZADA' GROUP BY i.PedidoItemID)
 UPDATE i SET StatusItem=CASE WHEN f.Quantidade=i.Quantidade THEN 'FATURADO' ELSE 'PARCIAL' END,DataAtualizacao=@Inicio
 FROM dbo.PedidoItem i JOIN f ON f.PedidoItemID=i.PedidoItemID;
 ;WITH a AS(
 SELECT PedidoID,COUNT(*) AS N,SUM(CASE WHEN StatusItem='FATURADO' THEN 1 ELSE 0 END) AS NFaturados,
    SUM(CASE WHEN StatusItem IN ('FATURADO','PARCIAL') THEN 1 ELSE 0 END) AS NComNF
 FROM dbo.PedidoItem GROUP BY PedidoID)
 UPDATE p SET StatusPedido=CASE WHEN a.NFaturados=a.N THEN 'FATURADO' WHEN a.NComNF>0 THEN 'PARCIALMENTE_FATURADO'
    ELSE p.StatusPedido END,DataAtualizacao=@Inicio FROM dbo.Pedido p JOIN a ON a.PedidoID=p.PedidoID;
 -- Pai continua DIVIDIDO: representa composicao; situacao consolidada pode ser derivada dos filhos.
 COMMIT;
 SET @Linhas=@QtdNF+@QtdItens;
 EXEC audit.usp_RegistrarExecucao '22_Insert_Invoices.sql','NF sintetica autorizada e itens',@Inicio,'OK',@Linhas,NULL;
 RAISERROR('22 | 6/6 - COMMIT concluido; nenhuma nova saida de estoque.',10,1) WITH NOWAIT;
 SELECT @QtdNF AS NotasFiscais,@QtdItens AS ItensNF,@EstoqueAntes AS MovimentosEstoqueAntes,
    (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao) AS MovimentosEstoqueDepois;
 DROP TABLE #E22; DROP TABLE #H22; DROP TABLE #I22; DROP TABLE #A22; DROP TABLE #F22;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#E22') IS NOT NULL DROP TABLE #E22;
 IF OBJECT_ID('tempdb..#H22') IS NOT NULL DROP TABLE #H22;
 IF OBJECT_ID('tempdb..#I22') IS NOT NULL DROP TABLE #I22;
 IF OBJECT_ID('tempdb..#A22') IS NOT NULL DROP TABLE #A22;
 IF OBJECT_ID('tempdb..#F22') IS NOT NULL DROP TABLE #F22;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '22_Insert_Invoices.sql','NF sintetica autorizada e itens',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT StatusNF,COUNT_BIG(*) AS NotasFiscais,SUM(ValorProdutos) AS Produtos,SUM(ValorDesconto) AS Desconto,
 SUM(ValorImpostos) AS ImpostosIncluidos,SUM(ValorTotal) AS TotalFiscal FROM dbo.NotaFiscal GROUP BY StatusNF;
SELECT StatusPedido,COUNT_BIG(*) AS PedidosFilhos FROM dbo.Pedido WHERE PedidoTipo='FILHO' GROUP BY StatusPedido;
SELECT 'Quantidade faturada acima da expedida' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM(
 SELECT i.PedidoItemID,SUM(i.Quantidade) AS Faturado FROM dbo.NotaFiscalItem i GROUP BY i.PedidoItemID) f
JOIN(SELECT PedidoItemID,SUM(QuantidadeExpedida) AS Expedido FROM dbo.Expedicao WHERE StatusExpedicao='EXPEDIDO' GROUP BY PedidoItemID) e
ON e.PedidoItemID=f.PedidoItemID WHERE f.Faturado>e.Expedido
UNION ALL SELECT 'NF anterior ao pedido',COUNT_BIG(*) FROM dbo.NotaFiscal n JOIN dbo.Pedido p ON p.PedidoID=n.PedidoID WHERE n.DataEmissao<p.DataPedido
UNION ALL SELECT 'NF com valor acima do pedido filho',COUNT_BIG(*) FROM(
 SELECT PedidoID,SUM(ValorTotal) AS Valor FROM dbo.NotaFiscal GROUP BY PedidoID) n
JOIN dbo.Pedido p ON p.PedidoID=n.PedidoID WHERE n.Valor>p.ValorPedido+0.01;
GO
-- Notas sobre etapas futuras:
-- Venda/financeiro deverao aceitar cumprimento de pedidos anteriores a inativacao do cliente
-- como regra explicita, ou criar cenario de bloqueio/estorno separado; nao alterar as datas.
-- Produto descontinuado nao recebe emissao apos o encerramento (validado acima).
-- MotivoCancelamento/fiscal/tributacao reais nao sao implementados por esta simulacao.

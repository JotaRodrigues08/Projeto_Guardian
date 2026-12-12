-- GUARDIAN | 21_Insert_Dispatch.sql | REVISAO 3 COMPLETA
-- Remove HASH JOIN forcado (8622); conserva temporarias indexadas/pre-agregacao.
-- Pre-requisito: tentativa anterior encerrada e transacao desfeita na MESMA conexao.
-- Sem limpeza automatica. Entradas do 20 preservadas. Executar isoladamente.
-- Lotes por item; saida somente para EXPEDIDO. Sem baixa duplicada na NF/venda.
-- Custo historico na data do pedido = referencia estimada, nao FIFO/custo medio contabil.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0,@Bad BIGINT=0,
 @NLotes BIGINT=0,@NExp BIGINT=0,@NSaidas BIGINT=0;
-- Fora do TRY para nao desfazer transacao do usuario sem autorizacao.
IF @@TRANCOUNT<>0 THROW 52100,'Transacao preexistente: use recuperacao da tentativa anterior na mesma conexao antes deste script.',1;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),@Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Seed IS NULL OR @Df IS NULL THROW 52101,'Parametros invalidos.',1;
 IF EXISTS(SELECT 1 FROM dbo.Expedicao) OR EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao WHERE TipoMovimentacao='SAIDA')
    THROW 52102,'Expedicoes/saidas existentes. Nao duplicar nem excluir automaticamente.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao WHERE DocumentoOrigemTipo='COMPRA_ITEM')
    THROW 52103,'Entradas do 20 ausentes.',1;
 IF EXISTS(SELECT 1 FROM dbo.NotaFiscal) OR EXISTS(SELECT 1 FROM dbo.Venda)
    THROW 52104,'Execute antes das cargas de NF/venda.',1;
 IF COL_LENGTH('dbo.Expedicao','NumeroLote') IS NULL ALTER TABLE dbo.Expedicao ADD NumeroLote SMALLINT NULL;
 IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.Expedicao') AND name='UX_Expedicao_Item_Lote')
    EXEC(N'CREATE UNIQUE INDEX UX_Expedicao_Item_Lote ON dbo.Expedicao(PedidoItemID,NumeroLote) WHERE NumeroLote IS NOT NULL;');
 IF OBJECT_ID('tempdb..#B21') IS NOT NULL DROP TABLE #B21;
 IF OBJECT_ID('tempdb..#S21') IS NOT NULL DROP TABLE #S21;
 IF OBJECT_ID('tempdb..#A21') IS NOT NULL DROP TABLE #A21;
 IF OBJECT_ID('tempdb..#Mapa21') IS NOT NULL DROP TABLE #Mapa21;
 IF OBJECT_ID('tempdb..#Saldo21') IS NOT NULL DROP TABLE #Saldo21;
 RAISERROR('21 R3 | 1/7 - Snapshot dos itens e custo historico.',10,1) WITH NOWAIT;
 SELECT p.PedidoID,i.PedidoItemID,p.FilialID,i.DepositoID,i.ProdutoID,p.DataPedido,
    pr.DataDescontinuacao,i.Quantidade,h.CustoMedio,
    CONVERT(BIGINT,SUBSTRING(p.PedidoCodigo,4,6))*10+TRY_CONVERT(INT,RIGHT(p.PedidoCodigo,1)) AS ChavePedido,
    CONVERT(BIGINT,SUBSTRING(pr.ProdutoCodigo,4,6)) AS ChaveProduto,
    CONVERT(BIGINT,SUBSTRING(p.PedidoCodigo,4,6))*100+TRY_CONVERT(INT,RIGHT(p.PedidoCodigo,1))*10 AS ChavePrazo
 INTO #B21 FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID
 JOIN dbo.Produto pr ON pr.ProdutoID=i.ProdutoID
 JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=i.ProdutoID AND h.DataInicio<=p.DataPedido
   AND (h.DataFim IS NULL OR h.DataFim>=p.DataPedido)
 WHERE p.PedidoTipo='FILHO' AND p.StatusPedido NOT IN ('CANCELADO','BLOQUEADO') AND i.StatusItem NOT IN ('CANCELADO','BLOQUEADO')
 OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_B21 ON #B21(PedidoItemID);
 DECLARE @Elegiveis BIGINT;
 SELECT @Elegiveis=COUNT_BIG(*) FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID
 WHERE p.PedidoTipo='FILHO' AND p.StatusPedido NOT IN ('CANCELADO','BLOQUEADO') AND i.StatusItem NOT IN ('CANCELADO','BLOQUEADO');
 IF @Elegiveis=0 OR @Elegiveis<>(SELECT COUNT_BIG(*) FROM #B21) THROW 52105,'Snapshot/custo historico incompleto.',1;
 IF EXISTS(SELECT 1 FROM #B21 WHERE Quantidade<=0 OR Quantidade<>FLOOR(Quantidade)
    OR ChavePedido IS NULL OR ChaveProduto IS NULL OR ChavePrazo IS NULL OR DataPedido>@Df)
    THROW 52106,'Quantidade/codigo/data incompativel com a simulacao.',1;
 RAISERROR('21 R3 | 2/7 - Gerando e indexando lotes.',10,1) WITH NOWAIT;
 ;WITH b AS(
 SELECT i.*,k.K AS NumeroLote,
    CASE WHEN i.Quantidade>=2 THEN CASE WHEN k.K=1 THEN CEILING(i.Quantidade/2) ELSE FLOOR(i.Quantidade/2) END
         WHEN k.K=1 THEN i.Quantidade ELSE 0 END AS QtdLote,
    sit.U AS USituacao,espera.U AS UEspera,
    DATEADD(DAY,CONVERT(INT,FLOOR(atraso.U*4)),i.DataPedido) AS DataProposta
 FROM #B21 i CROSS JOIN(VALUES(1),(2)) k(K)
 CROSS APPLY stg.fn_U(@Seed,'exp_situacao',i.ChavePedido) sit
 CROSS APPLY stg.fn_U(@Seed,'exp_espera',i.ChaveProduto*10+k.K) espera
 CROSS APPLY stg.fn_U(@Seed,'exp_prazo',i.ChavePrazo+k.K) atraso
 ),sit AS(
 SELECT *,CAST(CASE WHEN USituacao<0.02 THEN 'CANCELADO' WHEN USituacao<0.05 THEN 'AGUARDANDO'
   WHEN USituacao<0.08 THEN 'SEPARANDO' WHEN USituacao<0.12 THEN 'SEPARADO'
   WHEN USituacao<0.20 AND NumeroLote=2 AND UEspera<0.6 THEN 'SEPARADO' ELSE 'EXPEDIDO' END AS VARCHAR(15))
   COLLATE DATABASE_DEFAULT AS Estado,
   CASE WHEN DataProposta>@Df THEN @Df ELSE DataProposta END AS DataCorte
 FROM b WHERE QtdLote>0
 )
 SELECT PedidoID,PedidoItemID,FilialID,DepositoID,ProdutoID,NumeroLote,QtdLote,CustoMedio,Estado,
    CASE WHEN Estado IN ('AGUARDANDO','CANCELADO') THEN CAST(NULL AS DATE) ELSE DataPedido END AS DataSeparacao,
    CASE WHEN Estado='EXPEDIDO' THEN CASE WHEN DataDescontinuacao IS NOT NULL AND DataCorte>=DataDescontinuacao
      THEN DATEADD(DAY,-1,DataDescontinuacao) ELSE DataCorte END ELSE CAST(NULL AS DATE) END AS DataExpedicao,
    CAST(CASE WHEN Estado IN ('AGUARDANDO','CANCELADO') THEN 0 WHEN Estado='SEPARANDO' THEN FLOOR(QtdLote/2) ELSE QtdLote END AS DECIMAL(18,3)) AS QuantidadeSeparada,
    CAST(CASE WHEN Estado='EXPEDIDO' THEN QtdLote ELSE 0 END AS DECIMAL(18,3)) AS QuantidadeExpedida
 INTO #S21 FROM sit OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_S21 ON #S21(PedidoItemID,NumeroLote);
 RAISERROR('21 R3 | 3/7 - Validando quantidades pre-agregadas.',10,1) WITH NOWAIT;
 SELECT PedidoItemID,SUM(QtdLote) AS QtdLotes,SUM(QuantidadeExpedida) AS QtdExpedida
 INTO #A21 FROM #S21 GROUP BY PedidoItemID OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_A21 ON #A21(PedidoItemID);
 SELECT @Bad=COUNT_BIG(*) FROM #B21 b LEFT JOIN #A21 a ON a.PedidoItemID=b.PedidoItemID
 WHERE a.PedidoItemID IS NULL OR a.QtdLotes<>b.Quantidade OR a.QtdExpedida>b.Quantidade OPTION(RECOMPILE);
 IF @Bad>0 THROW 52107,'Quantidade de lotes inconsistente.',1;
 SELECT @Bad=COUNT_BIG(*) FROM #S21 s JOIN #B21 b ON b.PedidoItemID=s.PedidoItemID
 LEFT JOIN dbo.Deposito d ON d.DepositoID=s.DepositoID
 WHERE d.DepositoID IS NULL OR d.FilialID<>s.FilialID OR s.DataExpedicao<b.DataPedido
    OR s.DataExpedicao>@Df OR s.QuantidadeExpedida>s.QuantidadeSeparada OPTION(RECOMPILE);
 IF @Bad>0 THROW 52108,'Data/deposito/quantidade invalidos.',1;
 SELECT @NLotes=COUNT_BIG(*) FROM #S21;
 SELECT @NExp=COUNT_BIG(*) FROM #S21 WHERE Estado='EXPEDIDO';
 CREATE TABLE #Mapa21(
    ExpedicaoID BIGINT NOT NULL PRIMARY KEY,PedidoItemID BIGINT NOT NULL,NumeroLote SMALLINT NOT NULL,
    DataExpedicao DATE NULL,FilialID INT NOT NULL,DepositoID INT NOT NULL,
    QuantidadeExpedida DECIMAL(18,3) NOT NULL,StatusExpedicao VARCHAR(15) COLLATE DATABASE_DEFAULT NOT NULL
 );
 CREATE UNIQUE INDEX UX_Mapa21 ON #Mapa21(PedidoItemID,NumeroLote);
 RAISERROR('21 R3 | 4/7 - Inserindo expedicoes em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM dbo.Expedicao) OR EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao WHERE TipoMovimentacao='SAIDA')
    THROW 52109,'Outra carga alterou dados. Execute isoladamente.',1;
 -- Execucao em escopo inferior permite capturar erros de compilacao do INSERT no CATCH externo.
 EXEC sys.sp_executesql N'
 INSERT dbo.Expedicao(PedidoID,PedidoItemID,FilialID,DepositoID,DataSeparacao,DataExpedicao,
   QuantidadeSeparada,QuantidadeExpedida,StatusExpedicao,NumeroLote)
 OUTPUT inserted.ExpedicaoID,inserted.PedidoItemID,inserted.NumeroLote,inserted.DataExpedicao,
   inserted.FilialID,inserted.DepositoID,inserted.QuantidadeExpedida,inserted.StatusExpedicao
 INTO #Mapa21(ExpedicaoID,PedidoItemID,NumeroLote,DataExpedicao,FilialID,DepositoID,QuantidadeExpedida,StatusExpedicao)
 SELECT PedidoID,PedidoItemID,FilialID,DepositoID,DataSeparacao,DataExpedicao,
   QuantidadeSeparada,QuantidadeExpedida,Estado,NumeroLote FROM #S21 OPTION(RECOMPILE);';
 IF (SELECT COUNT_BIG(*) FROM #Mapa21)<>@NLotes THROW 52110,'Contagem de expedicoes divergente.',1;
 RAISERROR('21 R3 | 5/7 - Inserindo saidas SEM algoritmo de JOIN forcado.',10,1) WITH NOWAIT;
 EXEC sys.sp_executesql N'
 INSERT dbo.EstoqueMovimentacao(DataMovimentacao,FilialID,DepositoID,ProdutoID,TipoMovimentacao,
   DocumentoOrigemTipo,DocumentoOrigemID,TransferenciaGrupoID,Quantidade,CustoUnitario)
 SELECT e.DataExpedicao,e.FilialID,e.DepositoID,s.ProdutoID,''SAIDA'',''EXPEDICAO'',e.ExpedicaoID,NULL,
   -e.QuantidadeExpedida,s.CustoMedio FROM #Mapa21 e JOIN #S21 s
   ON s.PedidoItemID=e.PedidoItemID AND s.NumeroLote=e.NumeroLote
 WHERE e.StatusExpedicao=''EXPEDIDO'' OPTION(RECOMPILE);
 SET @Inseridas=@@ROWCOUNT;',N'@Inseridas BIGINT OUTPUT',@Inseridas=@NSaidas OUTPUT;
 IF @NSaidas<>@NExp THROW 52111,'Contagem de saidas divergente.',1;
 SELECT @Bad=COUNT_BIG(*) FROM #Mapa21 e LEFT JOIN dbo.EstoqueMovimentacao m
   ON m.DocumentoOrigemTipo='EXPEDICAO' AND m.DocumentoOrigemID=e.ExpedicaoID
 WHERE (e.StatusExpedicao='EXPEDIDO' AND (m.EstoqueMovimentacaoID IS NULL OR m.Quantidade<>-e.QuantidadeExpedida
   OR m.DataMovimentacao<>e.DataExpedicao OR m.DepositoID<>e.DepositoID OR m.FilialID<>e.FilialID))
   OR (e.StatusExpedicao<>'EXPEDIDO' AND m.EstoqueMovimentacaoID IS NOT NULL) OPTION(RECOMPILE);
 IF @Bad>0 THROW 52112,'Saida nao reconciliada com expedicao.',1;
 RAISERROR('21 R3 | 6/7 - Validando saldo historico.',10,1) WITH NOWAIT;
 ;WITH d AS(
 SELECT ProdutoID,FilialID,DepositoID,DataMovimentacao,
   CASE WHEN Quantidade>0 THEN 0 ELSE 1 END AS OrdemDia,SUM(Quantidade) AS Delta
 FROM dbo.EstoqueMovimentacao GROUP BY ProdutoID,FilialID,DepositoID,DataMovimentacao,
   CASE WHEN Quantidade>0 THEN 0 ELSE 1 END
 )
 SELECT *,SUM(Delta) OVER(PARTITION BY ProdutoID,FilialID,DepositoID ORDER BY DataMovimentacao,OrdemDia
   ROWS UNBOUNDED PRECEDING) AS Saldo INTO #Saldo21 FROM d OPTION(RECOMPILE);
 IF EXISTS(SELECT 1 FROM #Saldo21 WHERE Saldo<0) THROW 52113,'Saldo historico negativo; rollback sem ajustes artificiais.',1;
 COMMIT;
 SET @Linhas=@NLotes+@NSaidas;
 EXEC audit.usp_RegistrarExecucao '21_Insert_Dispatch.sql','R3 - Expedicoes e saidas',@Inicio,'OK',@Linhas,NULL;
 RAISERROR('21 R3 | 7/7 - COMMIT concluido.',10,1) WITH NOWAIT;
 SELECT @NLotes AS LotesGerados,@NExp AS LotesExpedidos,@NSaidas AS SaidasFisicas;
 SELECT 'Saldo historico negativo' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM #Saldo21 WHERE Saldo<0;
 DROP TABLE #B21; DROP TABLE #S21; DROP TABLE #A21; DROP TABLE #Mapa21; DROP TABLE #Saldo21;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#B21') IS NOT NULL DROP TABLE #B21;
 IF OBJECT_ID('tempdb..#S21') IS NOT NULL DROP TABLE #S21;
 IF OBJECT_ID('tempdb..#A21') IS NOT NULL DROP TABLE #A21;
 IF OBJECT_ID('tempdb..#Mapa21') IS NOT NULL DROP TABLE #Mapa21;
 IF OBJECT_ID('tempdb..#Saldo21') IS NOT NULL DROP TABLE #Saldo21;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '21_Insert_Dispatch.sql','R3 - Expedicoes e saidas',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT StatusExpedicao,COUNT_BIG(*) AS Lotes,SUM(QuantidadeSeparada) AS QuantidadeSeparada,
 SUM(QuantidadeExpedida) AS QuantidadeExpedida FROM dbo.Expedicao GROUP BY StatusExpedicao;
SELECT TipoMovimentacao,COUNT_BIG(*) AS Movimentacoes,SUM(Quantidade) AS Quantidade
FROM dbo.EstoqueMovimentacao GROUP BY TipoMovimentacao;
SELECT 'Saldo atual negativo' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM mart.vw_EstoqueAtual WHERE SaldoQuantidade<0
UNION ALL SELECT 'Item expedido acima do pedido',COUNT_BIG(*) FROM(
 SELECT i.PedidoItemID FROM dbo.PedidoItem i JOIN dbo.Expedicao e ON e.PedidoItemID=i.PedidoItemID
 GROUP BY i.PedidoItemID,i.Quantidade HAVING SUM(e.QuantidadeExpedida)>i.Quantidade) x
UNION ALL SELECT 'Saida duplicada por expedicao',COUNT_BIG(*) FROM(
 SELECT DocumentoOrigemID FROM dbo.EstoqueMovimentacao WHERE DocumentoOrigemTipo='EXPEDICAO'
 GROUP BY DocumentoOrigemID HAVING COUNT(*)>1) x;
GO
-- DataMovimentacao DATE: recebimentos precedem saidas no mesmo dia.
-- DataExpedicao = pedido +0..3 dias, limitada ao corte/descontinuacao.
-- Execucao de pedidos preexistentes apos inativacao do cliente e permitida neste cenario.
-- Status de faturamento do pedido/item NAO sao atualizados como FATURADO pela expedicao.
-- Backlog sintetico pendente nao gera reserva. Nenhum novo estoque e criado pela NF/venda.

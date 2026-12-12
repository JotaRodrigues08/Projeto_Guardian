-- 28B_Insert_Deliveries.sql | GuardianEPI | Revisao 1
-- Esquema confirmado pelo JSON completo do 28A R2.
-- Granularidade: UMA entrega por NotaFiscal AUTORIZADA, nao por pedido ou item.
-- Completa = flag SINTETICA referente ao conteudo da NF; NAO prova pedido integral.
-- Nao ha quantidades recebidas por item; nao criar taxas OTIF de pedido com esta flag.
-- Regras sinteticas: prazo 2..10 dias corridos apos emissao; atraso de transporte
-- em 18% dos planos, 1..10 dias adicionais; completude 97,5% dos recebimentos.
-- Transportadora sorteada uniformemente entre ativas; sem alegar SLA/rota real.
-- Expedicao consolidada = maior entre emissao, saida NF e expedicoes vinculadas.
-- Data fisica apos corte nao e gravada. Data prevista pode ultrapassar o corte.
-- Nao modifica pedidos, expedicoes, NFs, estoque, financeiro ou perdas.
-- Fonte fiscal sem vinculo de expedicao, data ou quantidade consistente => bloqueio.
-- Status ENTREGUE inclui entregas tardias e flag Completa=0 (recebimento incompleto).
-- ATRASADO representa entrega AINDA NAO REALIZADA com previsao vencida.
-- CONSULTA HISTORICA: usar datas, nunca status atual para datas passadas.
-- Transacao + log; reexecucao bloqueada se Entrega nao estiver vazia.
-- Execute isoladamente. Locks sao mantidos ate COMMIT.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
IF @@TRANCOUNT<>0 THROW 52800,'Execute fora de transacao preexistente.',1;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
 @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA')),
 @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
 @N BIGINT=0,@NF BIGINT,@NI BIGINT,@EX BIGINT,@PE BIGINT,@MO BIGINT,@RE BIGINT,@HI BIGINT,@PL BIGINT,
 @Saldo DECIMAL(38,2),@Pago DECIMAL(38,2),@Perdas DECIMAL(38,2),@NT INT,@Lock BIGINT;
BEGIN TRY
 IF @Fim IS NULL OR @Ref IS NULL OR @Ref>@Fim OR @Seed IS NULL
 THROW 52801,'Seed/corte/referencia invalidos.',1;
 RAISERROR('28B | 1/6 - Verificando dependencias e bloqueando carga.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Entrega WITH(TABLOCKX,HOLDLOCK);
 IF @Lock<>0 THROW 52802,'Entrega nao esta vazia. Reexecucao bloqueada.',1;
 IF EXISTS(SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID('dbo.Entrega') AND is_disabled=0)
 THROW 52803,'Trigger ativo em Entrega nao contemplado pelo preflight. Revisar.',1;
 SELECT @NF=COUNT_BIG(*) FROM dbo.NotaFiscal WITH(TABLOCK,HOLDLOCK);
 SELECT @NI=COUNT_BIG(*) FROM dbo.NotaFiscalItem WITH(TABLOCK,HOLDLOCK);
 SELECT @EX=COUNT_BIG(*) FROM dbo.Expedicao WITH(TABLOCK,HOLDLOCK);
 SELECT @PE=COUNT_BIG(*) FROM dbo.Pedido WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Transportadora WITH(TABLOCK,HOLDLOCK);
 SELECT @MO=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao WITH(TABLOCK,HOLDLOCK);
 SELECT @RE=COUNT_BIG(*) FROM dbo.Recebimento WITH(TABLOCK,HOLDLOCK);
 SELECT @HI=COUNT_BIG(*) FROM dbo.TituloReceberHistorico WITH(TABLOCK,HOLDLOCK);
 SELECT @PL=COUNT_BIG(*),@Saldo=SUM(SaldoAberto),@Pago=SUM(ValorPago)
 FROM dbo.TituloReceberParcela WITH(TABLOCK,HOLDLOCK);
 SELECT @Perdas=SUM(ValorPerda) FROM dbo.TituloReceberPerda WITH(TABLOCK,HOLDLOCK);
 IF @NF=0 OR @NI=0 OR @EX=0 OR @Perdas IS NULL THROW 52804,'Cargas anteriores ausentes (incluindo 27).',1;
 SELECT TransportadoraID,ROW_NUMBER() OVER(ORDER BY TransportadoraCodigo) AS RN
 INTO #T28 FROM dbo.Transportadora WHERE Status='ATIVO' AND RegistroAtivo=1;
 SET @NT=@@ROWCOUNT;
 IF @NT=0 THROW 52805,'Nenhuma transportadora ativa.',1;
 SELECT nf.NotaFiscalID,nf.PedidoID,nf.DataEmissao,nf.DataSaida,nf.ChaveNFe
 INTO #F28 FROM dbo.NotaFiscal nf JOIN dbo.Pedido p ON p.PedidoID=nf.PedidoID
 WHERE nf.StatusNF='AUTORIZADA' AND nf.RegistroAtivo=1 AND nf.DataEmissao<=@Fim;
 CREATE UNIQUE CLUSTERED INDEX CX_F28 ON #F28(NotaFiscalID);
 IF NOT EXISTS(SELECT 1 FROM #F28) THROW 52806,'Nenhuma NF autorizada elegivel.',1;
 IF EXISTS(SELECT 1 FROM #F28 f JOIN dbo.Pedido p ON p.PedidoID=f.PedidoID
 WHERE p.DataPedido>f.DataEmissao OR p.PedidoTipo<>'FILHO' OR p.StatusPedido='CANCELADO')
 THROW 52807,'NF vinculada a pedido incompativel.',1;
 IF EXISTS(SELECT 1 FROM #F28 f WHERE NOT EXISTS(SELECT 1 FROM dbo.NotaFiscalItem i WHERE i.NotaFiscalID=f.NotaFiscalID))
 THROW 52808,'NF sem itens.',1;
 IF EXISTS(SELECT 1 FROM #F28 f JOIN dbo.NotaFiscalItem i ON i.NotaFiscalID=f.NotaFiscalID
 LEFT JOIN dbo.Expedicao e ON e.ExpedicaoID=i.ExpedicaoID
 WHERE e.ExpedicaoID IS NULL OR e.DataExpedicao IS NULL OR e.StatusExpedicao<>'EXPEDIDO'
 OR e.PedidoID<>f.PedidoID OR e.PedidoItemID<>i.PedidoItemID
 OR e.QuantidadeExpedida<>i.Quantidade OR i.Quantidade<=0)
 THROW 52809,'Itens fiscais sem expedicao compativel em data/quantidade/vinculo.',1;
 RAISERROR('28B | 2/6 - Consolidando expedicoes por NF.',10,1) WITH NOWAIT;
 ;WITH a AS(
 SELECT i.NotaFiscalID,MAX(e.DataExpedicao) AS UltimaExpedicao
 FROM dbo.NotaFiscalItem i JOIN #F28 f ON f.NotaFiscalID=i.NotaFiscalID
 JOIN dbo.Expedicao e ON e.ExpedicaoID=i.ExpedicaoID GROUP BY i.NotaFiscalID
 )
 SELECT f.*,CASE WHEN f.DataSaida IS NOT NULL AND f.DataSaida>x.ExpConsolidada
 THEN f.DataSaida ELSE x.ExpConsolidada END AS ExpedicaoPlanejada,
 CONVERT(BIGINT,SUBSTRING(HASHBYTES('SHA2_256',f.ChaveNFe),1,8)) AS Chave
 INTO #B28 FROM #F28 f JOIN a ON a.NotaFiscalID=f.NotaFiscalID
 CROSS APPLY(SELECT CASE WHEN a.UltimaExpedicao>f.DataEmissao THEN a.UltimaExpedicao ELSE f.DataEmissao END AS ExpConsolidada) x;
 CREATE UNIQUE CLUSTERED INDEX CX_B28 ON #B28(NotaFiscalID);
 RAISERROR('28B | 3/6 - Planejando prazos e ocorrencias no corte.',10,1) WITH NOWAIT;
 ;WITH u AS(
 SELECT b.*,t.TransportadoraID,p.U AS UPrazo,a.U AS UAtraso,d.U AS UDias,c.U AS UCompleta
 FROM #B28 b CROSS APPLY stg.fn_U(@Seed,'ent28_transportadora',b.Chave) tr
 JOIN #T28 t ON t.RN=1+CONVERT(INT,FLOOR(tr.U*@NT))
 CROSS APPLY stg.fn_U(@Seed,'ent28_prazo',b.Chave) p
 CROSS APPLY stg.fn_U(@Seed,'ent28_atraso',b.Chave) a
 CROSS APPLY stg.fn_U(@Seed,'ent28_dias',b.Chave) d
 CROSS APPLY stg.fn_U(@Seed,'ent28_completa',b.Chave) c
 ),datas AS(
 SELECT *,DATEADD(DAY,2+CONVERT(INT,FLOOR(UPrazo*9)),DataEmissao) AS Prevista,
 DATEADD(DAY,1+CONVERT(INT,FLOOR(UPrazo*6))+
 CASE WHEN UAtraso<0.18 THEN 1+CONVERT(INT,FLOOR(UDias*10)) ELSE 0 END,ExpedicaoPlanejada) AS RealPlanejada
 FROM u
 )
 SELECT NotaFiscalID,PedidoID,TransportadoraID,Prevista AS DataPrevistaEntrega,
 CASE WHEN ExpedicaoPlanejada<=@Fim THEN ExpedicaoPlanejada END AS DataExpedicao,
 CASE WHEN RealPlanejada<=@Fim THEN RealPlanejada END AS DataEntrega,
 CAST(CASE WHEN RealPlanejada<=@Fim THEN CASE WHEN UCompleta<0.975 THEN 1 ELSE 0 END END AS BIT) AS EntregaCompleta,
 CAST(CASE WHEN RealPlanejada<=@Fim THEN 'ENTREGUE'
 WHEN Prevista<@Fim THEN 'ATRASADO'
 WHEN ExpedicaoPlanejada>@Fim THEN 'AGUARDANDO_EXPEDICAO'
 WHEN ExpedicaoPlanejada=@Fim THEN 'EXPEDIDO' ELSE 'EM_TRANSPORTE' END AS VARCHAR(22)) AS StatusEntrega
 INTO #P28 FROM datas;
 CREATE UNIQUE CLUSTERED INDEX CX_P28 ON #P28(NotaFiscalID);
 SELECT @N=COUNT_BIG(*) FROM #P28;
 IF @N<>(SELECT COUNT_BIG(*) FROM #F28) THROW 52810,'Plano nao cobre todas as NFs elegiveis.',1;
 IF EXISTS(SELECT 1 FROM #P28 WHERE DataEntrega<DataExpedicao OR DataEntrega>@Fim OR DataExpedicao>@Fim
 OR (DataEntrega IS NOT NULL AND DataExpedicao IS NULL)
 OR (DataEntrega IS NULL AND EntregaCompleta IS NOT NULL))
 THROW 52811,'Datas ou completude fora do corte.',1;
 RAISERROR('28B | 4/6 - Inserindo entregas.',10,1) WITH NOWAIT;
 INSERT dbo.Entrega(PedidoID,NotaFiscalID,TransportadoraID,DataExpedicao,
 DataPrevistaEntrega,DataEntrega,StatusEntrega,EntregaCompleta)
 SELECT PedidoID,NotaFiscalID,TransportadoraID,DataExpedicao,
 DataPrevistaEntrega,DataEntrega,StatusEntrega,EntregaCompleta FROM #P28;
 IF @@ROWCOUNT<>@N THROW 52812,'Quantidade inserida divergente.',1;
 RAISERROR('28B | 5/6 - Validando carga e preservacao das fontes.',10,1) WITH NOWAIT;
 IF EXISTS(SELECT NotaFiscalID FROM dbo.Entrega GROUP BY NotaFiscalID HAVING COUNT_BIG(*)<>1)
 OR (SELECT COUNT_BIG(*) FROM dbo.Entrega)<>@N THROW 52813,'Granularidade de uma entrega por NF violada.',1;
 IF EXISTS(SELECT PedidoID,NotaFiscalID,TransportadoraID,DataExpedicao,DataPrevistaEntrega,DataEntrega,StatusEntrega,EntregaCompleta
 FROM dbo.Entrega EXCEPT SELECT PedidoID,NotaFiscalID,TransportadoraID,DataExpedicao,DataPrevistaEntrega,DataEntrega,StatusEntrega,EntregaCompleta FROM #P28)
 THROW 52814,'Entrega gravada diverge do plano.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.NotaFiscal)<>@NF OR (SELECT COUNT_BIG(*) FROM dbo.NotaFiscalItem)<>@NI
 OR (SELECT COUNT_BIG(*) FROM dbo.Expedicao)<>@EX OR (SELECT COUNT_BIG(*) FROM dbo.Pedido)<>@PE
 OR (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@MO OR (SELECT COUNT_BIG(*) FROM dbo.Recebimento)<>@RE
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico)<>@HI OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)<>@PL
 THROW 52815,'Contagens das fontes alteradas.',1;
 IF (SELECT SUM(SaldoAberto) FROM dbo.TituloReceberParcela)<>@Saldo
 OR (SELECT SUM(ValorPago) FROM dbo.TituloReceberParcela)<>@Pago
 OR (SELECT SUM(ValorPerda) FROM dbo.TituloReceberPerda)<>@Perdas
 THROW 52816,'Totais financeiros alterados.',1;
 EXEC audit.usp_RegistrarExecucao '28B_Insert_Deliveries.sql','Entregas por NF e indicadores',@Inicio,'OK',@N,NULL;
 COMMIT;
 RAISERROR('28B | 6/6 - COMMIT concluido.',10,1) WITH NOWAIT;
 SELECT @N AS EntregasCriadas,@MO AS MovimentosEstoquePreservados,@RE AS RecebimentosPreservados,
 @Saldo AS CarteiraPreservada,@Perdas AS PerdasPreservadas;
 SELECT StatusEntrega,COUNT_BIG(*) AS Entregas FROM dbo.Entrega GROUP BY StatusEntrega;
 -- Avaliacao por NF com previsao vencida/atingida na referencia; pendentes contam como falha.
 -- OTIF_NF = entregue ate a referencia E no prazo E flag completa=1.
 -- Nao e OTIF por pedido; nao comprova quantidades recebidas por item.
 ;WITH k AS(
 SELECT e.* FROM dbo.Entrega e JOIN dbo.NotaFiscal nf ON nf.NotaFiscalID=e.NotaFiscalID
 WHERE nf.DataEmissao<=@Ref AND e.DataPrevistaEntrega<=@Ref AND e.StatusEntrega<>'CANCELADO'
 )
 SELECT @Ref AS DataReferencia,COUNT_BIG(*) AS NFsComPrazoAtingido,
 SUM(CASE WHEN DataEntrega<=@Ref THEN 1 ELSE 0 END) AS Recebidas,
 SUM(CASE WHEN DataEntrega IS NULL OR DataEntrega>@Ref THEN 1 ELSE 0 END) AS Pendentes,
 CAST(100.0*SUM(CASE WHEN DataEntrega<=@Ref AND DataEntrega<=DataPrevistaEntrega THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,4)) AS OnTime_NF_Perc,
 CAST(100.0*SUM(CASE WHEN DataEntrega<=@Ref AND EntregaCompleta=1 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,4)) AS InFull_NF_Perc,
 CAST(100.0*SUM(CASE WHEN DataEntrega<=@Ref AND DataEntrega<=DataPrevistaEntrega AND EntregaCompleta=1 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,4)) AS OTIF_NF_Perc
 FROM k;
 SELECT 'Entrega antes da expedicao' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.Entrega WHERE DataEntrega<DataExpedicao
 UNION ALL SELECT 'Evento fisico apos corte',COUNT_BIG(*) FROM dbo.Entrega WHERE DataEntrega>@Fim OR DataExpedicao>@Fim
 UNION ALL SELECT 'Pedido diferente da NF',COUNT_BIG(*) FROM dbo.Entrega e JOIN dbo.NotaFiscal nf ON nf.NotaFiscalID=e.NotaFiscalID WHERE e.PedidoID<>nf.PedidoID
 UNION ALL SELECT 'Completude sem recebimento',COUNT_BIG(*) FROM dbo.Entrega WHERE DataEntrega IS NULL AND EntregaCompleta IS NOT NULL;
 DROP TABLE #T28; DROP TABLE #F28; DROP TABLE #B28; DROP TABLE #P28;
END TRY
BEGIN CATCH
 DECLARE @Estado INT=XACT_STATE(),@Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 IF @Estado<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#T28') IS NOT NULL DROP TABLE #T28;
 IF OBJECT_ID('tempdb..#F28') IS NOT NULL DROP TABLE #F28;
 IF OBJECT_ID('tempdb..#B28') IS NOT NULL DROP TABLE #B28;
 IF OBJECT_ID('tempdb..#P28') IS NOT NULL DROP TABLE #P28;
 IF @Estado<>0
 BEGIN
 BEGIN TRY
 EXEC audit.usp_RegistrarExecucao '28B_Insert_Deliveries.sql','Entregas por NF e indicadores',@Inicio,'FALHA',0,@Erro;
 END TRY
 BEGIN CATCH
 PRINT ERROR_MESSAGE();
 END CATCH;
 END;
 THROW;
END CATCH;
GO

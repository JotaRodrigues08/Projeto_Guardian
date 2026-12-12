-- 26_Insert_Renegotiations.sql | GuardianEPI | SQL Server
-- Escopo deliberadamente restrito: renegociacao de PRAZO (prorrogacao).
-- Nao ha novacao, novos titulos, reparcelamento, descontos, capitalizacao ou recebimentos.
-- Nao marca status como RENEGOCIADO: status financeiro permanece ABERTO/PAGO PARCIALMENTE.
-- Modelo usa apenas colunas ja utilizadas pelos scripts 24/25.
-- TipoEvento novo requerido no historico: PRORROGACAO. Se constraint nao aceitar,
-- a transacao falha/volta integralmente; nao se removem constraints automaticamente.
-- Uma prorrogacao por parcela nesta carga. Reexecucao bloqueada, inclusive parcial.
-- Parametros sinteticos locais: 15% das elegiveis, atraso minimo 30 dias,
-- novo vencimento 30..90 dias depois do acordo. Nao calibram meta de aging.
-- Dependencias: script 25 validado, stg.fn_Param e stg.fn_U.
-- Execute isoladamente, sem outros escritores, fora de transacao preexistente.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
 @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA')),
 @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
 @Taxa DECIMAL(9,6)=0.15,@AtrasoMin INT=30,@Linhas BIGINT=0,
 @N BIGINT,@H BIGINT,@R BIGINT,@M BIGINT,@Elegiveis BIGINT,
 @SaldoAntes DECIMAL(38,2),@SaldoDepois DECIMAL(38,2);
IF @@TRANCOUNT<>0 THROW 52600,'Execute fora de transacao preexistente.',1;
BEGIN TRY
 IF @Fim IS NULL OR @Ref IS NULL OR @Seed IS NULL OR @Ref>@Fim
    THROW 52601,'Parametros invalidos ou referencia apos o corte.',1;
 IF OBJECT_ID('dbo.TituloReceberParcela','U') IS NULL
 OR OBJECT_ID('dbo.TituloReceberHistorico','U') IS NULL
 OR OBJECT_ID('dbo.Recebimento','U') IS NULL
    THROW 52602,'Estrutura financeira ausente.',1;
 IF OBJECT_ID('tempdb..#Antes26') IS NOT NULL DROP TABLE #Antes26;
 IF OBJECT_ID('tempdb..#Plano26') IS NOT NULL DROP TABLE #Plano26;
 RAISERROR('26 | 1/5 - Bloqueando carga e verificando estado inicial.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 -- Locks mantidos ate COMMIT; podem bloquear outras sessoes. Execute em janela isolada.
 SELECT @N=COUNT_BIG(*),@SaldoAntes=SUM(SaldoAberto)
 FROM dbo.TituloReceberParcela WITH(TABLOCKX,HOLDLOCK);
 SELECT @H=COUNT_BIG(*) FROM dbo.TituloReceberHistorico WITH(TABLOCKX,HOLDLOCK);
 SELECT @R=COUNT_BIG(*) FROM dbo.Recebimento WITH(TABLOCK,HOLDLOCK);
 SELECT @M=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao WITH(TABLOCK,HOLDLOCK);
 IF @N=0 OR @R=0 THROW 52603,'Execute e valide os scripts 24/25 antes.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico WHERE TipoEvento NOT IN('CRIACAO','PAGAMENTO'))
    THROW 52604,'Ja existem ajustes posteriores ao 25. Carga bloqueada para revisao.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela
 WHERE DataVencimento<>DataVencimentoOriginal OR DataVencimentoOriginal IS NULL
 OR SaldoAberto<0 OR ValorOriginal<>ValorPago+SaldoAberto)
    THROW 52605,'Vencimentos ja alterados ou valores inconsistentes.',1;
 IF EXISTS(SELECT 1 FROM dbo.Recebimento WHERE DataRecebimento>@Fim OR StatusRecebimento<>'EFETIVADO' OR TipoEvento<>'PAGAMENTO')
    THROW 52606,'Esta versao requer somente pagamentos efetivados dentro do corte.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p LEFT JOIN(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Liquidado FROM dbo.Recebimento
 GROUP BY TituloReceberParcelaID) r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorPago<>ISNULL(r.Liquidado,0))
    THROW 52607,'Principal liquidado nao reconciliado com recebimentos.',1;
 SELECT TituloReceberParcelaID,DataEmissao,DataVencimento,DataVencimentoOriginal,
 ValorOriginal,ValorAtualizado,ValorPago,SaldoAberto,StatusTitulo,DataPagamento
 INTO #Antes26 FROM dbo.TituloReceberParcela;
 CREATE UNIQUE CLUSTERED INDEX CX_Antes26 ON #Antes26(TituloReceberParcelaID);
 RAISERROR('26 | 2/5 - Planejando acordos de prazo deterministas.',10,1) WITH NOWAIT;
 ;WITH base AS(
 SELECT p.*,r.UltimoRecebimento,
 CONVERT(BIGINT,SUBSTRING(HASHBYTES('SHA2_256',p.NumeroTituloParcela),1,8)) AS Chave
 FROM dbo.TituloReceberParcela p OUTER APPLY(
 SELECT MAX(DataRecebimento) AS UltimoRecebimento FROM dbo.Recebimento r
 WHERE r.TituloReceberParcelaID=p.TituloReceberParcelaID) r
 WHERE p.SaldoAberto>0 AND p.StatusTitulo IN('ABERTO','PAGO PARCIALMENTE')
 AND p.DataVencimento<=DATEADD(DAY,-@AtrasoMin,@Fim)
 ),limites AS(
 SELECT *,CASE WHEN UltimoRecebimento>=DATEADD(DAY,@AtrasoMin,DataVencimento)
 THEN DATEADD(DAY,1,UltimoRecebimento) ELSE DATEADD(DAY,@AtrasoMin,DataVencimento) END AS DataMinima
 FROM base
 ),sorteio AS(
 SELECT l.*,a.U AS USelecao,d.U AS UData,p.U AS UPrazo FROM limites l
 CROSS APPLY stg.fn_U(@Seed,'ren26_selecao',Chave) a
 CROSS APPLY stg.fn_U(@Seed,'ren26_data',Chave) d
 CROSS APPLY stg.fn_U(@Seed,'ren26_prazo',Chave) p
 WHERE DataMinima<=@Fim
 ),datas AS(
 SELECT *,DATEADD(DAY,CONVERT(INT,FLOOR(UData*(DATEDIFF(DAY,DataMinima,@Fim)+1))),DataMinima) AS DataAcordo
 FROM sorteio WHERE USelecao<@Taxa
 )
 SELECT TituloReceberParcelaID,DataAcordo,DataVencimento AS VencimentoAnterior,
 DATEADD(DAY,30+CONVERT(INT,FLOOR(UPrazo*61)),DataAcordo) AS VencimentoNovo,
 SaldoAberto AS SaldoNoAcordo,StatusTitulo
 INTO #Plano26 FROM datas OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_Plano26 ON #Plano26(TituloReceberParcelaID);
 SELECT @Linhas=COUNT_BIG(*) FROM #Plano26;
 IF @Linhas=0 THROW 52608,'Nenhuma parcela selecionada: nao houve alteracao.',1;
 IF EXISTS(SELECT 1 FROM #Plano26 WHERE DataAcordo>@Fim OR DataAcordo<VencimentoAnterior
 OR VencimentoNovo<=DataAcordo OR VencimentoNovo<=VencimentoAnterior)
    THROW 52609,'Cronologia de acordo invalida.',1;
 RAISERROR('26 | 3/5 - Registrando historico e atualizando somente vencimentos.',10,1) WITH NOWAIT;
 INSERT dbo.TituloReceberHistorico(TituloReceberParcelaID,DataEvento,TipoEvento,
 StatusAnterior,StatusNovo,DataVencimentoAnterior,DataVencimentoNovo,Observacao)
 SELECT TituloReceberParcelaID,DataAcordo,'PRORROGACAO',StatusTitulo,StatusTitulo,
 VencimentoAnterior,VencimentoNovo,'26|Acordo de prazo; sem alteracao de principal ou caixa.'
 FROM #Plano26;
 UPDATE p SET DataVencimento=x.VencimentoNovo,DataAtualizacao=@Inicio
 FROM dbo.TituloReceberParcela p JOIN #Plano26 x ON x.TituloReceberParcelaID=p.TituloReceberParcelaID;
 IF @@ROWCOUNT<>@Linhas THROW 52610,'Quantidade atualizada divergente.',1;
 RAISERROR('26 | 4/5 - Validando preservacao financeira e trilha de auditoria.',10,1) WITH NOWAIT;
 IF EXISTS(
 SELECT TituloReceberParcelaID,DataEmissao,DataVencimentoOriginal,ValorOriginal,
 ValorAtualizado,ValorPago,SaldoAberto,StatusTitulo,DataPagamento FROM dbo.TituloReceberParcela
 EXCEPT
 SELECT TituloReceberParcelaID,DataEmissao,DataVencimentoOriginal,ValorOriginal,
 ValorAtualizado,ValorPago,SaldoAberto,StatusTitulo,DataPagamento FROM #Antes26)
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)<>@N
 THROW 52611,'Valores, status ou datas protegidas alterados.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p JOIN #Antes26 b
 ON b.TituloReceberParcelaID=p.TituloReceberParcelaID LEFT JOIN #Plano26 x
 ON x.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.DataVencimento<>COALESCE(x.VencimentoNovo,b.DataVencimento))
 THROW 52612,'Vencimento diferente do plano aprovado pela carga.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico)<>@H+@Linhas
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico WHERE TipoEvento='PRORROGACAO')<>@Linhas
 THROW 52613,'Historico de prorrogacoes divergente.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.Recebimento)<>@R
 OR (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@M
 THROW 52614,'Contagem de recebimentos/estoque alterada.',1;
 SELECT @SaldoDepois=SUM(SaldoAberto) FROM dbo.TituloReceberParcela;
 IF @SaldoAntes<>@SaldoDepois THROW 52615,'Prorrogacao nao pode alterar saldo total.',1;
 -- O log de sucesso participa da mesma transacao que a carga.
 EXEC audit.usp_RegistrarExecucao '26_Insert_Renegotiations.sql','Acordos de prazo e historico',@Inicio,'OK',@Linhas,NULL;
 COMMIT;
 RAISERROR('26 | 5/5 - COMMIT concluido.',10,1) WITH NOWAIT;
 SELECT @Linhas AS ParcelasProrrogadas,@SaldoAntes AS SaldoAntes,@SaldoDepois AS SaldoDepois,
 @R AS RecebimentosPreservados,@M AS MovimentosEstoquePreservados;
 SELECT MIN(DataAcordo) AS PrimeiroAcordo,MAX(DataAcordo) AS UltimoAcordo,
 MIN(VencimentoNovo) AS PrimeiroNovoVencimento,MAX(VencimentoNovo) AS UltimoNovoVencimento,
 SUM(SaldoNoAcordo) AS PrincipalAbrangido,
 MIN(DATEDIFF(DAY,DataAcordo,VencimentoNovo)) AS PrazoMinimo,
 MAX(DATEDIFF(DAY,DataAcordo,VencimentoNovo)) AS PrazoMaximo FROM #Plano26;
 -- Snapshot historico de carteira: inclui apenas recebimentos e acordos ate @Ref.
 -- Valido para as operacoes 24/25/26; nao cobre futuras devolucoes/estornos/novacoes.
 ;WITH pagos AS(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Liquidado FROM dbo.Recebimento
 WHERE StatusRecebimento='EFETIVADO' AND DataRecebimento<=@Ref GROUP BY TituloReceberParcelaID
 ),carteira AS(
 SELECT p.TituloReceberParcelaID,p.ValorOriginal-ISNULL(r.Liquidado,0) AS Saldo,
 p.DataVencimentoOriginal,COALESCE(h.DataVencimentoNovo,p.DataVencimentoOriginal) AS VencimentoNaReferencia
 FROM dbo.TituloReceberParcela p LEFT JOIN pagos r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
 OUTER APPLY(SELECT TOP(1) h.DataVencimentoNovo FROM dbo.TituloReceberHistorico h
 WHERE h.TituloReceberParcelaID=p.TituloReceberParcelaID AND h.TipoEvento='PRORROGACAO'
 AND h.DataEvento<=@Ref ORDER BY h.DataEvento DESC) h
 WHERE p.DataEmissao<=@Ref
 )
 SELECT @Ref AS DataReferencia,COUNT_BIG(*) AS ParcelasEmitidas,SUM(Saldo) AS Carteira,
 SUM(CASE WHEN VencimentoNaReferencia<@Ref THEN Saldo ELSE 0 END) AS VencidoContratual,
 SUM(CASE WHEN VencimentoNaReferencia>=@Ref THEN Saldo ELSE 0 END) AS AVencerContratual,
 SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,VencimentoNaReferencia,@Ref)>90 THEN 1 ELSE 0 END) AS Parcelas90MaisContratual,
 SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,DataVencimentoOriginal,@Ref)>90 THEN 1 ELSE 0 END) AS Parcelas90MaisOriginal,
 CAST(100.0*SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,VencimentoNaReferencia,@Ref)>90 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,4)) AS Perc90MaisContratualSobreEmitidas
 FROM carteira;
 SELECT TOP(30) p.NumeroTituloParcela,x.* FROM #Plano26 x JOIN dbo.TituloReceberParcela p
 ON p.TituloReceberParcelaID=x.TituloReceberParcelaID ORDER BY x.DataAcordo,p.NumeroTituloParcela;
 DROP TABLE #Antes26; DROP TABLE #Plano26;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#Antes26') IS NOT NULL DROP TABLE #Antes26;
 IF OBJECT_ID('tempdb..#Plano26') IS NOT NULL DROP TABLE #Plano26;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '26_Insert_Renegotiations.sql','Acordos de prazo e historico',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO

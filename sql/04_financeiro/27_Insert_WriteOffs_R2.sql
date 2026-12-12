-- 27_Insert_WriteOffs_R2.sql | GuardianEPI | REVISAO COMPLETA
-- Correcao: usa dominios existentes BAIXA e BAIXADO; nao BAIXA_PERDA / BAIXADO POR PERDA.
-- Baixa operacional sintetica, nao politica contabil/fiscal nem provisao.
-- 10% dos saldos elegiveis; minimo 180 dias de atraso contratual apos prorrogacoes.
-- Baixa INTEGRAL do saldo residual. Nao aumenta ValorPago, nao altera DataPagamento,
-- ValorOriginal, ValorAtualizado ou vencimentos. Nao insere Recebimento.
-- Nova identidade: ValorOriginal=ValorPago+perdas+SaldoAberto.
-- Nova tabela dbo.TituloReceberPerda distingue motivo PERDA do status generico BAIXADO.
-- Constraints existentes permanecem ativas e inalteradas. Incompatibilidade => rollback.
-- Nao deduzir perda duas vezes: SaldoAberto atual JA esta liquido das perdas.
-- Para saldo historico, reconstruir Original-pagamentos-perdas ate a referencia.
-- Uma perda por parcela; sem estorno/recuperacao nesta revisao.
-- Dependencias: 24/25/26 validados e audit.usp_RegistrarExecucao.
-- Execute sozinho em janela de manutencao. Ha locks de tabela ate o COMMIT.
-- Reexecucao bloqueada se tabela de perdas existir; nao apaga dados automaticamente.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
IF @@TRANCOUNT<>0 THROW 52700,'Execute fora de transacao preexistente.',1;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
 @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA')),
 @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
 @Taxa DECIMAL(9,6)=0.10,@Dias INT=180,@N BIGINT=0,
 @Antes DECIMAL(38,2),@Depois DECIMAL(38,2),@Perda DECIMAL(38,2),
 @Parcelas BIGINT,@Recebimentos BIGINT,@Movimentos BIGINT,@Historicos BIGINT;
BEGIN TRY
 IF @Fim IS NULL OR @Ref IS NULL OR @Seed IS NULL OR @Ref>@Fim
 THROW 52701,'Parametros de corte/referencia/seed invalidos.',1;
 IF @Taxa<=0 OR @Taxa>1 OR @Dias<1 THROW 52702,'Parametros de simulacao invalidos.',1;
 RAISERROR('27 R2 | 1/5 - Verificando estado e criando estrutura em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 SELECT @Parcelas=COUNT_BIG(*),@Antes=SUM(SaldoAberto)
 FROM dbo.TituloReceberParcela WITH(TABLOCKX,HOLDLOCK);
 SELECT @Historicos=COUNT_BIG(*) FROM dbo.TituloReceberHistorico WITH(TABLOCKX,HOLDLOCK);
 SELECT @Recebimentos=COUNT_BIG(*) FROM dbo.Recebimento WITH(TABLOCK,HOLDLOCK);
 SELECT @Movimentos=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao WITH(TABLOCK,HOLDLOCK);
 IF @Parcelas=0 OR @Recebimentos=0 THROW 52703,'Cargas financeiras anteriores ausentes.',1;
 IF OBJECT_ID('dbo.TituloReceberPerda') IS NOT NULL
 THROW 52704,'Tabela de perdas ja existe. Reexecucao bloqueada; nao excluir automaticamente.',1;
 DECLARE @Tipo NVARCHAR(20);
 SELECT @Tipo=CASE TYPE_NAME(system_type_id) WHEN 'int' THEN N'INT' WHEN 'bigint' THEN N'BIGINT' END
 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.TituloReceberParcela') AND name='TituloReceberParcelaID';
 IF @Tipo IS NULL THROW 52720,'Chave da parcela deve ser INT ou BIGINT.',1;
 DECLARE @DDL NVARCHAR(MAX)=N'CREATE TABLE dbo.TituloReceberPerda(
 TituloReceberPerdaID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TituloReceberPerda PRIMARY KEY,
 TituloReceberParcelaID '+@Tipo+N' NOT NULL,
 DataPerda DATE NOT NULL,ValorPerda DECIMAL(18,2) NOT NULL,
 Motivo VARCHAR(200) NOT NULL,OrigemCarga VARCHAR(100) NOT NULL,
 DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_TRPerda_Criacao DEFAULT SYSDATETIME(),
 CONSTRAINT UQ_TRPerda_Parcela UNIQUE(TituloReceberParcelaID),
 CONSTRAINT CK_TRPerda_Valor CHECK(ValorPerda>0),
 CONSTRAINT FK_TRPerda_Parcela FOREIGN KEY(TituloReceberParcelaID)
 REFERENCES dbo.TituloReceberParcela(TituloReceberParcelaID));
 CREATE INDEX IX_TRPerda_Data ON dbo.TituloReceberPerda(DataPerda) INCLUDE(ValorPerda,TituloReceberParcelaID);';
 EXEC sys.sp_executesql @DDL;
 DECLARE @SQL NVARCHAR(MAX)=N'
IF EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico WHERE TipoEvento NOT IN(''CRIACAO'',''PAGAMENTO'',''PRORROGACAO''))
 THROW 52705,''Eventos posteriores ao 26 encontrados. Revisar antes de executar.'',1;
IF NOT EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico WHERE TipoEvento=''PRORROGACAO'')
 THROW 52706,''Execute e valide o 26 antes desta carga.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela WHERE SaldoAberto<0 OR ValorOriginal<>ValorPago+SaldoAberto)
 THROW 52707,''Estado inicial nao reconciliado.'',1;
IF EXISTS(SELECT 1 FROM dbo.Recebimento WHERE StatusRecebimento<>''EFETIVADO'' OR TipoEvento<>''PAGAMENTO'' OR DataRecebimento>@Fim)
 THROW 52708,''Recebimentos fora do escopo previsto.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico WHERE DataEvento>=DATEADD(DAY,1,CAST(@Fim AS DATETIME2)))
 THROW 52709,''Historico posterior ao corte.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p LEFT JOIN(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Principal FROM dbo.Recebimento
 GROUP BY TituloReceberParcelaID) r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorPago<>ISNULL(r.Principal,0))
 THROW 52710,''ValorPago diverge do principal liquidado.'',1;
SELECT * INTO #B FROM dbo.TituloReceberParcela;
SELECT * INTO #R FROM dbo.Recebimento;
CREATE UNIQUE CLUSTERED INDEX CX_B ON #B(TituloReceberParcelaID);
RAISERROR(''27 R2 | 2/5 - Selecionando saldos elegiveis.'',10,1) WITH NOWAIT;
;WITH b AS(
 SELECT p.*,r.UltimoRecebimento,h.UltimoAcordo,
 CONVERT(BIGINT,SUBSTRING(HASHBYTES(''SHA2_256'',p.NumeroTituloParcela),1,8)) AS Chave
 FROM #B p
 OUTER APPLY(SELECT MAX(DataRecebimento) AS UltimoRecebimento FROM #R r
 WHERE r.TituloReceberParcelaID=p.TituloReceberParcelaID) r
 OUTER APPLY(SELECT MAX(DataEvento) AS UltimoAcordo FROM dbo.TituloReceberHistorico h
 WHERE h.TituloReceberParcelaID=p.TituloReceberParcelaID AND h.TipoEvento=''PRORROGACAO'') h
 WHERE p.SaldoAberto>0 AND p.StatusTitulo IN(''ABERTO'',''PAGO PARCIALMENTE'')
 AND p.DataVencimento<=DATEADD(DAY,-@Dias,@Fim)
),limites AS(
 SELECT *,CASE WHEN UltimoAcordo IS NOT NULL AND CAST(UltimoAcordo AS DATE)>=AposRecebimento
 THEN DATEADD(DAY,1,CAST(UltimoAcordo AS DATE)) ELSE AposRecebimento END AS DataMinima
 FROM(
 SELECT *,CASE WHEN UltimoRecebimento IS NOT NULL AND CAST(UltimoRecebimento AS DATE)>=DATEADD(DAY,@Dias,DataVencimento)
 THEN DATEADD(DAY,1,CAST(UltimoRecebimento AS DATE)) ELSE DATEADD(DAY,@Dias,DataVencimento) END AS AposRecebimento
 FROM b) x
),sorteio AS(
 SELECT l.*,a.U AS USelecao,d.U AS UData FROM limites l
 CROSS APPLY stg.fn_U(@Seed,''perda27_selecao'',Chave) a
 CROSS APPLY stg.fn_U(@Seed,''perda27_data'',Chave) d
 WHERE DataMinima<=@Fim
)
SELECT TituloReceberParcelaID,StatusTitulo,DataVencimento,SaldoAberto AS ValorPerda,
 DATEADD(DAY,CONVERT(INT,FLOOR(UData*(DATEDIFF(DAY,DataMinima,@Fim)+1))),DataMinima) AS DataPerda
INTO #P FROM sorteio WHERE USelecao<@Taxa OPTION(RECOMPILE);
CREATE UNIQUE CLUSTERED INDEX CX_P ON #P(TituloReceberParcelaID);
SELECT @N=COUNT_BIG(*),@Perda=ISNULL(SUM(ValorPerda),0) FROM #P;
IF @N=0 THROW 52711,''Nenhuma parcela selecionada. Nenhuma alteracao persistida.'',1;
IF EXISTS(SELECT 1 FROM #P WHERE DataPerda>@Fim OR ValorPerda<=0 OR DATEDIFF(DAY,DataVencimento,DataPerda)<@Dias)
 THROW 52712,''Cronologia ou valor da perda invalido.'',1;
RAISERROR(''27 R2 | 3/5 - Gravando BAIXA e status BAIXADO.'',10,1) WITH NOWAIT;
INSERT dbo.TituloReceberPerda(TituloReceberParcelaID,DataPerda,ValorPerda,Motivo,OrigemCarga)
SELECT TituloReceberParcelaID,DataPerda,ValorPerda,
 ''SIMULACAO: baixa integral de saldo residual antigo'',''27_Insert_WriteOffs_R2.sql'' FROM #P;
INSERT dbo.TituloReceberHistorico(TituloReceberParcelaID,DataEvento,TipoEvento,StatusAnterior,StatusNovo,
 DataVencimentoAnterior,DataVencimentoNovo,Observacao)
SELECT TituloReceberParcelaID,DataPerda,''BAIXA'',StatusTitulo,''BAIXADO'',DataVencimento,DataVencimento,
 ''27 R2|Perda registrada em TituloReceberPerda; sem caixa ou desconto.'' FROM #P;
UPDATE p SET SaldoAberto=0,StatusTitulo=''BAIXADO'',DataAtualizacao=@Inicio
FROM dbo.TituloReceberParcela p JOIN #P x ON x.TituloReceberParcelaID=p.TituloReceberParcelaID;
IF @@ROWCOUNT<>@N THROW 52713,''Quantidade atualizada divergente.'',1;
RAISERROR(''27 R2 | 4/5 - Validando principal, perdas, caixa e estoque.'',10,1) WITH NOWAIT;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p LEFT JOIN dbo.TituloReceberPerda l
 ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorOriginal<>p.ValorPago+ISNULL(l.ValorPerda,0)+p.SaldoAberto OR p.SaldoAberto<0)
 THROW 52714,''Original deve igualar principal liquidado + perda + saldo.'',1;
IF EXISTS(SELECT TituloReceberParcelaID,DataEmissao,DataVencimento,DataVencimentoOriginal,
 ValorOriginal,ValorAtualizado,ValorPago,DataPagamento FROM dbo.TituloReceberParcela
 EXCEPT SELECT TituloReceberParcelaID,DataEmissao,DataVencimento,DataVencimentoOriginal,
 ValorOriginal,ValorAtualizado,ValorPago,DataPagamento FROM #B)
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)<>@Parcelas
 THROW 52715,''Campos protegidos ou numero de parcelas alterados.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p JOIN #B b ON b.TituloReceberParcelaID=p.TituloReceberParcelaID
 LEFT JOIN #P x ON x.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.SaldoAberto<>CASE WHEN x.TituloReceberParcelaID IS NULL THEN b.SaldoAberto ELSE 0 END
 OR p.StatusTitulo<>CASE WHEN x.TituloReceberParcelaID IS NULL THEN b.StatusTitulo ELSE ''BAIXADO'' END)
 THROW 52716,''Saldo ou status fora do plano.'',1;
IF EXISTS(SELECT * FROM dbo.Recebimento EXCEPT SELECT * FROM #R)
 OR EXISTS(SELECT * FROM #R EXCEPT SELECT * FROM dbo.Recebimento)
 OR (SELECT COUNT_BIG(*) FROM dbo.Recebimento)<>@Recebimentos
 THROW 52717,''Recebimentos alterados.'',1;
IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@Movimentos
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico)<>@Historicos+@N
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico WHERE TipoEvento=''BAIXA'')<>@N
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberPerda)<>@N
 THROW 52718,''Contagens de controle divergentes.'',1;
SELECT @Depois=SUM(SaldoAberto) FROM dbo.TituloReceberParcela;
IF @Antes-@Depois<>@Perda THROW 52719,''Reducao da carteira diferente da perda.'',1;
';
 EXEC sys.sp_executesql @SQL,
 N'@Fim DATE,@Seed INT,@Taxa DECIMAL(9,6),@Dias INT,@Inicio DATETIME2(0),@Parcelas BIGINT,@Recebimentos BIGINT,@Movimentos BIGINT,@Historicos BIGINT,@Antes DECIMAL(38,2),@Depois DECIMAL(38,2) OUTPUT,@Perda DECIMAL(38,2) OUTPUT,@N BIGINT OUTPUT',
 @Fim,@Seed,@Taxa,@Dias,@Inicio,@Parcelas,@Recebimentos,@Movimentos,@Historicos,@Antes,@Depois OUTPUT,@Perda OUTPUT,@N OUTPUT;

 EXEC audit.usp_RegistrarExecucao '27_Insert_WriteOffs_R2.sql','Perdas com BAIXA e BAIXADO',@Inicio,'OK',@N,NULL;
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 -- Falha no log nao deve ocultar o erro original da carga.
 BEGIN TRY
 EXEC audit.usp_RegistrarExecucao '27_Insert_WriteOffs_R2.sql','Perdas com BAIXA e BAIXADO',@Inicio,'FALHA',0,@Erro;
 END TRY
 BEGIN CATCH
 PRINT ERROR_MESSAGE();
 END CATCH;
 THROW;
END CATCH;
RAISERROR('27 R2 | 5/5 - COMMIT concluido. Baixas sem entrada de caixa.',10,1) WITH NOWAIT;
SELECT @N AS ParcelasBaixadas,@Perda AS PerdaTotal,@Antes AS CarteiraAntes,@Depois AS CarteiraDepois,
 @Recebimentos AS RecebimentosPreservados,@Movimentos AS MovimentosEstoquePreservados;
DECLARE @Relatorio NVARCHAR(MAX)=N'
SELECT StatusTitulo,COUNT_BIG(*) AS Parcelas,SUM(ValorOriginal) AS ValorOriginal,
 SUM(ValorPago) AS PrincipalLiquidado,SUM(SaldoAberto) AS Saldo
FROM dbo.TituloReceberParcela GROUP BY StatusTitulo;
;WITH pagos AS(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Principal FROM dbo.Recebimento
 WHERE StatusRecebimento=''EFETIVADO'' AND DataRecebimento<DATEADD(DAY,1,CAST(@Ref AS DATETIME2))
 GROUP BY TituloReceberParcelaID
),perdas AS(
 SELECT TituloReceberParcelaID,ValorPerda FROM dbo.TituloReceberPerda WHERE DataPerda<=@Ref
),c AS(
 SELECT p.ValorOriginal-ISNULL(r.Principal,0)-ISNULL(l.ValorPerda,0) AS Saldo,
 ISNULL(l.ValorPerda,0) AS Perda,COALESCE(h.DataVencimentoNovo,p.DataVencimentoOriginal) AS Vencimento,
 p.DataVencimentoOriginal FROM dbo.TituloReceberParcela p
 LEFT JOIN pagos r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
 LEFT JOIN perdas l ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
 OUTER APPLY(SELECT TOP(1) DataVencimentoNovo FROM dbo.TituloReceberHistorico h
 WHERE h.TituloReceberParcelaID=p.TituloReceberParcelaID AND h.TipoEvento=''PRORROGACAO''
 AND h.DataEvento<DATEADD(DAY,1,CAST(@Ref AS DATETIME2)) ORDER BY h.DataEvento DESC) h
 WHERE p.DataEmissao<=@Ref
)
SELECT @Ref AS DataReferencia,SUM(Saldo) AS Carteira,SUM(Perda) AS PerdasAcumuladas,
 SUM(CASE WHEN Vencimento<@Ref THEN Saldo ELSE 0 END) AS VencidoContratual,
 SUM(CASE WHEN Vencimento>=@Ref THEN Saldo ELSE 0 END) AS AVencerContratual,
 SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,Vencimento,@Ref)>90 THEN 1 ELSE 0 END) AS Parcelas90MaisContratual,
 SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,DataVencimentoOriginal,@Ref)>90 THEN 1 ELSE 0 END) AS Parcelas90MaisOriginal
FROM c;
SELECT TOP(30) p.NumeroTituloParcela,l.DataPerda,l.ValorPerda,l.Motivo
FROM dbo.TituloReceberPerda l JOIN dbo.TituloReceberParcela p
 ON p.TituloReceberParcelaID=l.TituloReceberParcelaID ORDER BY l.DataPerda,p.NumeroTituloParcela;
SELECT ''Reconciliacao de principal'' AS Regra,COUNT_BIG(*) AS Ocorrencias
FROM dbo.TituloReceberParcela p LEFT JOIN dbo.TituloReceberPerda l ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
WHERE p.ValorOriginal<>p.ValorPago+ISNULL(l.ValorPerda,0)+p.SaldoAberto
UNION ALL SELECT ''Perda apos corte'',COUNT_BIG(*) FROM dbo.TituloReceberPerda WHERE DataPerda>@Fim;
';
EXEC sys.sp_executesql @Relatorio,N'@Ref DATE,@Fim DATE',@Ref,@Fim;
GO

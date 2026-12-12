-- GUARDIAN | 25_Insert_Receipts.sql | REVISAO 1 COMPLETA | SQL Server
-- Dependencias: 24 e perfis financeiros do 14. Corte de eventos = DATA_FIM.
-- CORRECAO FINANCEIRA EXPLICITA (sem alteracao silenciosa):
-- Recebimento.ValorRecebido = PRINCIPAL LIQUIDADO, incluindo parcela perdoada por desconto.
-- CaixaPrincipal = ValorRecebido-DescontoFinanceiro.
-- Caixa total = ValorRecebido+Juros+Multa-DescontoFinanceiro (coluna calculada existente).
-- Saldo = ValorOriginal-SUM(ValorRecebido efetivado). NAO subtrair desconto novamente.
-- ValorPago da parcela = principal liquidado, NAO caixa; inclui descontos concedidos.
-- Juros/multas deste script sao cobrados E recebidos no mesmo evento, nao ficam em aberto.
-- ValorAtualizado permanece ValorOriginal: nao ha encargos pendentes capitalizados.
-- DataPagamento = quitacao final; pagamentos parciais ficam apenas em Recebimento.
-- Status persistido ABERTO/PAGO PARCIALMENTE/PAGO; aging e derivado da data consultada.
-- Sem prorrogacao, renegociacao, baixa por perda, devolucao ou estorno nesta carga.
-- Atrasos/juros sao regras sinteticas didaticas, nao taxas comerciais/legais reais.
-- Reexecucao bloqueada se houver Recebimento. Nao exclui registros automaticamente.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0,@Bad BIGINT=0,
 @NE BIGINT=0,@MovAntes BIGINT=0;
IF @@TRANCOUNT<>0 THROW 52500,'Execute fora de transacao preexistente.',1;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
    @Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Seed IS NULL OR @Fim IS NULL THROW 52501,'Seed/data de corte invalidas.',1;
 IF EXISTS(SELECT 1 FROM dbo.Recebimento) THROW 52502,'Recebimentos existentes: nao duplicar nem sobrescrever.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.TituloReceberParcela) THROW 52503,'Execute/valide o 24 primeiro.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela WHERE ValorPago<>0 OR SaldoAberto<>ValorOriginal
    OR ValorAtualizado<>ValorOriginal OR StatusTitulo<>'ABERTO' OR DataPagamento IS NOT NULL
    OR DataVencimento<>DataVencimentoOriginal)
    THROW 52504,'Esta carga requer obrigacoes originais intactas do 24.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico WHERE TipoEvento<>'CRIACAO')
    THROW 52505,'Ja existem eventos financeiros posteriores a criacao.',1;
 IF OBJECT_ID('tempdb..#B25') IS NOT NULL DROP TABLE #B25;
 IF OBJECT_ID('tempdb..#E25') IS NOT NULL DROP TABLE #E25;
 IF OBJECT_ID('tempdb..#A25') IS NOT NULL DROP TABLE #A25;
 RAISERROR('25 | 1/6 - Preparando perfis e obrigacoes.',10,1) WITH NOWAIT;
 ;WITH b AS(
 SELECT p.TituloReceberParcelaID,p.NumeroTituloParcela,p.DataEmissao,p.DataVencimento,p.ValorOriginal,
    p.FormaPagamentoID,p.BancoID,g.PerfilPagamento,g.ProbAtraso,g.ProbPagamentoParcial,g.AtrasoTipicoDias,
    CONVERT(BIGINT,SUBSTRING(HASHBYTES('SHA2_256',p.NumeroTituloParcela),1,8)) AS Chave
 FROM dbo.TituloReceberParcela p JOIN dbo.TituloReceber t ON t.TituloReceberID=p.TituloReceberID
 JOIN stg.Gen_ClientePerfil g ON g.ClienteID=t.ClienteID AND g.Seed=@Seed
 )
 SELECT b.*,ab.U AS UAbandono,at.U AS UAtraso,ad.U AS UAdiantamento,
    pa.U AS UParcial,fr.U AS UFracao,di.U AS UDias,de.U AS UDesconto,
    CASE PerfilPagamento WHEN 'REGULAR' THEN 0.005 WHEN 'ATRASO_CURTO' THEN 0.02
       WHEN 'ATRASO_LONGO' THEN 0.10 ELSE 0.75 END AS ProbSemPagamento
 INTO #B25 FROM b
 CROSS APPLY stg.fn_U(@Seed,'rec_sem_pagamento',Chave) ab
 CROSS APPLY stg.fn_U(@Seed,'rec_atraso',Chave) at
 CROSS APPLY stg.fn_U(@Seed,'rec_antecipado',Chave) ad
 CROSS APPLY stg.fn_U(@Seed,'rec_parcial',Chave) pa
 CROSS APPLY stg.fn_U(@Seed,'rec_fracao',Chave) fr
 CROSS APPLY stg.fn_U(@Seed,'rec_dias',Chave) di
 CROSS APPLY stg.fn_U(@Seed,'rec_desconto',Chave) de;
 CREATE UNIQUE CLUSTERED INDEX CX_B25 ON #B25(TituloReceberParcelaID);
 IF (SELECT COUNT_BIG(*) FROM #B25)<>(SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)
    THROW 52506,'Perfil ausente ou seed divergente.',1;
 RAISERROR('25 | 2/6 - Planejando pagamentos integrais/parciais dentro do corte.',10,1) WITH NOWAIT;
 ;WITH datas AS(
 SELECT *,CASE WHEN UAtraso<ProbAtraso THEN DATEADD(DAY,
    CASE WHEN AtrasoTipicoDias<=2 THEN 1+CONVERT(INT,FLOOR(UDias*4))
         ELSE 1+CONVERT(INT,FLOOR(AtrasoTipicoDias*(0.5+UDias))) END,DataVencimento)
    WHEN UAdiantamento<0.18 THEN DATEADD(DAY,-(1+CONVERT(INT,FLOOR(UDias*7))),DataVencimento)
    ELSE DataVencimento END AS DataProposta
 FROM #B25 WHERE UAbandono>=ProbSemPagamento
 ),partes AS(
 SELECT *,CASE WHEN DataProposta<DataEmissao THEN DataEmissao ELSE DataProposta END AS Data1,
    CAST(CASE WHEN UParcial<ProbPagamentoParcial AND ValorOriginal>=2
      THEN ROUND(ValorOriginal*(0.40+UFracao*0.30),2) ELSE ValorOriginal END AS DECIMAL(18,2)) AS Valor1
 FROM datas
 ),eventos AS(
 SELECT p.*,k.K,
    CASE k.K WHEN 1 THEN Data1 ELSE DATEADD(DAY,15+CONVERT(INT,FLOOR(UDias*76)),Data1) END AS DataEvento,
    CAST(CASE k.K WHEN 1 THEN Valor1 ELSE ValorOriginal-Valor1 END AS DECIMAL(18,2)) AS Principal
 FROM partes p CROSS JOIN(VALUES(1),(2)) k(K)
 ),valores AS(
 SELECT *,CASE WHEN DataEvento>DataVencimento THEN DATEDIFF(DAY,DataVencimento,DataEvento) ELSE 0 END AS DiasAtraso
 FROM eventos WHERE Principal>0 AND DataEvento<=@Fim
 )
 SELECT TituloReceberParcelaID,K AS NumeroEvento,DataEvento,DataEmissao,DataVencimento,ValorOriginal,
    FormaPagamentoID,BancoID,Principal,
    CAST(ROUND(Principal*0.01*DiasAtraso/30.0,2) AS DECIMAL(18,2)) AS Juros,
    CAST(CASE WHEN DiasAtraso>0 THEN ROUND(Principal*0.02,2) ELSE 0 END AS DECIMAL(18,2)) AS Multa,
    CAST(CASE WHEN DataEvento<DataVencimento THEN ROUND(Principal*(0.005+UDesconto*0.015),2) ELSE 0 END AS DECIMAL(18,2)) AS Desconto
 INTO #E25 FROM valores OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_E25 ON #E25(TituloReceberParcelaID,NumeroEvento);
 SELECT @NE=COUNT_BIG(*) FROM #E25;
 IF @NE=0 THROW 52507,'Nenhum evento elegivel no corte.',1;
 IF EXISTS(SELECT 1 FROM #E25 WHERE DataEvento<DataEmissao OR DataEvento>@Fim
    OR Principal<=0 OR Desconto>Principal OR Juros<0 OR Multa<0)
    THROW 52508,'Evento financeiro invalido.',1;
 SELECT TituloReceberParcelaID,SUM(Principal) AS Liquidado,MAX(DataEvento) AS UltimoEvento
 INTO #A25 FROM #E25 GROUP BY TituloReceberParcelaID;
 CREATE UNIQUE CLUSTERED INDEX CX_A25 ON #A25(TituloReceberParcelaID);
 SELECT @Bad=COUNT_BIG(*) FROM #A25 a JOIN dbo.TituloReceberParcela p ON p.TituloReceberParcelaID=a.TituloReceberParcelaID
 WHERE a.Liquidado>p.ValorOriginal OPTION(RECOMPILE);
 IF @Bad>0 THROW 52509,'Principal liquidado superior ao original.',1;
 SELECT @MovAntes=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao;
 RAISERROR('25 | 3/6 - Inserindo recebimentos em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM dbo.Recebimento) THROW 52510,'Outra carga inseriu recebimentos. Execute isoladamente.',1;
 EXEC sys.sp_executesql N'
 INSERT dbo.Recebimento(TituloReceberParcelaID,DataRecebimento,ValorRecebido,Juros,Multa,DescontoFinanceiro,
   FormaPagamentoID,BancoID,StatusRecebimento,TipoEvento,DevolucaoID)
 SELECT TituloReceberParcelaID,DataEvento,Principal,Juros,Multa,Desconto,FormaPagamentoID,BancoID,
   ''EFETIVADO'',''PAGAMENTO'',NULL FROM #E25 OPTION(RECOMPILE);';
 IF (SELECT COUNT_BIG(*) FROM dbo.Recebimento)<>@NE THROW 52511,'Quantidade de recebimentos divergente.',1;
 RAISERROR('25 | 4/6 - Atualizando saldos e historico de pagamentos.',10,1) WITH NOWAIT;
 UPDATE p SET ValorPago=a.Liquidado,SaldoAberto=p.ValorOriginal-a.Liquidado,
    ValorAtualizado=p.ValorOriginal,
    StatusTitulo=CASE WHEN a.Liquidado=p.ValorOriginal THEN 'PAGO' ELSE 'PAGO PARCIALMENTE' END,
    DataPagamento=CASE WHEN a.Liquidado=p.ValorOriginal THEN a.UltimoEvento ELSE NULL END,
    DataAtualizacao=@Inicio
 FROM dbo.TituloReceberParcela p JOIN #A25 a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID;
 ;WITH h AS(
 SELECT *,SUM(Principal) OVER(PARTITION BY TituloReceberParcelaID ORDER BY DataEvento,NumeroEvento
    ROWS UNBOUNDED PRECEDING) AS Acumulado,
    ROW_NUMBER() OVER(PARTITION BY TituloReceberParcelaID ORDER BY DataEvento,NumeroEvento) AS RN
 FROM #E25
 )
 INSERT dbo.TituloReceberHistorico(TituloReceberParcelaID,DataEvento,TipoEvento,StatusAnterior,StatusNovo,
    DataVencimentoAnterior,DataVencimentoNovo,Observacao)
 SELECT TituloReceberParcelaID,DataEvento,'PAGAMENTO',CASE WHEN RN=1 THEN 'ABERTO' ELSE 'PAGO PARCIALMENTE' END,
    CASE WHEN Acumulado=ValorOriginal THEN 'PAGO' ELSE 'PAGO PARCIALMENTE' END,
    DataVencimento,DataVencimento,'Principal liquidado inclui desconto; encargos recebidos no evento.' FROM h;
 RAISERROR('25 | 5/6 - Reconciliando principal, caixa e saldos.',10,1) WITH NOWAIT;
 SELECT @Bad=COUNT_BIG(*) FROM dbo.TituloReceberParcela p LEFT JOIN(
    SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Liquidado FROM dbo.Recebimento
    WHERE StatusRecebimento='EFETIVADO' GROUP BY TituloReceberParcelaID) a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorPago<>ISNULL(a.Liquidado,0) OR p.SaldoAberto<>p.ValorOriginal-ISNULL(a.Liquidado,0)
    OR p.SaldoAberto<0 OR (p.StatusTitulo='PAGO' AND (p.SaldoAberto<>0 OR p.DataPagamento IS NULL)) OPTION(RECOMPILE);
 IF @Bad>0 THROW 52512,'Saldo/quitacao nao reconciliados.',1;
 IF EXISTS(SELECT 1 FROM dbo.Recebimento WHERE ValorLiquidoRecebido<>ValorRecebido-DescontoFinanceiro+Juros+Multa
    OR ValorLiquidoRecebido<0 OR DataRecebimento>@Fim)
    THROW 52513,'Caixa ou corte temporal inconsistente.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@MovAntes THROW 52514,'Estoque alterado durante recebimentos.',1;
 COMMIT;
 SET @Linhas=@NE*2+(SELECT COUNT_BIG(*) FROM #A25);
 EXEC audit.usp_RegistrarExecucao '25_Insert_Receipts.sql','Recebimentos, saldos e historico',@Inicio,'OK',@Linhas,NULL;
 RAISERROR('25 | 6/6 - COMMIT concluido. Valores pagos sao principal liquidado.',10,1) WITH NOWAIT;
 SELECT @NE AS EventosRecebimento,@MovAntes AS MovimentosEstoqueAntes,
    (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao) AS MovimentosEstoqueDepois;
 DROP TABLE #B25; DROP TABLE #E25; DROP TABLE #A25;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#B25') IS NOT NULL DROP TABLE #B25;
 IF OBJECT_ID('tempdb..#E25') IS NOT NULL DROP TABLE #E25;
 IF OBJECT_ID('tempdb..#A25') IS NOT NULL DROP TABLE #A25;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '25_Insert_Receipts.sql','Recebimentos, saldos e historico',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT COUNT_BIG(*) AS Recebimentos,SUM(ValorRecebido) AS PrincipalLiquidado,SUM(DescontoFinanceiro) AS Descontos,
    SUM(ValorRecebido-DescontoFinanceiro) AS CaixaPrincipal,SUM(Juros) AS Juros,SUM(Multa) AS Multas,
    SUM(ValorLiquidoRecebido) AS CaixaTotal FROM dbo.Recebimento WHERE StatusRecebimento='EFETIVADO';
SELECT StatusTitulo,COUNT_BIG(*) AS Parcelas,SUM(ValorOriginal) AS Original,SUM(ValorPago) AS PrincipalLiquidado,
    SUM(SaldoAberto) AS Saldo FROM dbo.TituloReceberParcela GROUP BY StatusTitulo;
-- POSICAO HISTORICA parametrizada: nao usa saldo/status atual; reconstroi eventos ate a referencia.
DECLARE @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA'));
;WITH pagos AS(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Liquidado FROM dbo.Recebimento
 WHERE StatusRecebimento='EFETIVADO' AND DataRecebimento<=@Ref GROUP BY TituloReceberParcelaID
),carteira AS(
 SELECT p.TituloReceberParcelaID,p.DataVencimento,p.ValorOriginal-ISNULL(a.Liquidado,0) AS Saldo
 FROM dbo.TituloReceberParcela p LEFT JOIN pagos a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.DataEmissao<=@Ref
)
SELECT @Ref AS DataReferencia,SUM(Saldo) AS Carteira,
    SUM(CASE WHEN DataVencimento<@Ref THEN Saldo ELSE 0 END) AS Vencido,
    SUM(CASE WHEN DataVencimento>=@Ref THEN Saldo ELSE 0 END) AS AVencer,
    SUM(CASE WHEN DATEDIFF(DAY,DataVencimento,@Ref)>90 AND Saldo>0 THEN 1 ELSE 0 END) AS ParcelasAbertas90Mais,
    CAST(100.0*SUM(CASE WHEN DATEDIFF(DAY,DataVencimento,@Ref)>90 AND Saldo>0 THEN 1 ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(9,4)) AS PercParcelas90MaisSobreEmitidas
FROM carteira;
-- Meta de 3..5% acima de 90 dias e alvo de calibracao, NAO garantia deste modelo.
-- Denominador acima = todas as parcelas emitidas ate a referencia (nao apenas abertas).
-- Nao alterar recebimentos ja gravados para "forcar" percentual; eventual calibracao exige recarga documentada.
SELECT 'Saldo negativo' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.TituloReceberParcela WHERE SaldoAberto<0
UNION ALL SELECT 'Recebimento anterior a emissao',COUNT_BIG(*) FROM dbo.Recebimento r JOIN dbo.TituloReceberParcela p
ON p.TituloReceberParcelaID=r.TituloReceberParcelaID WHERE r.DataRecebimento<p.DataEmissao
UNION ALL SELECT 'Principal liquidado acima do original',COUNT_BIG(*) FROM dbo.TituloReceberParcela WHERE ValorPago>ValorOriginal
UNION ALL SELECT 'Recebimento apos corte',COUNT_BIG(*) FROM dbo.Recebimento WHERE DataRecebimento>TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
GO

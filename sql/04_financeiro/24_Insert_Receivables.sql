-- GUARDIAN | 24_Insert_Receivables.sql | REVISAO 1 | SQL Server
-- Uma obrigacao (TituloReceber) por venda/NF e parcelas conforme condicao do PEDIDO.
-- Unidade de cobranca = TituloReceberParcela. Nao repetir valor total em cada parcela.
-- Base financeira = NotaFiscal.ValorTotal; NAO Venda.ValorLiquido.
-- Sem Recebimento, juros, multas, prorrogacao, renegociacao ou abatimentos nesta etapa.
-- A vista significa vencimento na emissao; NAO significa recebimento automaticamente.
-- Status gravado ABERTO; vencido/a vencer sera DERIVADO usando data de referencia.
-- Vencimentos apos DATA_FIM sao validos: obrigacoes futuras originadas no historico.
-- NAO aumenta DimCalendario aqui. DW financeiro precisara ampliar datas para vencimentos
-- futuros ou tratar a data fora do horizonte explicitamente; nao perder parcelas no ETL.
-- Ultima parcela absorve residual monetario. Percentuais das condicoes em escala 0..100.
-- Identificadores baseados em Serie+NumeroNF+codigo da Filial, nao IDs gerados.
-- Sem alteracao de schema, sem movimentos de estoque, sem atualizacao de vendas.
-- Executar isoladamente apos o 23. Reexecucao bloqueada se houver titulos/parcelas.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Bad BIGINT=0,@NT BIGINT=0,@NP BIGINT=0,
 @Linhas BIGINT=0,@MovAntes BIGINT=0,@RecAntes BIGINT=0;
IF @@TRANCOUNT<>0 THROW 52400,'Execute fora de uma transacao preexistente.',1;
BEGIN TRY
 IF EXISTS(SELECT 1 FROM dbo.TituloReceber) OR EXISTS(SELECT 1 FROM dbo.TituloReceberParcela)
    THROW 52401,'Titulos/parcelas ja existem. Nao duplicar nem sobrescrever.',1;
 IF EXISTS(SELECT 1 FROM dbo.Recebimento) OR EXISTS(SELECT 1 FROM dbo.TituloReceberHistorico)
    THROW 52402,'Eventos financeiros preexistentes. Revisar sequencia.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Venda) THROW 52403,'Execute/valide o 23 primeiro.',1;
 IF OBJECT_ID('tempdb..#T24') IS NOT NULL DROP TABLE #T24;
 IF OBJECT_ID('tempdb..#P24') IS NOT NULL DROP TABLE #P24;
 IF OBJECT_ID('tempdb..#MT24') IS NOT NULL DROP TABLE #MT24;
 IF OBJECT_ID('tempdb..#MP24') IS NOT NULL DROP TABLE #MP24;
 DECLARE @Boleto INT=(SELECT FormaPagamentoID FROM dbo.FormaPagamento WHERE Codigo='BOLETO'),
    @Pix INT=(SELECT FormaPagamentoID FROM dbo.FormaPagamento WHERE Codigo='PIX'),
    @Banco INT=(SELECT BancoID FROM dbo.Banco WHERE CodigoBanco='901');
 IF @Boleto IS NULL OR @Pix IS NULL OR @Banco IS NULL
    THROW 52404,'Forma de pagamento/banco ficticio ausentes. Revisar 07.',1;
 RAISERROR('24 | 1/6 - Preparando obrigacoes vinculadas a vendas e NFs.',10,1) WITH NOWAIT;
 SELECT v.VendaID,v.NotaFiscalID,v.PedidoID,v.ClienteID,v.FilialID,n.DataEmissao,
    n.ValorTotal,p.CondicaoPagamentoID,
    CAST('TR'+RIGHT('000'+CONVERT(VARCHAR(3),n.Serie),3)+'-'+f.FilialCodigo+'-'+
         RIGHT('000000000'+CONVERT(VARCHAR(9),n.NumeroNF),9) AS VARCHAR(20)) COLLATE DATABASE_DEFAULT AS NumeroTitulo
 INTO #T24 FROM dbo.Venda v JOIN dbo.NotaFiscal n ON n.NotaFiscalID=v.NotaFiscalID
 JOIN dbo.Pedido p ON p.PedidoID=v.PedidoID JOIN dbo.Filial f ON f.FilialID=v.FilialID
 WHERE n.StatusNF='AUTORIZADA';
 CREATE UNIQUE CLUSTERED INDEX CX_T24 ON #T24(VendaID);
 CREATE UNIQUE INDEX UX_T24_Numero ON #T24(NumeroTitulo);
 SELECT @NT=COUNT_BIG(*) FROM #T24;
 IF @NT<>(SELECT COUNT_BIG(*) FROM dbo.Venda) THROW 52405,'Venda sem NF autorizada.',1;
 SELECT @Bad=COUNT_BIG(*) FROM #T24 t JOIN dbo.Venda v ON v.VendaID=t.VendaID
 JOIN dbo.NotaFiscal n ON n.NotaFiscalID=t.NotaFiscalID JOIN dbo.Pedido p ON p.PedidoID=t.PedidoID
 WHERE t.ValorTotal<=0 OR v.ValorLiquido+v.Impostos+v.Frete<>n.ValorTotal
    OR n.PedidoID<>v.PedidoID OR n.ClienteID<>v.ClienteID OR n.FilialID<>v.FilialID
    OR p.ClienteID<>v.ClienteID OR p.FilialID<>v.FilialID OR v.DataVenda<>n.DataEmissao OPTION(RECOMPILE);
 IF @Bad>0 THROW 52406,'Origem fiscal/comercial divergente ou sem valor financeiro positivo.',1;
 -- Condicao do pedido e snapshot da negociacao. Nao usar condicao atual do cliente.
 SELECT @Bad=COUNT_BIG(*) FROM (SELECT DISTINCT CondicaoPagamentoID FROM #T24) t
 LEFT JOIN dbo.CondicaoPagamento c ON c.CondicaoPagamentoID=t.CondicaoPagamentoID
 OUTER APPLY(SELECT COUNT(*) AS N,SUM(Percentual) AS P,MIN(NumeroParcela) AS PMin,MAX(NumeroParcela) AS PMax,
   MIN(PrazoDias) AS PrazoMin FROM dbo.CondicaoPagamentoParcela x WHERE x.CondicaoPagamentoID=t.CondicaoPagamentoID) a
 WHERE c.CondicaoPagamentoID IS NULL OR a.N<>c.QtdParcelas OR a.P<>100
    OR a.PMin<>1 OR a.PMax<>c.QtdParcelas OR a.PrazoMin<0 OPTION(RECOMPILE);
 IF @Bad>0 THROW 52407,'Condicao de pagamento com parcelas/percentuais invalidos.',1;
 RAISERROR('24 | 2/6 - Calculando parcelas e residual de centavos.',10,1) WITH NOWAIT;
 ;WITH b AS(
 SELECT t.VendaID,t.NumeroTitulo,t.DataEmissao,t.ValorTotal,cp.AVista,
    p.NumeroParcela,p.PrazoDias,cp.QtdParcelas,
    CAST(ROUND(t.ValorTotal*p.Percentual/100.0,2) AS DECIMAL(18,2)) AS ValorBase
 FROM #T24 t JOIN dbo.CondicaoPagamento cp ON cp.CondicaoPagamentoID=t.CondicaoPagamentoID
 JOIN dbo.CondicaoPagamentoParcela p ON p.CondicaoPagamentoID=t.CondicaoPagamentoID
 ),a AS(
 SELECT *,SUM(ValorBase) OVER(PARTITION BY VendaID ORDER BY NumeroParcela
    ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) AS Anteriores FROM b
 )
 SELECT VendaID,NumeroParcela,
    CAST(NumeroTitulo+'-'+RIGHT('000'+CONVERT(VARCHAR(3),NumeroParcela),3) AS VARCHAR(25)) COLLATE DATABASE_DEFAULT AS NumeroTituloParcela,
    DataEmissao,DATEADD(DAY,PrazoDias,DataEmissao) AS DataVencimento,
    CAST(CASE WHEN NumeroParcela=QtdParcelas THEN ValorTotal-ISNULL(Anteriores,0) ELSE ValorBase END AS DECIMAL(18,2)) AS ValorOriginal,
    CASE WHEN AVista=1 THEN @Pix ELSE @Boleto END AS FormaPagamentoID
 INTO #P24 FROM a OPTION(RECOMPILE);
 CREATE UNIQUE CLUSTERED INDEX CX_P24 ON #P24(VendaID,NumeroParcela);
 CREATE UNIQUE INDEX UX_P24_Numero ON #P24(NumeroTituloParcela);
 IF EXISTS(SELECT 1 FROM #P24 WHERE ValorOriginal<=0 OR DataVencimento<DataEmissao)
    THROW 52408,'Valor de parcela ou vencimento invalido.',1;
 SELECT @Bad=COUNT_BIG(*) FROM #T24 t LEFT JOIN(SELECT VendaID,SUM(ValorOriginal) AS Total FROM #P24 GROUP BY VendaID) p
 ON p.VendaID=t.VendaID WHERE p.VendaID IS NULL OR p.Total<>t.ValorTotal OPTION(RECOMPILE);
 IF @Bad>0 THROW 52409,'Soma das parcelas nao fecha com a NF.',1;
 SELECT @NP=COUNT_BIG(*) FROM #P24;
 CREATE TABLE #MT24(TituloReceberID BIGINT NOT NULL PRIMARY KEY,VendaID BIGINT NOT NULL UNIQUE);
 CREATE TABLE #MP24(TituloReceberParcelaID BIGINT NOT NULL PRIMARY KEY,DataEmissao DATE NOT NULL);
 SELECT @MovAntes=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao;
 SELECT @RecAntes=COUNT_BIG(*) FROM dbo.Recebimento;
 RAISERROR('24 | 3/6 - Inserindo titulos em transacao.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceber) OR EXISTS(SELECT 1 FROM dbo.TituloReceberParcela)
    THROW 52410,'Outra carga inseriu titulos durante preparacao.',1;
 INSERT dbo.TituloReceber(NumeroTitulo,ClienteID,VendaID,NotaFiscalID,PedidoID,FilialID,TipoTitulo,DataEmissao,ValorOriginal,CondicaoPagamentoID)
 OUTPUT inserted.TituloReceberID,inserted.VendaID INTO #MT24(TituloReceberID,VendaID)
 SELECT NumeroTitulo,ClienteID,VendaID,NotaFiscalID,PedidoID,FilialID,'NF',DataEmissao,ValorTotal,CondicaoPagamentoID
 FROM #T24 OPTION(RECOMPILE);
 RAISERROR('24 | 4/6 - Inserindo parcelas e eventos de criacao.',10,1) WITH NOWAIT;
 EXEC sys.sp_executesql N'
 INSERT dbo.TituloReceberParcela(TituloReceberID,NumeroParcela,NumeroTituloParcela,DataEmissao,DataVencimento,
   DataVencimentoOriginal,DataProrrogacao,ValorOriginal,ValorAtualizado,ValorPago,SaldoAberto,DataPagamento,
   StatusTitulo,FormaPagamentoID,BancoID,RenegociacaoOrigemID,RenegociacaoDestinoID)
 OUTPUT inserted.TituloReceberParcelaID,inserted.DataEmissao INTO #MP24(TituloReceberParcelaID,DataEmissao)
 SELECT m.TituloReceberID,p.NumeroParcela,p.NumeroTituloParcela,p.DataEmissao,p.DataVencimento,
   p.DataVencimento,NULL,p.ValorOriginal,p.ValorOriginal,0,p.ValorOriginal,NULL,''ABERTO'',p.FormaPagamentoID,
   @BancoID,NULL,NULL FROM #P24 p JOIN #MT24 m ON m.VendaID=p.VendaID OPTION(RECOMPILE);',N'@BancoID INT',@BancoID=@Banco;
 INSERT dbo.TituloReceberHistorico(TituloReceberParcelaID,DataEvento,TipoEvento,StatusAnterior,StatusNovo,
    DataVencimentoAnterior,DataVencimentoNovo,Observacao)
 SELECT p.TituloReceberParcelaID,p.DataEmissao,'CRIACAO',NULL,'ABERTO',NULL,p.DataVencimento,
    'Obrigacao original: sem recebimentos ou encargos nesta carga.'
 FROM dbo.TituloReceberParcela p JOIN #MP24 m ON m.TituloReceberParcelaID=p.TituloReceberParcelaID;
 RAISERROR('24 | 5/6 - Reconciliando NF, titulo, parcelas e saldos iniciais.',10,1) WITH NOWAIT;
 IF (SELECT COUNT_BIG(*) FROM dbo.TituloReceber)<>@NT OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)<>@NP
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberHistorico WHERE TipoEvento='CRIACAO')<>@NP
    THROW 52411,'Contagens de titulos, parcelas ou eventos divergentes.',1;
 SELECT @Bad=COUNT_BIG(*) FROM dbo.TituloReceber t JOIN dbo.NotaFiscal n ON n.NotaFiscalID=t.NotaFiscalID
 LEFT JOIN(SELECT TituloReceberID,SUM(ValorOriginal) AS Total FROM dbo.TituloReceberParcela GROUP BY TituloReceberID) a
 ON a.TituloReceberID=t.TituloReceberID WHERE a.TituloReceberID IS NULL OR a.Total<>t.ValorOriginal OR t.ValorOriginal<>n.ValorTotal OPTION(RECOMPILE);
 IF @Bad>0 THROW 52412,'Valores financeiros nao reconciliados.',1;
 IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela WHERE SaldoAberto<>ValorOriginal OR ValorAtualizado<>ValorOriginal
    OR ValorPago<>0 OR DataPagamento IS NOT NULL OR StatusTitulo<>'ABERTO' OR DataVencimento<>DataVencimentoOriginal)
    THROW 52413,'Saldo/status inicial inconsistente.',1;
 IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@MovAntes
 OR (SELECT COUNT_BIG(*) FROM dbo.Recebimento)<>@RecAntes
    THROW 52414,'Movimentos de estoque ou recebimentos alterados durante carga.',1;
 COMMIT;
 SET @Linhas=@NT+@NP+@NP;
 EXEC audit.usp_RegistrarExecucao '24_Insert_Receivables.sql','Obrigacoes originais e parcelas',@Inicio,'OK',@Linhas,NULL;
 RAISERROR('24 | 6/6 - COMMIT concluido. Nenhum recebimento gerado.',10,1) WITH NOWAIT;
 SELECT @NT AS Titulos,@NP AS Parcelas,@NP AS EventosCriacao,
    @MovAntes AS MovimentosEstoqueAntes,(SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao) AS MovimentosEstoqueDepois;
 DROP TABLE #T24; DROP TABLE #P24; DROP TABLE #MT24; DROP TABLE #MP24;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#T24') IS NOT NULL DROP TABLE #T24;
 IF OBJECT_ID('tempdb..#P24') IS NOT NULL DROP TABLE #P24;
 IF OBJECT_ID('tempdb..#MT24') IS NOT NULL DROP TABLE #MT24;
 IF OBJECT_ID('tempdb..#MP24') IS NOT NULL DROP TABLE #MP24;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '24_Insert_Receivables.sql','Obrigacoes originais e parcelas',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT COUNT_BIG(*) AS Titulos,SUM(ValorOriginal) AS ValorOriginalTitulos FROM dbo.TituloReceber;
SELECT COUNT_BIG(*) AS Parcelas,SUM(ValorOriginal) AS ValorOriginalParcelas,SUM(SaldoAberto) AS SaldoInicial,
    MIN(DataVencimento) AS PrimeiroVencimento,MAX(DataVencimento) AS UltimoVencimento FROM dbo.TituloReceberParcela;
SELECT c.CondicaoCodigo,COUNT_BIG(*) AS Parcelas,SUM(p.ValorOriginal) AS ValorOriginal
FROM dbo.TituloReceberParcela p JOIN dbo.TituloReceber t ON t.TituloReceberID=p.TituloReceberID
JOIN dbo.CondicaoPagamento c ON c.CondicaoPagamentoID=t.CondicaoPagamentoID GROUP BY c.CondicaoCodigo ORDER BY c.CondicaoCodigo;
-- DIAGNOSTICO PROVISORIO: ainda NAO existe historico de pagamentos; nao interpretar como inadimplencia final.
DECLARE @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA'));
SELECT @Ref AS DataReferencia,
    SUM(p.SaldoAberto) AS CarteiraAntesDosRecebimentos,
    SUM(CASE WHEN p.DataVencimento<@Ref THEN p.SaldoAberto ELSE 0 END) AS VencidoAntesDosRecebimentos,
    SUM(CASE WHEN p.DataVencimento>=@Ref THEN p.SaldoAberto ELSE 0 END) AS AVencerAntesDosRecebimentos
FROM dbo.TituloReceberParcela p WHERE p.DataEmissao<=@Ref;
SELECT 'Parcelas com total divergente do titulo' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.TituloReceber t
LEFT JOIN(SELECT TituloReceberID,SUM(ValorOriginal) AS Total FROM dbo.TituloReceberParcela GROUP BY TituloReceberID) p ON p.TituloReceberID=t.TituloReceberID
WHERE p.TituloReceberID IS NULL OR p.Total<>t.ValorOriginal
UNION ALL SELECT 'Titulo diferente do valor fiscal',COUNT_BIG(*) FROM dbo.TituloReceber t JOIN dbo.NotaFiscal n ON n.NotaFiscalID=t.NotaFiscalID WHERE t.ValorOriginal<>n.ValorTotal
UNION ALL SELECT 'Vencimento anterior a emissao',COUNT_BIG(*) FROM dbo.TituloReceberParcela WHERE DataVencimento<DataEmissao
UNION ALL SELECT 'Recebimentos indevidos nesta etapa',COUNT_BIG(*) FROM dbo.Recebimento;
GO

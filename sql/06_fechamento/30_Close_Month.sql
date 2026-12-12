-- 30_Close_Month.sql | GuardianEPI | REVISAO 1 COMPLETA | SQL Server
-- FECHAMENTO GERENCIAL/OPERACIONAL; nao fechamento contabil, fiscal ou bancario.
-- Competencia = EOMONTH(DATA_REFERENCIA); exige DATA_REFERENCIA ser ultimo dia do mes <=DATA_FIM.
-- Data configurada atual: esperado 31/10/2026. Nao muda parametros nem fontes.
-- Cria 4 tabelas dbo.FechamentoMensal*: cabecalho, metricas, testes, snapshots JSON.
-- Registra carteira por parcela, estoque por produto/deposito, entregas e creditos.
-- Reconstrucao historica: original - principal - perdas - abatimentos ate a referencia.
-- Creditos comerciais nao sao pagamento, nao sao caixa, nao reduzem carteira de novo.
-- Status FECHADO_COM_RESSALVAS permite triagem/creditos pendentes, sem esconde-los.
-- Erros de integridade bloqueiam; avisos sao persistidos.
-- Escopo temporal/funcional limitado aos eventos implementados em 24..29B.
-- Nao cobre reembolsos, estornos, recuperacao de perdas, uso de creditos ou novas renegociacoes.
-- OTIF por NF com flag sintetica (nao pedido/item). Denominador: previsao <= referencia.
-- Saldo de estoque fisico inclui quarentena. Quantidades nao sao somadas entre produtos.
-- Valor de movimentos de estoque NAO e valoracao contabil certificada.
-- Nao ha bloqueio de periodo nas tabelas OLTP: futuras alteracoes retroativas sao possiveis.
-- Snapshot nao e atualizado por esta rotina; reexecucao da mesma referencia e bloqueada.
-- Nao garante imutabilidade contra administradores/UPDATE manual; governanca/permissoes futuras.
-- Execute isoladamente e com backup. Locks de leitura sao mantidos ate COMMIT.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
IF @@TRANCOUNT<>0 THROW 53000,'Execute fora de transacao preexistente.',1;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Ref DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA')),
 @Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),@Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
 @InicioMes DATE,@ID BIGINT,@Linhas BIGINT=0,@Status VARCHAR(25),@Lock BIGINT,@App INT;
BEGIN TRY
 IF @Ref IS NULL OR @Fim IS NULL OR @Seed IS NULL OR @Ref>@Fim OR @Ref<>EOMONTH(@Ref)
 THROW 53001,'Referencia deve ser fim de mes, nao posterior a DATA_FIM; seed obrigatoria.',1;
 SET @InicioMes=DATEFROMPARTS(YEAR(@Ref),MONTH(@Ref),1);
 RAISERROR('30 | 1/6 - Verificando dependencias e estabilizando leitura.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 EXEC @App=sys.sp_getapplock @Resource='GuardianEPI_FechamentoMensal',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=0;
 IF @App<0 THROW 53002,'Outro fechamento esta em execucao.',1;
 DECLARE @Tabela SYSNAME,@Q NVARCHAR(MAX);
 DECLARE fontes CURSOR LOCAL FAST_FORWARD FOR SELECT T FROM(VALUES
 ('TituloReceber'),('TituloReceberParcela'),('TituloReceberHistorico'),('Recebimento'),('TituloReceberPerda'),
 ('Devolucao'),('DevolucaoItem'),('DevolucaoAjusteFinanceiro'),('EstoqueMovimentacao'),('Deposito'),('Entrega'),('NotaFiscal'))v(T) ORDER BY T;
 OPEN fontes; FETCH NEXT FROM fontes INTO @Tabela;
 WHILE @@FETCH_STATUS=0
 BEGIN
 IF OBJECT_ID('dbo.'+@Tabela,'U') IS NULL THROW 53003,'Dependencia ausente. Execute ate o 29B antes do fechamento.',1;
 SET @Q=N'SELECT @N=COUNT_BIG(*) FROM dbo.'+QUOTENAME(@Tabela)+N' WITH(TABLOCK,HOLDLOCK);';
 EXEC sys.sp_executesql @Q,N'@N BIGINT OUTPUT',@Lock OUTPUT;
 FETCH NEXT FROM fontes INTO @Tabela;
 END;
 CLOSE fontes; DEALLOCATE fontes;
 IF OBJECT_ID('dbo.FechamentoMensal','U') IS NULL
 BEGIN
 IF OBJECT_ID('dbo.FechamentoMensalMetrica') IS NOT NULL OR OBJECT_ID('dbo.FechamentoMensalValidacao') IS NOT NULL
 OR OBJECT_ID('dbo.FechamentoMensalSnapshot') IS NOT NULL THROW 53004,'Estrutura parcial de fechamento: revisar.',1;
 EXEC sys.sp_executesql N'
 CREATE TABLE dbo.FechamentoMensal(
 FechamentoMensalID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_FechamentoMensal PRIMARY KEY,
 DataReferencia DATE NOT NULL CONSTRAINT UQ_FechamentoMensal_Ref UNIQUE,
 InicioCompetencia DATE NOT NULL,StatusFechamento VARCHAR(25) NOT NULL,Seed INT NOT NULL,
 VersaoScript VARCHAR(20) NOT NULL,Observacao VARCHAR(300) NOT NULL,
 DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_FechamentoMensal_Data DEFAULT SYSDATETIME(),
 CONSTRAINT CK_FechamentoMensal_Status CHECK(StatusFechamento IN(''FECHADO'',''FECHADO_COM_RESSALVAS'')));
 CREATE TABLE dbo.FechamentoMensalMetrica(
 FechamentoMensalID BIGINT NOT NULL,Metrica VARCHAR(100) NOT NULL,Valor DECIMAL(38,4) NOT NULL,
 CONSTRAINT PK_FechamentoMensalMetrica PRIMARY KEY(FechamentoMensalID,Metrica),
 CONSTRAINT FK_FechamentoMensalMetrica FOREIGN KEY(FechamentoMensalID) REFERENCES dbo.FechamentoMensal(FechamentoMensalID));
 CREATE TABLE dbo.FechamentoMensalValidacao(
 FechamentoMensalID BIGINT NOT NULL,Regra VARCHAR(150) NOT NULL,Severidade VARCHAR(10) NOT NULL,Ocorrencias BIGINT NOT NULL,
 CONSTRAINT PK_FechamentoMensalValidacao PRIMARY KEY(FechamentoMensalID,Regra),
 CONSTRAINT FK_FechamentoMensalValidacao FOREIGN KEY(FechamentoMensalID) REFERENCES dbo.FechamentoMensal(FechamentoMensalID));
 CREATE TABLE dbo.FechamentoMensalSnapshot(
 FechamentoMensalID BIGINT NOT NULL,Tipo VARCHAR(20) NOT NULL,Chave VARCHAR(100) NOT NULL,Conteudo NVARCHAR(MAX) NOT NULL,
 CONSTRAINT PK_FechamentoMensalSnapshot PRIMARY KEY(FechamentoMensalID,Tipo,Chave),
 CONSTRAINT FK_FechamentoMensalSnapshot FOREIGN KEY(FechamentoMensalID) REFERENCES dbo.FechamentoMensal(FechamentoMensalID),
 CONSTRAINT CK_FechamentoMensalSnapshot_JSON CHECK(ISJSON(Conteudo)=1));';
 END;
 DECLARE @SQL NVARCHAR(MAX)=N'
IF EXISTS(SELECT 1 FROM dbo.FechamentoMensal WHERE DataReferencia=@Ref)
 THROW 53005,''Competencia ja fechada. Nao sobrescrever; revisao/reabertura exige rotina propria.'',1;
CREATE TABLE #V(Regra VARCHAR(150) NOT NULL,Severidade VARCHAR(10) NOT NULL,Ocorrencias BIGINT NOT NULL);
CREATE TABLE #M(Metrica VARCHAR(100) NOT NULL PRIMARY KEY,Valor DECIMAL(38,4) NOT NULL);
RAISERROR(''30 | 2/6 - Reconstruindo carteira por evento e vencimento historico.'',10,1) WITH NOWAIT;
;WITH r AS(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Principal FROM dbo.Recebimento
 WHERE StatusRecebimento=''EFETIVADO'' AND TipoEvento=''PAGAMENTO'' AND DataRecebimento<=@Ref GROUP BY TituloReceberParcelaID
),l AS(
 SELECT TituloReceberParcelaID,SUM(ValorPerda) AS Perda FROM dbo.TituloReceberPerda
 WHERE DataPerda<=@Ref GROUP BY TituloReceberParcelaID
),a AS(
 SELECT TituloReceberParcelaID,SUM(Valor) AS Abatimento FROM dbo.DevolucaoAjusteFinanceiro
 WHERE TipoAjuste=''ABATIMENTO'' AND DataEvento<=@Ref GROUP BY TituloReceberParcelaID
)
SELECT p.TituloReceberParcelaID,p.TituloReceberID,t.ClienteID,t.FilialID,p.DataEmissao,p.ValorOriginal,
 ISNULL(r.Principal,0) AS PrincipalLiquidado,ISNULL(l.Perda,0) AS Perda,ISNULL(a.Abatimento,0) AS Abatimento,
 p.ValorOriginal-ISNULL(r.Principal,0)-ISNULL(l.Perda,0)-ISNULL(a.Abatimento,0) AS Saldo,
 COALESCE(h.DataVencimentoNovo,p.DataVencimentoOriginal) AS VencimentoContratual,p.DataVencimentoOriginal
INTO #C FROM dbo.TituloReceberParcela p JOIN dbo.TituloReceber t ON t.TituloReceberID=p.TituloReceberID
LEFT JOIN r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
LEFT JOIN l ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
LEFT JOIN a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID
OUTER APPLY(SELECT TOP(1) DataVencimentoNovo FROM dbo.TituloReceberHistorico h
 WHERE h.TituloReceberParcelaID=p.TituloReceberParcelaID AND h.TipoEvento=''PRORROGACAO'' AND h.DataEvento<=@Ref
 ORDER BY h.DataEvento DESC,h.TituloReceberHistoricoID DESC) h
WHERE p.DataEmissao<=@Ref;
CREATE UNIQUE CLUSTERED INDEX CX_C ON #C(TituloReceberParcelaID);
DECLARE @Abertura DECIMAL(38,2),@Emissoes DECIMAL(38,2),@Principal DECIMAL(38,2),@Perda DECIMAL(38,2),
 @Abate DECIMAL(38,2),@Final DECIMAL(38,2),@Creditos DECIMAL(38,2),@Quarentena DECIMAL(38,2);
SELECT @Abertura=ISNULL(SUM(ValorOriginal),0) FROM dbo.TituloReceberParcela WHERE DataEmissao<@InicioMes;
SELECT @Abertura=@Abertura-ISNULL(SUM(ValorRecebido),0) FROM dbo.Recebimento
WHERE TipoEvento=''PAGAMENTO'' AND StatusRecebimento=''EFETIVADO'' AND DataRecebimento<@InicioMes;
SELECT @Abertura=@Abertura-ISNULL(SUM(ValorPerda),0) FROM dbo.TituloReceberPerda WHERE DataPerda<@InicioMes;
SELECT @Abertura=@Abertura-ISNULL(SUM(Valor),0) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''ABATIMENTO'' AND DataEvento<@InicioMes;
SELECT @Emissoes=ISNULL(SUM(ValorOriginal),0) FROM dbo.TituloReceberParcela WHERE DataEmissao BETWEEN @InicioMes AND @Ref;
SELECT @Principal=ISNULL(SUM(ValorRecebido),0) FROM dbo.Recebimento WHERE TipoEvento=''PAGAMENTO''
AND StatusRecebimento=''EFETIVADO'' AND DataRecebimento BETWEEN @InicioMes AND @Ref;
SELECT @Perda=ISNULL(SUM(ValorPerda),0) FROM dbo.TituloReceberPerda WHERE DataPerda BETWEEN @InicioMes AND @Ref;
SELECT @Abate=ISNULL(SUM(Valor),0) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''ABATIMENTO'' AND DataEvento BETWEEN @InicioMes AND @Ref;
SELECT @Final=ISNULL(SUM(Saldo),0) FROM #C;
INSERT #M VALUES(''Carteira_Abertura'',@Abertura),(''Principal_Emitido_Mes'',@Emissoes),(''Principal_Liquidado_Mes'',@Principal),
(''Perdas_Mes'',@Perda),(''Abatimentos_Devolucao_Mes'',@Abate),(''Carteira_Final'',@Final),
(''Diferenca_Ponte_Carteira'',@Abertura+@Emissoes-@Principal-@Perda-@Abate-@Final);
INSERT #M SELECT ''Carteira_Vencida'',ISNULL(SUM(CASE WHEN VencimentoContratual<@Ref THEN Saldo ELSE 0 END),0) FROM #C;
INSERT #M SELECT ''Carteira_AVencer'',ISNULL(SUM(CASE WHEN VencimentoContratual>=@Ref THEN Saldo ELSE 0 END),0) FROM #C;
INSERT #M SELECT ''Parcelas_Emitidas'',COUNT_BIG(*) FROM #C;
INSERT #M SELECT ''Parcelas_90Mais_Contratual'',COUNT_BIG(*) FROM #C WHERE Saldo>0 AND DATEDIFF(DAY,VencimentoContratual,@Ref)>90;
INSERT #M SELECT ''Parcelas_90Mais_Original'',COUNT_BIG(*) FROM #C WHERE Saldo>0 AND DATEDIFF(DAY,DataVencimentoOriginal,@Ref)>90;
INSERT #M SELECT ''Saldo_90Mais_Contratual'',ISNULL(SUM(Saldo),0) FROM #C WHERE Saldo>0 AND DATEDIFF(DAY,VencimentoContratual,@Ref)>90;
INSERT #M SELECT ''Descontos_Mes'',ISNULL(SUM(DescontoFinanceiro),0) FROM dbo.Recebimento WHERE StatusRecebimento=''EFETIVADO'' AND TipoEvento=''PAGAMENTO'' AND DataRecebimento BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''Juros_Mes'',ISNULL(SUM(Juros),0) FROM dbo.Recebimento WHERE StatusRecebimento=''EFETIVADO'' AND TipoEvento=''PAGAMENTO'' AND DataRecebimento BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''Multas_Mes'',ISNULL(SUM(Multa),0) FROM dbo.Recebimento WHERE StatusRecebimento=''EFETIVADO'' AND TipoEvento=''PAGAMENTO'' AND DataRecebimento BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''Caixa_Recebido_Mes'',ISNULL(SUM(ValorLiquidoRecebido),0) FROM dbo.Recebimento WHERE StatusRecebimento=''EFETIVADO'' AND TipoEvento=''PAGAMENTO'' AND DataRecebimento BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''NF_Autorizadas_Mes'',COUNT_BIG(*) FROM dbo.NotaFiscal WHERE StatusNF=''AUTORIZADA'' AND DataEmissao BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''Valor_NF_Autorizadas_Mes'',ISNULL(SUM(ValorTotal),0) FROM dbo.NotaFiscal WHERE StatusNF=''AUTORIZADA'' AND DataEmissao BETWEEN @InicioMes AND @Ref;
INSERT #M SELECT ''Valor_Devolvido_Mes'',ISNULL(SUM(ValorDevolucao),0) FROM dbo.Devolucao WHERE StatusDevolucao=''RECEBIDA'' AND DataDevolucao BETWEEN @InicioMes AND @Ref;
SELECT @Creditos=ISNULL(SUM(Valor),0) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''CREDITO_PENDENTE'' AND DataEvento<=@Ref;
INSERT #M VALUES(''Credito_Comercial_Pendente_Acumulado'',@Creditos);
RAISERROR(''30 | 3/6 - Consolidando estoque e entregas.'',10,1) WITH NOWAIT;
SELECT m.FilialID,m.DepositoID,m.ProdutoID,dp.TipoDeposito,SUM(m.Quantidade) AS SaldoQuantidade,
 SUM(m.ValorMovimentacao) AS ValorLiquidoMovimentos
INTO #E FROM dbo.EstoqueMovimentacao m JOIN dbo.Deposito dp ON dp.DepositoID=m.DepositoID
WHERE m.DataMovimentacao<=@Ref GROUP BY m.FilialID,m.DepositoID,m.ProdutoID,dp.TipoDeposito;
-- ValorLiquidoMovimentos e soma de custos assinados; NAO e valoracao contabil/CPC.
-- Quantidades permanecem por produto; NAO somar unidades heterogeneas no painel.
SELECT @Quarentena=ISNULL(SUM(ValorLiquidoMovimentos),0) FROM #E WHERE TipoDeposito=''QUARENTENA'';
INSERT #M VALUES(''CustoLiquido_Movimentos_Quarentena'',@Quarentena);
SELECT e.EntregaID,e.NotaFiscalID,e.PedidoID,e.DataExpedicao,e.DataPrevistaEntrega,
 CASE WHEN e.DataEntrega<=@Ref THEN e.DataEntrega END AS DataEntrega,
 CASE WHEN e.DataEntrega<=@Ref THEN e.EntregaCompleta END AS EntregaCompleta
INTO #L FROM dbo.Entrega e JOIN dbo.NotaFiscal nf ON nf.NotaFiscalID=e.NotaFiscalID
WHERE nf.DataEmissao<=@Ref;
UPDATE #L SET DataExpedicao=NULL WHERE DataExpedicao>@Ref;
INSERT #M SELECT ''OTIF_NF_Denominador'',COUNT_BIG(*) FROM #L WHERE DataPrevistaEntrega<=@Ref;
INSERT #M SELECT ''OTIF_NF_Numerador'',COUNT_BIG(*) FROM #L WHERE DataPrevistaEntrega<=@Ref AND DataEntrega<=DataPrevistaEntrega AND EntregaCompleta=1;
INSERT #M SELECT ''OTIF_NF_Perc'',ISNULL(CAST(100.0*SUM(CASE WHEN DataEntrega<=DataPrevistaEntrega AND EntregaCompleta=1 THEN CONVERT(BIGINT,1) ELSE 0 END)/NULLIF(COUNT_BIG(*),0) AS DECIMAL(18,4)),0)
FROM #L WHERE DataPrevistaEntrega<=@Ref;
RAISERROR(''30 | 4/6 - Aplicando testes bloqueantes e ressalvas.'',10,1) WITH NOWAIT;
INSERT #V SELECT ''Ponte mensal da carteira'',''ERRO'',CASE WHEN @Abertura+@Emissoes-@Principal-@Perda-@Abate=@Final THEN 0 ELSE 1 END;
INSERT #V SELECT ''Saldo historico negativo'',''ERRO'',COUNT_BIG(*) FROM #C WHERE Saldo<0;
INSERT #V SELECT ''Reconstrucao atual difere de saldo persistido'',''ERRO'',COUNT_BIG(*) FROM #C c JOIN dbo.TituloReceberParcela p
ON p.TituloReceberParcelaID=c.TituloReceberParcelaID WHERE @Ref=@Fim AND (c.Saldo<>p.SaldoAberto OR c.PrincipalLiquidado<>p.ValorPago);
INSERT #V SELECT ''Recebimento nao suportado pelo fechamento'',''ERRO'',COUNT_BIG(*) FROM dbo.Recebimento WHERE DataRecebimento<=@Ref AND (TipoEvento<>''PAGAMENTO'' OR StatusRecebimento<>''EFETIVADO'');
INSERT #V SELECT ''Pagamento anterior a emissao'',''ERRO'',COUNT_BIG(*) FROM dbo.Recebimento r JOIN dbo.TituloReceberParcela p ON p.TituloReceberParcelaID=r.TituloReceberParcelaID
WHERE r.DataRecebimento<=@Ref AND r.DataRecebimento<p.DataEmissao;
INSERT #V SELECT ''Caixa calculado divergente'',''ERRO'',COUNT_BIG(*) FROM dbo.Recebimento WHERE DataRecebimento<=@Ref
AND ValorLiquidoRecebido<>ValorRecebido-DescontoFinanceiro+Juros+Multa;
INSERT #V SELECT ''Devolucao diverge de itens ou ajustes'',''ERRO'',COUNT_BIG(*) FROM dbo.Devolucao dv
OUTER APPLY(SELECT SUM(ValorTotal) AS V FROM dbo.DevolucaoItem i WHERE i.DevolucaoID=dv.DevolucaoID) i
OUTER APPLY(SELECT SUM(Valor) AS V FROM dbo.DevolucaoAjusteFinanceiro a WHERE a.DevolucaoID=dv.DevolucaoID AND a.DataEvento<=@Ref) a
WHERE dv.DataDevolucao<=@Ref AND (dv.StatusDevolucao<>''RECEBIDA'' OR dv.ValorDevolucao<>ISNULL(i.V,0) OR dv.ValorDevolucao<>ISNULL(a.V,0));
INSERT #V SELECT ''Ajuste anterior a devolucao'',''ERRO'',COUNT_BIG(*) FROM dbo.DevolucaoAjusteFinanceiro a JOIN dbo.Devolucao dv ON dv.DevolucaoID=a.DevolucaoID
WHERE a.DataEvento<=@Ref AND a.DataEvento<dv.DataDevolucao;
INSERT #V SELECT ''Abatimento ligado a outra NF'',''ERRO'',COUNT_BIG(*) FROM dbo.DevolucaoAjusteFinanceiro a
JOIN dbo.TituloReceberParcela p ON p.TituloReceberParcelaID=a.TituloReceberParcelaID JOIN dbo.TituloReceber t ON t.TituloReceberID=p.TituloReceberID
JOIN dbo.Devolucao dv ON dv.DevolucaoID=a.DevolucaoID WHERE a.DataEvento<=@Ref AND a.TipoAjuste=''ABATIMENTO'' AND t.NotaFiscalID<>dv.NotaFiscalOriginalID;
INSERT #V SELECT ''Entrega anterior a expedicao'',''ERRO'',COUNT_BIG(*) FROM #L WHERE DataEntrega<DataExpedicao;
INSERT #V SELECT ''Mais de uma entrega por NF'',''ERRO'',COUNT_BIG(*) FROM(SELECT NotaFiscalID FROM #L GROUP BY NotaFiscalID HAVING COUNT_BIG(*)>1)x;
INSERT #V SELECT ''Credito comercial aguardando validacao'',''AVISO'',COUNT_BIG(*) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''CREDITO_PENDENTE'' AND DataEvento<=@Ref;
INSERT #V SELECT ''Devolucoes aguardando triagem'',''AVISO'',COUNT_BIG(*) FROM dbo.Devolucao WHERE StatusDevolucao=''RECEBIDA'' AND DataDevolucao<=@Ref;
INSERT #V SELECT ''Posicoes fisicas negativas'',''AVISO'',COUNT_BIG(*) FROM #E WHERE SaldoQuantidade<0;
INSERT #V SELECT ''Estoque fisico em quarentena'',''AVISO'',COUNT_BIG(*) FROM #E WHERE TipoDeposito=''QUARENTENA'' AND SaldoQuantidade<>0;
INSERT #V SELECT ''OTIF sem populacao elegivel'',''AVISO'',CASE WHEN EXISTS(SELECT 1 FROM #L WHERE DataPrevistaEntrega<=@Ref) THEN 0 ELSE 1 END;
-- Meta de aging e criterio de cenario, nao alterar dados para passar.
INSERT #V SELECT ''Meta 3 a 5 por cento: aging contratual acima de 90 dias'',''AVISO'',
 CASE WHEN COUNT_BIG(*)=0 THEN 1 WHEN 100.0*SUM(CASE WHEN Saldo>0 AND DATEDIFF(DAY,VencimentoContratual,@Ref)>90 THEN CONVERT(BIGINT,1) ELSE 0 END)/COUNT_BIG(*) BETWEEN 3 AND 5 THEN 0 ELSE 1 END FROM #C;
IF EXISTS(SELECT 1 FROM #V WHERE Severidade=''ERRO'' AND Ocorrencias>0)
BEGIN
 SELECT * FROM #V ORDER BY Severidade,Regra;
 THROW 53006,''Fechamento bloqueado: testes de integridade com erro. Nenhum snapshot persistido.'',1;
END;
SET @Status=CASE WHEN EXISTS(SELECT 1 FROM #V WHERE Severidade=''AVISO'' AND Ocorrencias>0)
THEN ''FECHADO_COM_RESSALVAS'' ELSE ''FECHADO'' END;
RAISERROR(''30 | 5/6 - Persistindo fechamento e snapshots imutaveis por rotina.'',10,1) WITH NOWAIT;
INSERT dbo.FechamentoMensal(DataReferencia,InicioCompetencia,StatusFechamento,Seed,VersaoScript,Observacao)
VALUES(@Ref,@InicioMes,@Status,@Seed,''30_R1'',''Fechamento gerencial operacional; nao bloqueia lancamentos posteriores nas fontes.'');
SET @ID=CONVERT(BIGINT,SCOPE_IDENTITY());
INSERT dbo.FechamentoMensalMetrica SELECT @ID,Metrica,Valor FROM #M;
INSERT dbo.FechamentoMensalValidacao SELECT @ID,Regra,Severidade,Ocorrencias FROM #V;
INSERT dbo.FechamentoMensalSnapshot(FechamentoMensalID,Tipo,Chave,Conteudo)
SELECT @ID,''PARCELA'',CONVERT(VARCHAR(100),c.TituloReceberParcelaID),
 (SELECT c.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) FROM #C c;
INSERT dbo.FechamentoMensalSnapshot(FechamentoMensalID,Tipo,Chave,Conteudo)
SELECT @ID,''ESTOQUE'',CONCAT(e.FilialID,'':'',e.DepositoID,'':'',e.ProdutoID),
 (SELECT e.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) FROM #E e;
INSERT dbo.FechamentoMensalSnapshot(FechamentoMensalID,Tipo,Chave,Conteudo)
SELECT @ID,''ENTREGA'',CONVERT(VARCHAR(100),l.EntregaID),
 (SELECT l.* FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) FROM #L l;
INSERT dbo.FechamentoMensalSnapshot(FechamentoMensalID,Tipo,Chave,Conteudo)
SELECT @ID,''CREDITO'',CONVERT(VARCHAR(100),a.DevolucaoAjusteFinanceiroID),
 (SELECT a.DevolucaoAjusteFinanceiroID,a.DevolucaoID,dv.ClienteID,a.DataEvento,a.Valor,a.Observacao FOR JSON PATH,WITHOUT_ARRAY_WRAPPER)
FROM dbo.DevolucaoAjusteFinanceiro a JOIN dbo.Devolucao dv ON dv.DevolucaoID=a.DevolucaoID
WHERE a.TipoAjuste=''CREDITO_PENDENTE'' AND a.DataEvento<=@Ref;
SELECT @Linhas=COUNT_BIG(*) FROM dbo.FechamentoMensalSnapshot WHERE FechamentoMensalID=@ID;
';
 EXEC sys.sp_executesql @SQL,N'@Ref DATE,@Fim DATE,@InicioMes DATE,@Seed INT,@ID BIGINT OUTPUT,@Linhas BIGINT OUTPUT,@Status VARCHAR(25) OUTPUT',@Ref,@Fim,@InicioMes,@Seed,@ID OUTPUT,@Linhas OUTPUT,@Status OUTPUT;

 EXEC audit.usp_RegistrarExecucao '30_Close_Month.sql','Fechamento gerencial mensal',@Inicio,'OK',@Linhas,NULL;
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 BEGIN TRY
 EXEC audit.usp_RegistrarExecucao '30_Close_Month.sql','Fechamento gerencial mensal',@Inicio,'FALHA',0,@Erro;
 END TRY
 BEGIN CATCH
 PRINT ERROR_MESSAGE();
 END CATCH;
 THROW;
END CATCH;
RAISERROR('30 | 6/6 - Fechamento persistido. Confira as ressalvas.',10,1) WITH NOWAIT;
DECLARE @Rel NVARCHAR(MAX)=N'
SELECT * FROM dbo.FechamentoMensal WHERE FechamentoMensalID=@ID;
SELECT Metrica,Valor FROM dbo.FechamentoMensalMetrica WHERE FechamentoMensalID=@ID ORDER BY Metrica;
SELECT Severidade,Regra,Ocorrencias FROM dbo.FechamentoMensalValidacao WHERE FechamentoMensalID=@ID ORDER BY Severidade,Regra;
SELECT Tipo,COUNT_BIG(*) AS RegistrosSnapshot FROM dbo.FechamentoMensalSnapshot WHERE FechamentoMensalID=@ID GROUP BY Tipo;
';
EXEC sys.sp_executesql @Rel,N'@ID BIGINT',@ID;
GO

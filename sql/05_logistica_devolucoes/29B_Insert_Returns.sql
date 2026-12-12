-- 29B_Insert_Returns.sql | GuardianEPI | REVISAO 1 COMPLETA
-- Base: esquema exportado no 29A, 99 partes, corte 31/10/2026.
-- Simulacao operacional, nao emissor de documento fiscal nem regra tributaria.
-- ESCOPO: cerca de 2% das NFs elegiveis, UMA LINHA FISCAL INTEIRA por NF.
-- Sem frete/impostos adicionais, sem alterar NF ou venda original.
-- Apenas entregas completas recebidas. Exclui NFs com perdas registradas (reversao pendente).
-- Data apos entrega+7 dias e apos TODOS os eventos financeiros da NF, dentro do corte.
-- Estado fisico RECEBIDA (nao CONCLUIDA): material em QUARENTENA, sem liberar revenda.
-- CRIA motivo DEV29 e depositos Q29<FilialID> (TipoDeposito=QUARENTENA).
-- Posicao de estoque fn_EstoquePosicao inclui esses depositos: disponivel para venda
-- deve EXCLUIR TipoDeposito=QUARENTENA. Nao confundir saldo fisico com disponivel.
-- CRIA dbo.DevolucaoAjusteFinanceiro: ABATIMENTO de saldo e CREDITO_PENDENTE residual.
-- Credito e nominal comercial para validacao, nao obrigacao de reembolso autorizada.
-- Abatimento prioriza parcelas mais antigas da MESMA NF; nao cruza clientes/NFs.
-- ValorPago e DataPagamento intactos. Sem Recebimento ficticio e sem caixa.
-- Status CANCELADO = saldo encerrado por abatimento; nao cancela NF nem pagamentos anteriores.
-- Historico BAIXA distingue motivo pela observacao e ledger financeiro.
-- Original=ValorPago+Perdas+AbatimentosDevolucao+SaldoAberto.
-- HISTORICO: deduzir perdas e abatimentos apenas desde suas datas. Credito pendente
-- NAO e deduzido de carteira novamente. Consultas antigas devem ser atualizadas.
-- Recuperacao de perdas, estornos, reembolsos, trocas e triagem posterior NAO implementados.
-- Transacao unica (DDL/cadastros/carga/log). Execute isoladamente; ha locks de tabela.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET FORCEPLAN OFF;
IF @@TRANCOUNT<>0 THROW 52900,'Execute fora de transacao preexistente.',1;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
 @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),@Taxa DECIMAL(9,6)=0.02,
 @N BIGINT=0,@Total DECIMAL(38,2)=0,@Abatido DECIMAL(38,2)=0,@Credito DECIMAL(38,2)=0,
 @SaldoAntes DECIMAL(38,2),@SaldoDepois DECIMAL(38,2),@Parcelas BIGINT,@MovAntes BIGINT,@Lock BIGINT;
BEGIN TRY
 IF @Fim IS NULL OR @Seed IS NULL THROW 52901,'Seed/corte invalidos.',1;
 RAISERROR('29B | 1/6 - Bloqueando carga e preparando ledger de ajustes.',10,1) WITH NOWAIT;
 BEGIN TRANSACTION;
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Devolucao WITH(TABLOCKX,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.DevolucaoItem WITH(TABLOCKX,HOLDLOCK);
 SELECT @Parcelas=COUNT_BIG(*),@SaldoAntes=SUM(SaldoAberto) FROM dbo.TituloReceberParcela WITH(TABLOCKX,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.TituloReceberHistorico WITH(TABLOCKX,HOLDLOCK);
 SELECT @MovAntes=COUNT_BIG(*) FROM dbo.EstoqueMovimentacao WITH(TABLOCKX,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Recebimento WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.TituloReceberPerda WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Entrega WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.NotaFiscal WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.NotaFiscalItem WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.VendaItem WITH(TABLOCK,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.Deposito WITH(TABLOCKX,HOLDLOCK);
 SELECT @Lock=COUNT_BIG(*) FROM dbo.MotivoDevolucao WITH(TABLOCKX,HOLDLOCK);
 IF OBJECT_ID('dbo.DevolucaoAjusteFinanceiro') IS NOT NULL
 THROW 52902,'Ledger de devolucoes ja existe; reexecucao bloqueada.',1;
 IF EXISTS(SELECT 1 FROM sys.triggers WHERE is_disabled=0 AND parent_id IN(
 OBJECT_ID('dbo.Devolucao'),OBJECT_ID('dbo.DevolucaoItem'),OBJECT_ID('dbo.TituloReceberParcela'),
 OBJECT_ID('dbo.TituloReceberHistorico'),OBJECT_ID('dbo.EstoqueMovimentacao'),OBJECT_ID('dbo.Deposito'),OBJECT_ID('dbo.MotivoDevolucao')))
 THROW 52903,'Trigger ativo nao contemplado por esta carga.',1;
 EXEC sys.sp_executesql N'CREATE TABLE dbo.DevolucaoAjusteFinanceiro(
 DevolucaoAjusteFinanceiroID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DevolucaoAjusteFinanceiro PRIMARY KEY,
 DevolucaoID INT NOT NULL,TituloReceberParcelaID BIGINT NULL,DataEvento DATE NOT NULL,
 TipoAjuste VARCHAR(20) NOT NULL,Valor DECIMAL(18,2) NOT NULL,Observacao VARCHAR(250) NOT NULL,
 DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_DevAjuste_Criacao DEFAULT SYSDATETIME(),
 CONSTRAINT FK_DevAjuste_Dev FOREIGN KEY(DevolucaoID) REFERENCES dbo.Devolucao(DevolucaoID),
 CONSTRAINT FK_DevAjuste_Parc FOREIGN KEY(TituloReceberParcelaID) REFERENCES dbo.TituloReceberParcela(TituloReceberParcelaID),
 CONSTRAINT CK_DevAjuste_Valor CHECK(Valor>0),
 CONSTRAINT CK_DevAjuste_Tipo CHECK((TipoAjuste=''ABATIMENTO'' AND TituloReceberParcelaID IS NOT NULL)
 OR (TipoAjuste=''CREDITO_PENDENTE'' AND TituloReceberParcelaID IS NULL)));
 CREATE UNIQUE INDEX UX_DevAjuste_Parc ON dbo.DevolucaoAjusteFinanceiro(DevolucaoID,TituloReceberParcelaID) WHERE TituloReceberParcelaID IS NOT NULL;
 CREATE UNIQUE INDEX UX_DevAjuste_Cred ON dbo.DevolucaoAjusteFinanceiro(DevolucaoID) WHERE TituloReceberParcelaID IS NULL;
 CREATE INDEX IX_DevAjuste_Data ON dbo.DevolucaoAjusteFinanceiro(DataEvento) INCLUDE(TituloReceberParcelaID,TipoAjuste,Valor);';
 DECLARE @SQL NVARCHAR(MAX)=N'
-- Dependencias e estado inicial
IF EXISTS(SELECT 1 FROM dbo.Devolucao) OR EXISTS(SELECT 1 FROM dbo.DevolucaoItem)
 THROW 52904,''Devolucoes existentes: recarga bloqueada.'',1;
IF EXISTS(SELECT 1 FROM dbo.Recebimento WHERE TipoEvento<>''PAGAMENTO'' OR StatusRecebimento<>''EFETIVADO'')
 THROW 52905,''Recebimentos fora do escopo esperado.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p LEFT JOIN dbo.TituloReceberPerda l
 ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorOriginal<>p.ValorPago+ISNULL(l.ValorPerda,0)+p.SaldoAberto)
 THROW 52906,''Reconciliacao inicial de parcelas divergente.'',1;
SELECT TituloReceberParcelaID,ValorPago,DataPagamento,SaldoAberto,StatusTitulo,DataVencimento,
 ValorOriginal,ValorAtualizado,DataVencimentoOriginal,DataProrrogacao INTO #PB FROM dbo.TituloReceberParcela;
SELECT * INTO #RB FROM dbo.Recebimento;
SELECT * INTO #LB FROM dbo.TituloReceberPerda;
-- Motivo e depositos novos EXPLICITAMENTE reservados a esta simulacao.
IF EXISTS(SELECT 1 FROM dbo.MotivoDevolucao WHERE Codigo=''DEV29'')
 OR EXISTS(SELECT 1 FROM dbo.Deposito WHERE DepositoCodigo LIKE ''Q29%'')
 THROW 52907,''Codigos de cadastro DEV29/Q29 ja existem: revisar.'',1;
INSERT dbo.MotivoDevolucao(Codigo,Descricao,Responsavel)
VALUES(''DEV29'',''SIMULACAO: divergencia comercial; material recebido para triagem'',''EMPRESA'');
DECLARE @Motivo INT=CONVERT(INT,SCOPE_IDENTITY());
RAISERROR(''29B | 2/6 - Selecionando uma linha fiscal por NF elegivel.'',10,1) WITH NOWAIT;
;WITH b AS(
 SELECT nf.NotaFiscalID,nf.ClienteID,nf.FilialID,nf.ChaveNFe,en.DataEntrega,
 CONVERT(BIGINT,SUBSTRING(HASHBYTES(''SHA2_256'',nf.ChaveNFe),1,8)) AS Chave,
 h.UltimoEvento
 FROM dbo.NotaFiscal nf JOIN dbo.Entrega en ON en.NotaFiscalID=nf.NotaFiscalID
 OUTER APPLY(SELECT MAX(h.DataEvento) AS UltimoEvento FROM dbo.TituloReceber t
 JOIN dbo.TituloReceberParcela p ON p.TituloReceberID=t.TituloReceberID
 JOIN dbo.TituloReceberHistorico h ON h.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE t.NotaFiscalID=nf.NotaFiscalID) h
 WHERE nf.StatusNF=''AUTORIZADA'' AND en.DataEntrega<=@Fim AND en.EntregaCompleta=1
 AND EXISTS(SELECT 1 FROM dbo.TituloReceber t WHERE t.NotaFiscalID=nf.NotaFiscalID)
 -- Exclusao expressa: perdas anteriores requerem reversao propria; nao duplicar beneficio.
 AND NOT EXISTS(SELECT 1 FROM dbo.TituloReceber t JOIN dbo.TituloReceberParcela p
 ON p.TituloReceberID=t.TituloReceberID JOIN dbo.TituloReceberPerda l
 ON l.TituloReceberParcelaID=p.TituloReceberParcelaID WHERE t.NotaFiscalID=nf.NotaFiscalID)
),datas AS(
 SELECT b.*,CASE WHEN UltimoEvento>=DATEADD(DAY,7,DataEntrega)
 THEN DATEADD(DAY,1,UltimoEvento) ELSE DATEADD(DAY,7,DataEntrega) END AS MinData
 FROM b
),selecionadas AS(
 SELECT b.*,dt.U AS UData FROM datas b CROSS APPLY stg.fn_U(@Seed,''dev29_selecao'',Chave) s
 CROSS APPLY stg.fn_U(@Seed,''dev29_data'',Chave) dt WHERE MinData<=@Fim AND s.U<@Taxa
)
SELECT b.NotaFiscalID,b.ClienteID,b.FilialID,
 DATEADD(DAY,CONVERT(INT,FLOOR(UData*(DATEDIFF(DAY,MinData,@Fim)+1))),MinData) AS DataDevolucao,
 i.NotaFiscalItemID,i.ProdutoID,i.Quantidade,i.ValorTotal,
 CAST(ROUND(i.ValorTotal/NULLIF(i.Quantidade,0),4) AS DECIMAL(18,4)) AS ValorUnitario,
 vi.CustoUnitario,CAST(ROUND(i.Quantidade*vi.CustoUnitario,2) AS DECIMAL(18,2)) AS Custo,
 CAST(''DV29-''+RIGHT(REPLICATE(''0'',10)+CONVERT(VARCHAR(20),b.NotaFiscalID),10) AS VARCHAR(15)) AS Codigo
INTO #P FROM selecionadas b
CROSS APPLY(SELECT TOP(1) i.* FROM dbo.NotaFiscalItem i WHERE i.NotaFiscalID=b.NotaFiscalID
 AND i.ValorTotal>0 ORDER BY HASHBYTES(''SHA2_256'',CONCAT(@Seed,''|dev29_item|'',i.PedidoItemID)),i.NotaFiscalItemID) i
JOIN dbo.VendaItem vi ON vi.NotaFiscalItemID=i.NotaFiscalItemID;
CREATE UNIQUE CLUSTERED INDEX CX_P ON #P(NotaFiscalID);
SELECT @N=COUNT_BIG(*),@Total=ISNULL(SUM(ValorTotal),0) FROM #P;
IF @N=0 THROW 52908,''Nenhuma devolucao elegivel. Nada persistido.'',1;
IF EXISTS(SELECT 1 FROM #P WHERE NotaFiscalID>9999999999 OR DataDevolucao>@Fim OR Quantidade<=0)
 THROW 52909,''Plano invalido.'',1;
-- Uma linha completa por NF. ValorTotal liquido do item e soberano;
-- ValorUnitario arredondado a 4 casas e informativo (nao recalcular o total por ele).
INSERT dbo.Deposito(FilialID,DepositoCodigo,NomeDeposito,TipoDeposito)
SELECT DISTINCT FilialID,''Q29''+CONVERT(VARCHAR(7),FilialID),
 ''Quarentena de devolucoes - simulacao 29'',''QUARENTENA'' FROM #P;
IF EXISTS(SELECT 1 FROM dbo.Deposito WHERE DepositoCodigo LIKE ''Q29%'' AND LEN(DepositoCodigo)>10)
 THROW 52910,''Codigo de deposito excede tamanho.'',1;
RAISERROR(''29B | 3/6 - Recebendo itens em quarentena e registrando estoque.'',10,1) WITH NOWAIT;
INSERT dbo.Devolucao(DevolucaoCodigo,NotaFiscalOriginalID,ClienteID,FilialID,DataDevolucao,
 MotivoDevolucaoID,StatusDevolucao,ValorDevolucao)
SELECT Codigo,NotaFiscalID,ClienteID,FilialID,DataDevolucao,@Motivo,''RECEBIDA'',ValorTotal FROM #P;
INSERT dbo.DevolucaoItem(DevolucaoID,NotaFiscalItemID,ProdutoID,DepositoID,Quantidade,ValorUnitario,ValorTotal,Custo)
SELECT dv.DevolucaoID,p.NotaFiscalItemID,p.ProdutoID,dp.DepositoID,p.Quantidade,p.ValorUnitario,p.ValorTotal,p.Custo
FROM #P p JOIN dbo.Devolucao dv ON dv.DevolucaoCodigo=p.Codigo
JOIN dbo.Deposito dp ON dp.FilialID=p.FilialID AND dp.DepositoCodigo=''Q29''+CONVERT(VARCHAR(7),p.FilialID);
INSERT dbo.EstoqueMovimentacao(DataMovimentacao,FilialID,DepositoID,ProdutoID,TipoMovimentacao,
 DocumentoOrigemTipo,DocumentoOrigemID,Quantidade,CustoUnitario)
SELECT p.DataDevolucao,p.FilialID,di.DepositoID,p.ProdutoID,''DEVOLUCAO'',''DEVOLUCAO'',di.DevolucaoItemID,p.Quantidade,p.CustoUnitario
FROM #P p JOIN dbo.Devolucao dv ON dv.DevolucaoCodigo=p.Codigo
JOIN dbo.DevolucaoItem di ON di.DevolucaoID=dv.DevolucaoID;
-- Convencao de rastreio: DocumentoOrigemID aponta para DevolucaoItemID, NAO cabecalho.
RAISERROR(''29B | 4/6 - Alocando abatimentos e credito comercial pendente.'',10,1) WITH NOWAIT;
;WITH parcelas AS(
 SELECT dv.DevolucaoID,dv.DataDevolucao,dv.ValorDevolucao,p.TituloReceberParcelaID,p.SaldoAberto,
 ISNULL(SUM(p.SaldoAberto) OVER(PARTITION BY dv.DevolucaoID ORDER BY p.DataVencimento,p.NumeroParcela,p.TituloReceberParcelaID
 ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0) AS SaldoAnterior
 FROM dbo.Devolucao dv JOIN dbo.TituloReceber t ON t.NotaFiscalID=dv.NotaFiscalOriginalID
 JOIN dbo.TituloReceberParcela p ON p.TituloReceberID=t.TituloReceberID
 WHERE p.SaldoAberto>0 AND p.StatusTitulo IN(''ABERTO'',''PAGO PARCIALMENTE'')
),aloc AS(
 SELECT *,CASE WHEN ValorDevolucao-SaldoAnterior>=SaldoAberto THEN SaldoAberto
 ELSE ValorDevolucao-SaldoAnterior END AS Valor FROM parcelas WHERE ValorDevolucao>SaldoAnterior
)
INSERT dbo.DevolucaoAjusteFinanceiro(DevolucaoID,TituloReceberParcelaID,DataEvento,TipoAjuste,Valor,Observacao)
SELECT DevolucaoID,TituloReceberParcelaID,DataDevolucao,''ABATIMENTO'',Valor,''Reduz saldo; nao e pagamento ou desconto financeiro.'' FROM aloc;
INSERT dbo.DevolucaoAjusteFinanceiro(DevolucaoID,TituloReceberParcelaID,DataEvento,TipoAjuste,Valor,Observacao)
SELECT dv.DevolucaoID,NULL,dv.DataDevolucao,''CREDITO_PENDENTE'',dv.ValorDevolucao-ISNULL(a.Valor,0),
 ''Credito comercial nominal a validar; nao e restituicao autorizada ou caixa pago.''
FROM dbo.Devolucao dv OUTER APPLY(SELECT SUM(Valor) AS Valor FROM dbo.DevolucaoAjusteFinanceiro a
 WHERE a.DevolucaoID=dv.DevolucaoID AND a.TipoAjuste=''ABATIMENTO'') a
WHERE dv.ValorDevolucao>ISNULL(a.Valor,0);
SELECT TituloReceberParcelaID,SUM(Valor) AS Valor INTO #A FROM dbo.DevolucaoAjusteFinanceiro
WHERE TipoAjuste=''ABATIMENTO'' GROUP BY TituloReceberParcelaID;
INSERT dbo.TituloReceberHistorico(TituloReceberParcelaID,DataEvento,TipoEvento,StatusAnterior,StatusNovo,
 DataVencimentoAnterior,DataVencimentoNovo,Observacao)
SELECT p.TituloReceberParcelaID,a.DataEvento,''BAIXA'',p.StatusTitulo,
 CASE WHEN p.SaldoAberto=a.Valor THEN ''CANCELADO'' ELSE p.StatusTitulo END,
 p.DataVencimento,p.DataVencimento,CONCAT(''29|Abatimento devolucao '',a.DevolucaoID,''; sem caixa.'')
FROM dbo.DevolucaoAjusteFinanceiro a JOIN dbo.TituloReceberParcela p
ON p.TituloReceberParcelaID=a.TituloReceberParcelaID WHERE a.TipoAjuste=''ABATIMENTO'';
UPDATE p SET SaldoAberto=p.SaldoAberto-a.Valor,
 StatusTitulo=CASE WHEN p.SaldoAberto=a.Valor THEN ''CANCELADO'' ELSE p.StatusTitulo END,DataAtualizacao=@Inicio
FROM dbo.TituloReceberParcela p JOIN #A a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID;
SELECT @Abatido=ISNULL(SUM(Valor),0) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''ABATIMENTO'';
SELECT @Credito=ISNULL(SUM(Valor),0) FROM dbo.DevolucaoAjusteFinanceiro WHERE TipoAjuste=''CREDITO_PENDENTE'';
RAISERROR(''29B | 5/6 - Reconciliando itens, estoque e financeiro.'',10,1) WITH NOWAIT;
IF @Total<>@Abatido+@Credito THROW 52911,''Devolvido diferente de abatimento + credito.'',1;
IF EXISTS(SELECT 1 FROM dbo.Devolucao dv OUTER APPLY(SELECT SUM(ValorTotal) AS Valor FROM dbo.DevolucaoItem i
 WHERE i.DevolucaoID=dv.DevolucaoID) i OUTER APPLY(SELECT SUM(Valor) AS Valor FROM dbo.DevolucaoAjusteFinanceiro a
 WHERE a.DevolucaoID=dv.DevolucaoID) a WHERE dv.ValorDevolucao<>ISNULL(i.Valor,0) OR dv.ValorDevolucao<>ISNULL(a.Valor,0))
 THROW 52912,''Cabecalho, itens e ajustes divergentes.'',1;
IF EXISTS(SELECT 1 FROM dbo.DevolucaoItem di JOIN dbo.NotaFiscalItem i ON i.NotaFiscalItemID=di.NotaFiscalItemID
 WHERE di.Quantidade<>i.Quantidade OR di.ValorTotal<>i.ValorTotal)
 THROW 52913,''Retorno de linha completa nao reconciliado.'',1;
IF EXISTS(SELECT 1 FROM dbo.DevolucaoItem di JOIN dbo.Devolucao dv ON dv.DevolucaoID=di.DevolucaoID
 JOIN dbo.Entrega e ON e.NotaFiscalID=dv.NotaFiscalOriginalID
 WHERE dv.DataDevolucao<=e.DataEntrega OR dv.DataDevolucao>@Fim)
 THROW 52914,''Cronologia de devolucao invalida.'',1;
IF EXISTS(SELECT 1 FROM dbo.DevolucaoItem di JOIN dbo.Devolucao dv ON dv.DevolucaoID=di.DevolucaoID
 OUTER APPLY(SELECT COUNT_BIG(*) AS N,SUM(Quantidade) AS Q,SUM(ValorMovimentacao) AS V
 FROM dbo.EstoqueMovimentacao m WHERE m.DocumentoOrigemTipo=''DEVOLUCAO'' AND m.DocumentoOrigemID=di.DevolucaoItemID
 AND m.TipoMovimentacao=''DEVOLUCAO'' AND m.DepositoID=di.DepositoID AND m.ProdutoID=di.ProdutoID
 AND m.FilialID=dv.FilialID AND m.DataMovimentacao=dv.DataDevolucao) m
 WHERE m.N<>1 OR m.Q<>di.Quantidade OR m.V<>di.Custo)
 THROW 52915,''Estoque nao reconciliado aos itens/custo.'',1;
IF EXISTS(SELECT 1 FROM dbo.TituloReceberParcela p LEFT JOIN dbo.TituloReceberPerda l
 ON l.TituloReceberParcelaID=p.TituloReceberParcelaID LEFT JOIN #A a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID
 WHERE p.ValorOriginal<>p.ValorPago+ISNULL(l.ValorPerda,0)+ISNULL(a.Valor,0)+p.SaldoAberto OR p.SaldoAberto<0)
 THROW 52916,''Original <> liquidado + perda + abatimento + saldo.'',1;
IF EXISTS(SELECT TituloReceberParcelaID,ValorPago,DataPagamento,DataVencimento,ValorOriginal,ValorAtualizado,
 DataVencimentoOriginal,DataProrrogacao FROM dbo.TituloReceberParcela EXCEPT
 SELECT TituloReceberParcelaID,ValorPago,DataPagamento,DataVencimento,ValorOriginal,ValorAtualizado,
 DataVencimentoOriginal,DataProrrogacao FROM #PB)
 OR (SELECT COUNT_BIG(*) FROM dbo.TituloReceberParcela)<>@Parcelas
 THROW 52917,''Campos financeiros protegidos alterados.'',1;
IF EXISTS(SELECT * FROM dbo.Recebimento EXCEPT SELECT * FROM #RB)
 OR EXISTS(SELECT * FROM #RB EXCEPT SELECT * FROM dbo.Recebimento)
 OR EXISTS(SELECT * FROM dbo.TituloReceberPerda EXCEPT SELECT * FROM #LB)
 OR EXISTS(SELECT * FROM #LB EXCEPT SELECT * FROM dbo.TituloReceberPerda)
 THROW 52918,''Recebimentos/perdas anteriores foram alterados.'',1;
IF (SELECT COUNT_BIG(*) FROM dbo.EstoqueMovimentacao)<>@MovAntes+@N
 OR (SELECT COUNT_BIG(*) FROM dbo.DevolucaoItem)<>@N OR (SELECT COUNT_BIG(*) FROM dbo.Devolucao)<>@N
 THROW 52919,''Contagens finais divergentes.'',1;
SELECT @SaldoDepois=SUM(SaldoAberto) FROM dbo.TituloReceberParcela;
IF @SaldoAntes-@SaldoDepois<>@Abatido THROW 52920,''Reducao de carteira diferente dos abatimentos.'',1;
';
 EXEC sys.sp_executesql @SQL,N'@Fim DATE,@Seed INT,@Taxa DECIMAL(9,6),@Inicio DATETIME2(0),@Parcelas BIGINT,@MovAntes BIGINT,@SaldoAntes DECIMAL(38,2),@N BIGINT OUTPUT,@Total DECIMAL(38,2) OUTPUT,@Abatido DECIMAL(38,2) OUTPUT,@Credito DECIMAL(38,2) OUTPUT,@SaldoDepois DECIMAL(38,2) OUTPUT',
 @Fim,@Seed,@Taxa,@Inicio,@Parcelas,@MovAntes,@SaldoAntes,@N OUTPUT,@Total OUTPUT,@Abatido OUTPUT,@Credito OUTPUT,@SaldoDepois OUTPUT;

 EXEC audit.usp_RegistrarExecucao '29B_Insert_Returns.sql','Devolucoes, quarentena e ajustes comerciais',@Inicio,'OK',@N,NULL;
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 BEGIN TRY
 EXEC audit.usp_RegistrarExecucao '29B_Insert_Returns.sql','Devolucoes, quarentena e ajustes comerciais',@Inicio,'FALHA',0,@Erro;
 END TRY
 BEGIN CATCH
 PRINT ERROR_MESSAGE();
 END CATCH;
 THROW;
END CATCH;
RAISERROR('29B | 6/6 - COMMIT concluido. Sem reembolso em caixa.',10,1) WITH NOWAIT;
SELECT @N AS DevolucoesRecebidas,@Total AS ValorDevolvido,@Abatido AS AbatimentoCarteira,
 @Credito AS CreditoComercialPendente,@SaldoAntes AS CarteiraAntes,@SaldoDepois AS CarteiraDepois,
 @MovAntes AS MovimentosAntes,@MovAntes+@N AS MovimentosDepois;
SELECT StatusDevolucao,COUNT_BIG(*) AS Devolucoes,SUM(ValorDevolucao) AS Valor FROM dbo.Devolucao GROUP BY StatusDevolucao;
SELECT dp.DepositoCodigo,dp.TipoDeposito,COUNT_BIG(*) AS Movimentos,SUM(m.ValorMovimentacao) AS CustoRetornado
FROM dbo.EstoqueMovimentacao m JOIN dbo.Deposito dp ON dp.DepositoID=m.DepositoID
WHERE dp.DepositoCodigo LIKE 'Q29%' GROUP BY dp.DepositoCodigo,dp.TipoDeposito;
DECLARE @Rel NVARCHAR(MAX)=N'
SELECT TipoAjuste,COUNT_BIG(*) AS Ajustes,SUM(Valor) AS Valor FROM dbo.DevolucaoAjusteFinanceiro GROUP BY TipoAjuste;
-- Carteira historica apos 29B: somente operacoes implementadas ate esta revisao.
DECLARE @Ref DATE=TRY_CONVERT(DATE,stg.fn_Param(''DATA_REFERENCIA''));
;WITH pagos AS(
 SELECT TituloReceberParcelaID,SUM(ValorRecebido) AS Valor FROM dbo.Recebimento
 WHERE TipoEvento=''PAGAMENTO'' AND StatusRecebimento=''EFETIVADO'' AND DataRecebimento<=@Ref GROUP BY TituloReceberParcelaID
),perdas AS(
 SELECT TituloReceberParcelaID,SUM(ValorPerda) AS Valor FROM dbo.TituloReceberPerda WHERE DataPerda<=@Ref GROUP BY TituloReceberParcelaID
),ab AS(
 SELECT TituloReceberParcelaID,SUM(Valor) AS Valor FROM dbo.DevolucaoAjusteFinanceiro
 WHERE TipoAjuste=''ABATIMENTO'' AND DataEvento<=@Ref GROUP BY TituloReceberParcelaID
)
SELECT @Ref AS DataReferencia,SUM(p.ValorOriginal-ISNULL(r.Valor,0)-ISNULL(l.Valor,0)-ISNULL(a.Valor,0)) AS CarteiraHistorica
FROM dbo.TituloReceberParcela p LEFT JOIN pagos r ON r.TituloReceberParcelaID=p.TituloReceberParcelaID
LEFT JOIN perdas l ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
LEFT JOIN ab a ON a.TituloReceberParcelaID=p.TituloReceberParcelaID WHERE p.DataEmissao<=@Ref;
SELECT ''Reconciliacao principal'' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.TituloReceberParcela p
LEFT JOIN dbo.TituloReceberPerda l ON l.TituloReceberParcelaID=p.TituloReceberParcelaID
OUTER APPLY(SELECT SUM(Valor) AS Valor FROM dbo.DevolucaoAjusteFinanceiro a
WHERE a.TituloReceberParcelaID=p.TituloReceberParcelaID AND a.TipoAjuste=''ABATIMENTO'') a
WHERE p.ValorOriginal<>p.ValorPago+ISNULL(l.ValorPerda,0)+ISNULL(a.Valor,0)+p.SaldoAberto
UNION ALL SELECT ''Devolucao apos corte'',COUNT_BIG(*) FROM dbo.Devolucao WHERE DataDevolucao>TRY_CONVERT(DATE,stg.fn_Param(''DATA_FIM''));
';
EXEC sys.sp_executesql @Rel;
GO

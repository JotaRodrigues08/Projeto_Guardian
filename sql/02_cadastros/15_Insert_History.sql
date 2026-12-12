-- GUARDIAN | 15_Insert_History.sql | Revisao 1
-- Executar APOS 14 e ANTES de QUALQUER carga transacional.
-- ALTERACAO EXPLICITA DO MODELO: inclui dbo.ClienteSituacaoHistorico e
-- dbo.ProdutoSituacaoHistorico para historizar inativacao/descontinuacao.
-- Vigencias inclusivas: fim = dia anterior ao inicio da proxima versao.
-- Datas dos eventos: vendedores 2025-01-01; clientes 2026-01-01;
-- precos 2025-01-01; inativacoes/descontinuacoes 2026-07-01.
-- Sem desligamentos: todos os vendedores continuam elegiveis para as metas existentes.
-- Nao cria novos codigos/produtos/clientes nem altera potencial/perfis.
-- DataAtualizacao = instante TECNICO da carga; DataInicio = instante de negocio.
-- Reexecucao identificada por marcador gravado NA MESMA transacao dos dados.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
         @Fim DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
         @Marca VARCHAR(200);
 IF @Seed IS NULL OR @Fim<CONVERT(DATE,'20260701',112) OR @Fim IS NULL
    THROW 51501,'Este cenario requer SEED e periodo incluindo 2026-07-01.',1;
 SELECT @Marca=ParametroValor FROM stg.Gen_Parametro WHERE ParametroNome='HISTORICOS_15_APLICADOS';
 IF @Marca IS NOT NULL
 BEGIN
   IF @Marca<>CONCAT('REV1|',@Seed) THROW 51502,'Marcador de historicos de outra seed/revisao.',1;
   SELECT 'JA APLICADO: nenhuma alteracao nesta reexecucao' AS Resultado;
   RETURN;
 END;
 IF EXISTS(SELECT 1 FROM dbo.Cotacao) OR EXISTS(SELECT 1 FROM dbo.Pedido)
 OR EXISTS(SELECT 1 FROM dbo.Compra) OR EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao)
 OR EXISTS(SELECT 1 FROM dbo.NotaFiscal) OR EXISTS(SELECT 1 FROM dbo.Venda)
 OR EXISTS(SELECT 1 FROM dbo.TituloReceber)
    THROW 51503,'Nao aplicar historicos retroativos apos iniciar as transacoes.',1;
 IF (SELECT COUNT(*) FROM dbo.Vendedor)<50 OR (SELECT COUNT(*) FROM dbo.Cliente)<1000
 OR (SELECT COUNT(*) FROM dbo.Produto)<2000 OR NOT EXISTS(SELECT 1 FROM dbo.MetaVendedor)
    THROW 51504,'Cadastros/metas incompletos. Execute as etapas anteriores.',1;
 IF (SELECT COUNT(*) FROM stg.Gen_ClientePerfil)<>(SELECT COUNT(*) FROM dbo.Cliente)
 OR (SELECT COUNT(*) FROM stg.Gen_ProdutoPerfil)<>(SELECT COUNT(*) FROM dbo.Produto)
    THROW 51505,'Perfis do 14 incompletos.',1;
 IF OBJECT_ID('tempdb..#V15') IS NOT NULL DROP TABLE #V15;
 IF OBJECT_ID('tempdb..#C15') IS NOT NULL DROP TABLE #C15;
 IF OBJECT_ID('tempdb..#P15') IS NOT NULL DROP TABLE #P15;
 IF OBJECT_ID('tempdb..#D15') IS NOT NULL DROP TABLE #D15;
 IF OBJECT_ID('tempdb..#I15') IS NOT NULL DROP TABLE #I15;
 BEGIN TRANSACTION;
 -- Fontes normalizadas para SCD2 futuro. Uma unica situacao corrente por entidade.
 IF OBJECT_ID('dbo.ClienteSituacaoHistorico','U') IS NULL
 CREATE TABLE dbo.ClienteSituacaoHistorico(
   ClienteSituacaoHistoricoID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ClienteSituacaoHistorico PRIMARY KEY,
   ClienteID INT NOT NULL,Status VARCHAR(10) NOT NULL,DataInicio DATE NOT NULL,DataFim DATE NULL,
   DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_ClienteSituacaoHistorico_Criacao DEFAULT SYSDATETIME(),
   CONSTRAINT FK_ClienteSituacaoHistorico_Cliente FOREIGN KEY(ClienteID) REFERENCES dbo.Cliente(ClienteID),
   CONSTRAINT UQ_ClienteSituacaoHistorico_Vigencia UNIQUE(ClienteID,DataInicio),
   CONSTRAINT CK_ClienteSituacaoHistorico_Datas CHECK(DataFim IS NULL OR DataFim>=DataInicio),
   CONSTRAINT CK_ClienteSituacaoHistorico_Status CHECK(Status IN ('ATIVO','INATIVO','BLOQUEADO'))
 );
 IF OBJECT_ID('dbo.ProdutoSituacaoHistorico','U') IS NULL
 CREATE TABLE dbo.ProdutoSituacaoHistorico(
   ProdutoSituacaoHistoricoID INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ProdutoSituacaoHistorico PRIMARY KEY,
   ProdutoID INT NOT NULL,Status VARCHAR(15) NOT NULL,DataInicio DATE NOT NULL,DataFim DATE NULL,
   DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_ProdutoSituacaoHistorico_Criacao DEFAULT SYSDATETIME(),
   CONSTRAINT FK_ProdutoSituacaoHistorico_Produto FOREIGN KEY(ProdutoID) REFERENCES dbo.Produto(ProdutoID),
   CONSTRAINT UQ_ProdutoSituacaoHistorico_Vigencia UNIQUE(ProdutoID,DataInicio),
   CONSTRAINT CK_ProdutoSituacaoHistorico_Datas CHECK(DataFim IS NULL OR DataFim>=DataInicio),
   CONSTRAINT CK_ProdutoSituacaoHistorico_Status CHECK(Status IN ('ATIVO','DESCONTINUADO','BLOQUEADO'))
 );
 IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.ClienteSituacaoHistorico') AND name='UX_ClienteSituacao_Atual')
   CREATE UNIQUE INDEX UX_ClienteSituacao_Atual ON dbo.ClienteSituacaoHistorico(ClienteID) WHERE DataFim IS NULL;
 IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.ProdutoSituacaoHistorico') AND name='UX_ProdutoSituacao_Atual')
   CREATE UNIQUE INDEX UX_ProdutoSituacao_Atual ON dbo.ProdutoSituacaoHistorico(ProdutoID) WHERE DataFim IS NULL;
 IF EXISTS(SELECT 1 FROM dbo.ClienteSituacaoHistorico) OR EXISTS(SELECT 1 FROM dbo.ProdutoSituacaoHistorico)
   THROW 51506,'Historicos de situacao preexistentes sem marcador. Revisao manual necessaria.',1;
 IF EXISTS(SELECT 1 FROM dbo.Vendedor v WHERE
   (SELECT COUNT(*) FROM dbo.VendedorHistorico h WHERE h.VendedorID=v.VendedorID)<>1)
 OR EXISTS(SELECT 1 FROM dbo.Cliente c WHERE
   (SELECT COUNT(*) FROM dbo.ClienteVendedorHistorico h WHERE h.ClienteID=c.ClienteID)<>1)
 OR EXISTS(SELECT 1 FROM dbo.Produto p WHERE
   (SELECT COUNT(*) FROM dbo.ProdutoPrecoHistorico h WHERE h.ProdutoID=p.ProdutoID)<>1)
   THROW 51507,'Este script requer os historicos iniciais, sem alteracoes previas.',1;

 INSERT dbo.ClienteSituacaoHistorico(ClienteID,Status,DataInicio,DataFim)
 SELECT ClienteID,Status,DataCadastro,NULL FROM dbo.Cliente;
 INSERT dbo.ProdutoSituacaoHistorico(ProdutoID,Status,DataInicio,DataFim)
 SELECT ProdutoID,Status,DataCadastro,NULL FROM dbo.Produto;

 -- 1) Oito vendedores: rodizio entre as oito equipes, altera gerente/regiao/filial quando aplicavel.
 SELECT TOP(8) v.VendedorID,v.VendedorCodigo,g2.GerenteID AS NovoGerenteID,
        g2.RegiaoID AS NovaRegiaoID,f.FilialID AS NovaFilialID
 INTO #V15 FROM dbo.Vendedor v JOIN dbo.Gerente g ON g.GerenteID=v.GerenteID
 JOIN dbo.Gerente g2 ON g2.GerenteCodigo='GER'+RIGHT('000'+CONVERT(VARCHAR(3),
        (TRY_CONVERT(INT,RIGHT(g.GerenteCodigo,3))%8)+1),3)
 JOIN dbo.Regiao r2 ON r2.RegiaoID=g2.RegiaoID
 JOIN dbo.Filial f ON f.FilialCodigo=CASE r2.RegiaoCodigo
      WHEN 'R03' THEN 'UN01' WHEN 'R05' THEN 'UN01' WHEN 'R07' THEN 'UN01'
      WHEN 'R06' THEN 'UN02' ELSE 'MTZ' END
 WHERE v.DataAdmissao<'20250101' AND v.DataDesligamento IS NULL
 ORDER BY v.VendedorCodigo;
 IF (SELECT COUNT(*) FROM #V15)<>8 THROW 51508,'Mapeamento de equipes insuficiente.',1;
 UPDATE h SET DataFim='20241231' FROM dbo.VendedorHistorico h JOIN #V15 x ON x.VendedorID=h.VendedorID
 WHERE h.DataFim IS NULL AND h.DataInicio<'20250101';
 IF @@ROWCOUNT<>8 THROW 51509,'Vigencias iniciais de vendedor invalidas.',1;
 INSERT dbo.VendedorHistorico(VendedorID,FilialID,RegiaoID,GerenteID,DataInicio,DataFim,MotivoAlteracao)
 SELECT VendedorID,NovaFilialID,NovaRegiaoID,NovoGerenteID,'20250101',NULL,'Transferencia sintetica entre equipes' FROM #V15;
 UPDATE v SET FilialID=x.NovaFilialID,RegiaoID=x.NovaRegiaoID,GerenteID=x.NovoGerenteID,DataAtualizacao=@Inicio
 FROM dbo.Vendedor v JOIN #V15 x ON x.VendedorID=v.VendedorID;
 -- Preserva metas monetarias; corrige SOMENTE atribuicao de filial a partir da transferencia.
 UPDATE m SET FilialID=x.NovaFilialID,DataAtualizacao=@Inicio
 FROM dbo.MetaVendedor m JOIN #V15 x ON x.VendedorID=m.VendedorID WHERE m.Ano>=2025;

 -- 2) Sessenta clientes passam para outro vendedor em 01/01/2026.
 -- Destino = proximo codigo ciclico; no cenario inicial todos estao ativos.
 ;WITH destinos AS(
 SELECT VendedorID,LEAD(VendedorID) OVER(ORDER BY VendedorCodigo) AS Proximo,
        FIRST_VALUE(VendedorID) OVER(ORDER BY VendedorCodigo) AS Primeiro FROM dbo.Vendedor
 )
 SELECT TOP(60) c.ClienteID,COALESCE(d.Proximo,d.Primeiro) AS NovoVendedorID
 INTO #C15 FROM dbo.Cliente c JOIN destinos d ON d.VendedorID=c.VendedorID
 WHERE c.DataCadastro<'20260101' ORDER BY c.ClienteCodigo;
 IF (SELECT COUNT(*) FROM #C15)<>60 THROW 51510,'Clientes elegiveis insuficientes.',1;
 UPDATE h SET DataFim='20251231' FROM dbo.ClienteVendedorHistorico h JOIN #C15 x ON x.ClienteID=h.ClienteID
 WHERE h.DataFim IS NULL AND h.DataInicio<'20260101';
 IF @@ROWCOUNT<>60 THROW 51511,'Historicos de cliente incompativeis.',1;
 INSERT dbo.ClienteVendedorHistorico(ClienteID,VendedorID,DataInicio,DataFim)
 SELECT ClienteID,NovoVendedorID,'20260101',NULL FROM #C15;
 UPDATE c SET VendedorID=x.NovoVendedorID,DataAtualizacao=@Inicio
 FROM dbo.Cliente c JOIN #C15 x ON x.ClienteID=c.ClienteID;
 -- Filial do cadastro e regiao geografica do cliente permanecem inalteradas.
 -- Futura venda usa a alocacao temporal do vendedor, nao a filial atual do cadastro cliente.

 -- 3) Duzentos e dez produtos: preco +6%, custo +4% em 2025-01-01.
 SELECT TOP(210) ProdutoID INTO #P15 FROM dbo.Produto
 WHERE DataCadastro<'20250101' ORDER BY ProdutoCodigo;
 IF (SELECT COUNT(*) FROM #P15)<>210 THROW 51512,'Produtos elegiveis insuficientes.',1;
 UPDATE h SET DataFim='20241231' FROM dbo.ProdutoPrecoHistorico h JOIN #P15 x ON x.ProdutoID=h.ProdutoID
 WHERE h.DataFim IS NULL AND h.DataInicio<'20250101';
 IF @@ROWCOUNT<>210 THROW 51513,'Historicos de preco incompativeis.',1;
 INSERT dbo.ProdutoPrecoHistorico(ProdutoID,DataInicio,DataFim,PrecoTabela,CustoMedio)
 SELECT p.ProdutoID,'20250101',NULL,ROUND(p.PrecoTabela*1.06,2),ROUND(p.CustoMedio*1.04,4)
 FROM dbo.Produto p JOIN #P15 x ON x.ProdutoID=p.ProdutoID;
 UPDATE p SET PrecoTabela=h.PrecoTabela,CustoMedio=h.CustoMedio,DataAtualizacao=@Inicio
 FROM dbo.Produto p JOIN #P15 x ON x.ProdutoID=p.ProdutoID
 JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=p.ProdutoID AND h.DataFim IS NULL;
 -- MargemAlvo e uma meta comercial; nao e recalculada automaticamente com o reajuste.

 -- 4) Descontinuacao de 42 produtos classe C e inativacao de 24 clientes em julho/2026.
 SELECT TOP(42) ProdutoID INTO #D15 FROM dbo.Produto
 WHERE ClasseGiro='C' AND DataCadastro<'20260701' ORDER BY ProdutoCodigo;
 SELECT TOP(24) ClienteID INTO #I15 FROM dbo.Cliente
 WHERE DataCadastro<'20260701' ORDER BY ClienteCodigo DESC;
 IF (SELECT COUNT(*) FROM #D15)<>42 OR (SELECT COUNT(*) FROM #I15)<>24
    THROW 51514,'Cadastros insuficientes para encerramentos.',1;
 UPDATE h SET DataFim='20260630' FROM dbo.ProdutoSituacaoHistorico h JOIN #D15 x ON x.ProdutoID=h.ProdutoID WHERE h.DataFim IS NULL;
 INSERT dbo.ProdutoSituacaoHistorico(ProdutoID,Status,DataInicio,DataFim)
 SELECT ProdutoID,'DESCONTINUADO','20260701',NULL FROM #D15;
 UPDATE p SET Status='DESCONTINUADO',DataDescontinuacao='20260701',RegistroAtivo=0,DataAtualizacao=@Inicio
 FROM dbo.Produto p JOIN #D15 x ON x.ProdutoID=p.ProdutoID;
 UPDATE h SET DataFim='20260630' FROM dbo.ClienteSituacaoHistorico h JOIN #I15 x ON x.ClienteID=h.ClienteID WHERE h.DataFim IS NULL;
 INSERT dbo.ClienteSituacaoHistorico(ClienteID,Status,DataInicio,DataFim)
 SELECT ClienteID,'INATIVO','20260701',NULL FROM #I15;
 UPDATE c SET Status='INATIVO',DataInativacao='20260701',RegistroAtivo=0,DataAtualizacao=@Inicio
 FROM dbo.Cliente c JOIN #I15 x ON x.ClienteID=c.ClienteID;
 -- Data de encerramento = primeiro dia nao elegivel para NOVAS vendas/pedidos/compras do produto.
 -- Recebimentos/devolucoes de documentos anteriores continuam permitidos.
 -- Movimentacao/estoque residual nao e apagado nem zerado artificialmente.

 -- Metas devem coincidir com a filial historica vigente no primeiro dia da competencia.
 IF EXISTS(SELECT 1 FROM dbo.MetaVendedor m JOIN dbo.VendedorHistorico h ON h.VendedorID=m.VendedorID
    AND h.DataInicio<=m.Periodo AND (h.DataFim IS NULL OR h.DataFim>=m.Periodo)
    WHERE m.FilialID<>h.FilialID)
    THROW 51515,'Metas inconsistentes com a filial historica.',1;
 INSERT stg.Gen_Parametro(ParametroNome,ParametroValor,Descricao)
 VALUES('HISTORICOS_15_APLICADOS',CONCAT('REV1|',@Seed),'Marcador atomico da carga de historicos 15');
 SET @Linhas=8+60+210+42+24;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '15_Insert_History.sql','Historicos complementares',@Inicio,'OK',@Linhas,'LinhasAfetadas = 344 eventos de negocio; nao total fisico de INSERT/UPDATE.';
 DROP TABLE #V15; DROP TABLE #C15; DROP TABLE #P15; DROP TABLE #D15; DROP TABLE #I15;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#V15') IS NOT NULL DROP TABLE #V15;
 IF OBJECT_ID('tempdb..#C15') IS NOT NULL DROP TABLE #C15;
 IF OBJECT_ID('tempdb..#P15') IS NOT NULL DROP TABLE #P15;
 IF OBJECT_ID('tempdb..#D15') IS NOT NULL DROP TABLE #D15;
 IF OBJECT_ID('tempdb..#I15') IS NOT NULL DROP TABLE #I15;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '15_Insert_History.sql','Historicos complementares',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- Contagens esperadas com volumes padrao (cadastros permanecem 56 / 1200 / 2100).
SELECT 'VendedorHistorico' AS Tabela,COUNT(*) AS Atual,64 AS Esperado FROM dbo.VendedorHistorico
UNION ALL SELECT 'ClienteVendedorHistorico',COUNT(*),1260 FROM dbo.ClienteVendedorHistorico
UNION ALL SELECT 'ProdutoPrecoHistorico',COUNT(*),2310 FROM dbo.ProdutoPrecoHistorico
UNION ALL SELECT 'ClienteSituacaoHistorico',COUNT(*),1224 FROM dbo.ClienteSituacaoHistorico
UNION ALL SELECT 'ProdutoSituacaoHistorico',COUNT(*),2142 FROM dbo.ProdutoSituacaoHistorico;
SELECT Status,COUNT(*) AS Quantidade FROM dbo.Cliente GROUP BY Status;
SELECT Status,COUNT(*) AS Quantidade FROM dbo.Produto GROUP BY Status;
-- Esperado: zero linhas (sobreposicoes de vigencia).
SELECT 'Vendedor' AS Entidade,a.VendedorID AS EntidadeID
FROM dbo.VendedorHistorico a JOIN dbo.VendedorHistorico b ON a.VendedorID=b.VendedorID
 AND a.VendedorHistoricoID<b.VendedorHistoricoID
 AND a.DataInicio<=ISNULL(b.DataFim,CONVERT(DATE,'99991231',112))
 AND b.DataInicio<=ISNULL(a.DataFim,CONVERT(DATE,'99991231',112))
UNION ALL
SELECT 'Cliente',a.ClienteID FROM dbo.ClienteVendedorHistorico a JOIN dbo.ClienteVendedorHistorico b
 ON a.ClienteID=b.ClienteID AND a.ClienteVendedorHistoricoID<b.ClienteVendedorHistoricoID
 AND a.DataInicio<=ISNULL(b.DataFim,CONVERT(DATE,'99991231',112))
 AND b.DataInicio<=ISNULL(a.DataFim,CONVERT(DATE,'99991231',112))
UNION ALL
SELECT 'ProdutoPreco',a.ProdutoID FROM dbo.ProdutoPrecoHistorico a JOIN dbo.ProdutoPrecoHistorico b
 ON a.ProdutoID=b.ProdutoID AND a.ProdutoPrecoHistoricoID<b.ProdutoPrecoHistoricoID
 AND a.DataInicio<=ISNULL(b.DataFim,CONVERT(DATE,'99991231',112))
 AND b.DataInicio<=ISNULL(a.DataFim,CONVERT(DATE,'99991231',112));
GO
-- IMPORTANTE: 09/10/11/13 antigos sao cargas INICIAIS, nao devem ser reexecutados para
-- tentar restaurar estado inicial depois deste script. Podem rejeitar os novos historicos.
-- LIMPEZA COMPLETA: a rotina do 06 precisa ser atualizada antes de qualquer recarga.
-- Novas dependencias: apagar ClienteSituacaoHistorico e ProdutoSituacaoHistorico antes
-- de Cliente/Produto, limpar perfis stg antes de cadastros e remover o marcador
-- HISTORICOS_15_APLICADOS apenas na mesma limpeza completa dos historicos/cadastros.
-- Nao remover apenas o marcador para forcar nova execucao.

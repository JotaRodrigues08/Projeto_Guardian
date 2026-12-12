-- GUARDIAN | 14_Insert_GenerationProfiles.sql | Revisao 1 | SQL Server
-- ETAPA 4: perfis auxiliares de geracao, nao eventos de negocio.
-- Nao altera clientes, vendedores, produtos ou historicos OLTP.
-- Os scripts transacionais futuros deverao CONSUMIR estes perfis explicitamente.
-- Probabilidades e percentuais em escala 0..1. Nao representam resultados realizados.
-- Dependencias: 06,09 (estrutura),10 (clientes),11 (produtos),13 (metas).
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED'));
 IF @Seed IS NULL THROW 51401,'SEED ausente/invalida.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Vendedor) OR NOT EXISTS(SELECT 1 FROM dbo.Cliente)
    OR NOT EXISTS(SELECT 1 FROM dbo.Produto) OR NOT EXISTS(SELECT 1 FROM dbo.MetaVendedor)
    THROW 51402,'Execute as cargas de vendedores, clientes, produtos e metas antes deste script.',1;
 IF EXISTS(SELECT 1 FROM dbo.Vendedor WHERE TRY_CONVERT(BIGINT,SUBSTRING(VendedorCodigo,4,4)) IS NULL)
    THROW 51403,'Codigo de vendedor incompativel com o lote sintetico.',1;
 IF EXISTS(SELECT 1 FROM dbo.Cliente WHERE TRY_CONVERT(BIGINT,SUBSTRING(ClienteCodigo,4,6)) IS NULL)
    THROW 51404,'Codigo de cliente incompativel com o lote sintetico.',1;
 IF EXISTS(SELECT 1 FROM dbo.Produto WHERE TRY_CONVERT(BIGINT,SUBSTRING(ProdutoCodigo,4,6)) IS NULL)
    THROW 51405,'Codigo de produto incompativel com o lote sintetico.',1;
 IF OBJECT_ID('tempdb..#PV') IS NOT NULL DROP TABLE #PV;
 IF OBJECT_ID('tempdb..#PC') IS NOT NULL DROP TABLE #PC;
 IF OBJECT_ID('tempdb..#PP') IS NOT NULL DROP TABLE #PP;
 BEGIN TRANSACTION;
 IF OBJECT_ID('stg.Gen_VendedorPerfil','U') IS NULL
 CREATE TABLE stg.Gen_VendedorPerfil(
   VendedorID INT NOT NULL CONSTRAINT PK_Gen_VendedorPerfil PRIMARY KEY,
   Seed INT NOT NULL,
   PerfilPotencial VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
   ProbConversao DECIMAL(9,4) NOT NULL,
   FatorVolume DECIMAL(9,4) NOT NULL,
   MargemReferencia DECIMAL(9,4) NOT NULL,
   CONSTRAINT FK_Gen_VendedorPerfil_Vendedor FOREIGN KEY(VendedorID) REFERENCES dbo.Vendedor(VendedorID),
   CONSTRAINT CK_Gen_VendedorPerfil_Valores CHECK(ProbConversao BETWEEN 0 AND 1 AND FatorVolume>0 AND MargemReferencia BETWEEN 0 AND 1)
 );
 IF OBJECT_ID('stg.Gen_ClientePerfil','U') IS NULL
 CREATE TABLE stg.Gen_ClientePerfil(
   ClienteID INT NOT NULL CONSTRAINT PK_Gen_ClientePerfil PRIMARY KEY,
   Seed INT NOT NULL,
   PerfilPagamento VARCHAR(20) COLLATE DATABASE_DEFAULT NOT NULL,
   FatorDemanda DECIMAL(9,4) NOT NULL,
   ProbAtraso DECIMAL(9,4) NOT NULL,
   ProbPagamentoParcial DECIMAL(9,4) NOT NULL,
   AtrasoTipicoDias SMALLINT NOT NULL,
   CONSTRAINT FK_Gen_ClientePerfil_Cliente FOREIGN KEY(ClienteID) REFERENCES dbo.Cliente(ClienteID),
   CONSTRAINT CK_Gen_ClientePerfil_Valores CHECK(FatorDemanda>0 AND ProbAtraso BETWEEN 0 AND 1 AND ProbPagamentoParcial BETWEEN 0 AND 1 AND AtrasoTipicoDias>=0)
 );
 IF OBJECT_ID('stg.Gen_ProdutoPerfil','U') IS NULL
 CREATE TABLE stg.Gen_ProdutoPerfil(
   ProdutoID INT NOT NULL CONSTRAINT PK_Gen_ProdutoPerfil PRIMARY KEY,
   Seed INT NOT NULL,
   PesoSelecao DECIMAL(9,4) NOT NULL,
   LoteBaseUnidades INT NOT NULL,
   PrazoReposicaoDias SMALLINT NOT NULL,
   CoberturaAlvoDias SMALLINT NOT NULL,
   CONSTRAINT FK_Gen_ProdutoPerfil_Produto FOREIGN KEY(ProdutoID) REFERENCES dbo.Produto(ProdutoID),
   CONSTRAINT CK_Gen_ProdutoPerfil_Valores CHECK(PesoSelecao>0 AND LoteBaseUnidades>0 AND PrazoReposicaoDias>0 AND CoberturaAlvoDias>0)
 );
 -- Mesmos streams do 13 para potencial e margem: coerencia com a geracao das metas.
 SELECT v.VendedorID,@Seed AS Seed,
   CAST(CASE WHEN pot.U<0.20 THEN 'ALTO' WHEN pot.U<0.70 THEN 'MEDIO' ELSE 'MENOR' END AS VARCHAR(10)) COLLATE DATABASE_DEFAULT AS PerfilPotencial,
   CAST(0.25+conv.U*0.55 AS DECIMAL(9,4)) AS ProbConversao,
   CAST(CASE WHEN pot.U<0.20 THEN 1.8+vol.U*1.2 WHEN pot.U<0.70 THEN 0.9+vol.U*0.6 ELSE 0.4+vol.U*0.4 END AS DECIMAL(9,4)) AS FatorVolume,
   CAST(0.20+mg.U*0.18 AS DECIMAL(9,4)) AS MargemReferencia
 INTO #PV FROM dbo.Vendedor v
 CROSS APPLY stg.fn_U(@Seed,'meta_potencial',CONVERT(BIGINT,SUBSTRING(v.VendedorCodigo,4,4))) pot
 CROSS APPLY stg.fn_U(@Seed,'meta_margem',CONVERT(BIGINT,SUBSTRING(v.VendedorCodigo,4,4))) mg
 CROSS APPLY stg.fn_U(@Seed,'ven_conversao',CONVERT(BIGINT,SUBSTRING(v.VendedorCodigo,4,4))) conv
 CROSS APPLY stg.fn_U(@Seed,'ven_volume',CONVERT(BIGINT,SUBSTRING(v.VendedorCodigo,4,4))) vol;

 SELECT c.ClienteID,@Seed AS Seed,
   CAST(CASE WHEN pag.U<0.72 THEN 'REGULAR' WHEN pag.U<0.90 THEN 'ATRASO_CURTO'
             WHEN pag.U<0.97 THEN 'ATRASO_LONGO' ELSE 'CRONICO' END AS VARCHAR(20)) COLLATE DATABASE_DEFAULT AS PerfilPagamento,
   CAST(CASE c.TipoCliente WHEN 'PEQUENO_MEDIO' THEN 0.5+dem.U*1.0
        WHEN 'GRANDE' THEN 2+dem.U*3 ELSE 6+dem.U*9 END AS DECIMAL(9,4)) AS FatorDemanda,
   CAST(CASE WHEN pag.U<0.72 THEN 0.08 WHEN pag.U<0.90 THEN 0.45 WHEN pag.U<0.97 THEN 0.75 ELSE 0.95 END AS DECIMAL(9,4)) AS ProbAtraso,
   CAST(CASE WHEN pag.U<0.72 THEN 0.04 WHEN pag.U<0.90 THEN 0.12 ELSE 0.30 END AS DECIMAL(9,4)) AS ProbPagamentoParcial,
   CAST(CASE WHEN pag.U<0.72 THEN 2 WHEN pag.U<0.90 THEN 15 WHEN pag.U<0.97 THEN 70 ELSE 210 END AS SMALLINT) AS AtrasoTipicoDias
 INTO #PC FROM dbo.Cliente c
 CROSS APPLY stg.fn_U(@Seed,'cli_pagador',CONVERT(BIGINT,SUBSTRING(c.ClienteCodigo,4,6))) pag
 CROSS APPLY stg.fn_U(@Seed,'cli_demanda',CONVERT(BIGINT,SUBSTRING(c.ClienteCodigo,4,6))) dem;
 -- Peso relativo por produto, NAO probabilidade absoluta. Normalizar entre produtos elegiveis.
 -- Antes da selecao de uma venda: filtrar cadastro/descontinuacao/disponibilidade.
 SELECT p.ProdutoID,@Seed AS Seed,
   CAST(CASE p.ClasseGiro WHEN 'A' THEN 12.0 WHEN 'B' THEN 3.0 ELSE 1.0 END AS DECIMAL(9,4)) AS PesoSelecao,
   CASE p.ClasseGiro WHEN 'A' THEN 60 WHEN 'B' THEN 24 ELSE 6 END AS LoteBaseUnidades,
   CAST(5+FLOOR(rep.U*16) AS SMALLINT) AS PrazoReposicaoDias,
   CAST(CASE p.ClasseGiro WHEN 'A' THEN 45 WHEN 'B' THEN 60 ELSE 90 END AS SMALLINT) AS CoberturaAlvoDias
 INTO #PP FROM dbo.Produto p
 CROSS APPLY stg.fn_U(@Seed,'prd_reposicao',CONVERT(BIGINT,SUBSTRING(p.ProdutoCodigo,4,6))) rep;

 -- Bloqueia divergencias de dados existentes, incluindo seed alterada.
 IF EXISTS(SELECT VendedorID,Seed,PerfilPotencial,ProbConversao,FatorVolume,MargemReferencia FROM stg.Gen_VendedorPerfil
           EXCEPT SELECT * FROM #PV)
    THROW 51406,'Perfis de vendedor divergentes. Nao sobrescrever silenciosamente.',1;
 IF EXISTS(SELECT ClienteID,Seed,PerfilPagamento,FatorDemanda,ProbAtraso,ProbPagamentoParcial,AtrasoTipicoDias FROM stg.Gen_ClientePerfil
           EXCEPT SELECT * FROM #PC)
    THROW 51407,'Perfis de cliente divergentes. Revise seed/cadastro.',1;
 IF EXISTS(SELECT ProdutoID,Seed,PesoSelecao,LoteBaseUnidades,PrazoReposicaoDias,CoberturaAlvoDias FROM stg.Gen_ProdutoPerfil
           EXCEPT SELECT * FROM #PP)
    THROW 51408,'Perfis de produto divergentes. Revise seed/cadastro.',1;
 INSERT stg.Gen_VendedorPerfil(VendedorID,Seed,PerfilPotencial,ProbConversao,FatorVolume,MargemReferencia)
 SELECT * FROM #PV e WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_VendedorPerfil p WHERE p.VendedorID=e.VendedorID);
 SET @Linhas+=@@ROWCOUNT;
 INSERT stg.Gen_ClientePerfil(ClienteID,Seed,PerfilPagamento,FatorDemanda,ProbAtraso,ProbPagamentoParcial,AtrasoTipicoDias)
 SELECT * FROM #PC e WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_ClientePerfil p WHERE p.ClienteID=e.ClienteID);
 SET @Linhas+=@@ROWCOUNT;
 INSERT stg.Gen_ProdutoPerfil(ProdutoID,Seed,PesoSelecao,LoteBaseUnidades,PrazoReposicaoDias,CoberturaAlvoDias)
 SELECT * FROM #PP e WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_ProdutoPerfil p WHERE p.ProdutoID=e.ProdutoID);
 SET @Linhas+=@@ROWCOUNT;
 IF (SELECT COUNT(*) FROM stg.Gen_VendedorPerfil)<>(SELECT COUNT(*) FROM dbo.Vendedor)
 OR (SELECT COUNT(*) FROM stg.Gen_ClientePerfil)<>(SELECT COUNT(*) FROM dbo.Cliente)
 OR (SELECT COUNT(*) FROM stg.Gen_ProdutoPerfil)<>(SELECT COUNT(*) FROM dbo.Produto)
    THROW 51409,'Contagens de perfis incompativeis com os cadastros.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '14_Insert_GenerationProfiles.sql','Perfis de geracao',@Inicio,'OK',@Linhas,NULL;
 DROP TABLE #PV; DROP TABLE #PC; DROP TABLE #PP;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#PV') IS NOT NULL DROP TABLE #PV;
 IF OBJECT_ID('tempdb..#PC') IS NOT NULL DROP TABLE #PC;
 IF OBJECT_ID('tempdb..#PP') IS NOT NULL DROP TABLE #PP;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '14_Insert_GenerationProfiles.sql','Perfis de geracao',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- ATENCAO: as FKs de stg impedem excluir os cadastros antes de limpar estes perfis.
-- Atualizar o plano de limpeza: DELETE stg.Gen_ClientePerfil; DELETE stg.Gen_ProdutoPerfil;
-- DELETE stg.Gen_VendedorPerfil; ANTES de chamar stg.usp_LimparDadosOLTP @Nivel=2 ou 3.
-- Limpeza de nivel 1 (so transacoes) nao precisa remover perfis.
SELECT 'stg.Gen_VendedorPerfil' AS Tabela,COUNT(*) AS Atual,(SELECT COUNT(*) FROM dbo.Vendedor) AS Esperado FROM stg.Gen_VendedorPerfil
UNION ALL SELECT 'stg.Gen_ClientePerfil',COUNT(*),(SELECT COUNT(*) FROM dbo.Cliente) FROM stg.Gen_ClientePerfil
UNION ALL SELECT 'stg.Gen_ProdutoPerfil',COUNT(*),(SELECT COUNT(*) FROM dbo.Produto) FROM stg.Gen_ProdutoPerfil;
SELECT PerfilPotencial,COUNT(*) AS Quantidade FROM stg.Gen_VendedorPerfil GROUP BY PerfilPotencial;
SELECT PerfilPagamento,COUNT(*) AS Quantidade FROM stg.Gen_ClientePerfil GROUP BY PerfilPagamento;
SELECT p.ClasseGiro,COUNT(*) AS Quantidade,MIN(g.PesoSelecao) AS PesoSelecao
FROM stg.Gen_ProdutoPerfil g JOIN dbo.Produto p ON p.ProdutoID=g.ProdutoID GROUP BY p.ClasseGiro;
GO

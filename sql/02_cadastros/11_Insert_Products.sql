-- GUARDIAN | 10_Insert_Products.sql | Revisao 1 | SQL Server
-- Dependencias: 03/04/05/06. Execute apos as cargas de apoio.
-- 2100 produtos por padrao. CA = identificador sintetico, nao comprova certificacao.
-- Precos e custos totalmente ficticios. Percentuais em escala 0..1.
-- Historico inicial de preco/custo; alteracoes futuras serao carga especifica.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Qtd INT=TRY_CONVERT(INT,stg.fn_Param('QTD_PRODUTOS')),
         @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
         @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
         @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Qtd IS NULL OR @Qtd<2000 OR @Qtd>999999 THROW 51001,'QTD_PRODUTOS deve estar entre 2000 e 999999.',1;
 IF @Seed IS NULL OR @Di IS NULL OR @Df IS NULL OR @Df<@Di THROW 51002,'Seed/periodo invalidos.',1;
 IF (SELECT COUNT(*) FROM stg.Tally WHERE N BETWEEN 1 AND @Qtd)<>@Qtd THROW 51003,'Tally insuficiente: execute 06.',1;
 IF OBJECT_ID('tempdb..#Catalogo') IS NOT NULL DROP TABLE #Catalogo;
 IF OBJECT_ID('tempdb..#Marca') IS NOT NULL DROP TABLE #Marca;
 IF OBJECT_ID('tempdb..#Fabricante') IS NOT NULL DROP TABLE #Fabricante;
 CREATE TABLE #Catalogo (
   Numero INT NOT NULL PRIMARY KEY,
   Categoria VARCHAR(60) COLLATE DATABASE_DEFAULT NOT NULL,
   Familia VARCHAR(60) COLLATE DATABASE_DEFAULT NOT NULL,
   Linha VARCHAR(80) COLLATE DATABASE_DEFAULT NOT NULL,
   Unidade VARCHAR(5) COLLATE DATABASE_DEFAULT NOT NULL,
   PrecoMin DECIMAL(18,2) NOT NULL,PrecoMax DECIMAL(18,2) NOT NULL,
   PesoBase DECIMAL(9,3) NOT NULL
 );
 INSERT #Catalogo VALUES
 (1,'Protecao da Cabeca','Capacetes','Capacete Aba Frontal','UN',25,110,0.350),
 (2,'Protecao da Cabeca','Capacetes','Capacete Aba Total','UN',45,150,0.420),
 (3,'Protecao da Cabeca','Acessorios para Capacetes','Jugular Ajustavel','UN',5,25,0.030),
 (4,'Protecao Ocular e Facial','Oculos','Oculos Incolor','UN',8,40,0.030),
 (5,'Protecao Ocular e Facial','Oculos','Oculos Ampla Visao','UN',18,85,0.090),
 (6,'Protecao Ocular e Facial','Protetores Faciais','Protetor Facial Transparente','UN',30,140,0.250),
 (7,'Protecao Auditiva','Protetores de Insercao','Plug Reutilizavel','PAR',3,20,0.010),
 (8,'Protecao Auditiva','Abafadores','Abafador Tipo Concha','UN',35,180,0.220),
 (9,'Protecao Respiratoria','Respiradores Descartaveis','Respirador Modelo R2','UN',3,18,0.020),
 (10,'Protecao Respiratoria','Respiradores Reutilizaveis','Semifacial Reutilizavel','UN',65,280,0.180),
 (11,'Protecao Respiratoria','Filtros e Cartuchos','Cartucho Substituivel','PAR',30,150,0.120),
 (12,'Protecao das Maos','Luvas Mecanicas','Luva Tricotada Revestida','PAR',6,35,0.080),
 (13,'Protecao das Maos','Luvas Quimicas','Luva Nitrilica','PAR',10,65,0.090),
 (14,'Protecao das Maos','Luvas Termicas','Luva para Calor','PAR',35,170,0.180),
 (15,'Protecao das Maos','Luvas Anticorte','Luva Resistente ao Corte','PAR',20,120,0.100),
 (16,'Protecao dos Pes','Botinas','Botina com Biqueira','PAR',80,260,1.100),
 (17,'Protecao dos Pes','Botas','Bota Impermeavel','PAR',45,180,1.300),
 (18,'Protecao dos Pes','Sapatos','Sapato Ocupacional','PAR',70,220,0.850),
 (19,'Protecao Corporal','Vestimentas','Macacao de Protecao','UN',25,180,0.300),
 (20,'Protecao Corporal','Aventais','Avental Impermeavel','UN',15,95,0.250),
 (21,'Protecao Corporal','Capas','Capa de Chuva','UN',20,110,0.450),
 (22,'Protecao Contra Quedas','Cinturoes','Cinturao Tipo Paraquedista','UN',130,650,1.200),
 (23,'Protecao Contra Quedas','Talabartes','Talabarte Duplo','UN',100,450,0.900),
 (24,'Protecao Contra Quedas','Trava-quedas','Trava-quedas Deslizante','UN',130,600,0.550),
 (25,'Protecao para Soldagem','Mascaras','Mascara para Soldagem','UN',90,550,0.600),
 (26,'Protecao para Soldagem','Vestimentas de Soldador','Avental de Raspa','UN',35,150,0.700),
 (27,'Acessorios de Seguranca','Sinalizacao','Colete Refletivo','UN',15,75,0.120),
 (28,'Acessorios de Seguranca','Armazenamento','Bolsa para Equipamentos','UN',25,130,0.350);
 CREATE TABLE #Marca(Numero INT NOT NULL PRIMARY KEY,Nome VARCHAR(60) COLLATE DATABASE_DEFAULT NOT NULL);
 CREATE TABLE #Fabricante(Numero INT NOT NULL PRIMARY KEY,Nome VARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL);
 INSERT #Marca
 SELECT N,'Marca Ficticia Guardian '+RIGHT('00'+CONVERT(VARCHAR(2),N),2) FROM stg.Tally WHERE N<=12;
 INSERT #Fabricante
 SELECT N,'Fabricante Sintetico '+RIGHT('00'+CONVERT(VARCHAR(2),N),2)+' Ltda' FROM stg.Tally WHERE N<=15;
 BEGIN TRANSACTION;
 INSERT dbo.CategoriaProduto(Nome)
 SELECT DISTINCT c.Categoria FROM #Catalogo c WHERE NOT EXISTS(SELECT 1 FROM dbo.CategoriaProduto x WHERE x.Nome=c.Categoria);
 SET @Linhas+=@@ROWCOUNT;
 INSERT dbo.FamiliaProduto(CategoriaID,Nome)
 SELECT DISTINCT ca.CategoriaID,c.Familia FROM #Catalogo c
 JOIN dbo.CategoriaProduto ca ON ca.Nome=c.Categoria
 WHERE NOT EXISTS(SELECT 1 FROM dbo.FamiliaProduto x WHERE x.CategoriaID=ca.CategoriaID AND x.Nome=c.Familia);
 SET @Linhas+=@@ROWCOUNT;
 INSERT dbo.LinhaProduto(FamiliaID,Nome)
 SELECT f.FamiliaID,c.Linha FROM #Catalogo c
 JOIN dbo.CategoriaProduto ca ON ca.Nome=c.Categoria
 JOIN dbo.FamiliaProduto f ON f.CategoriaID=ca.CategoriaID AND f.Nome=c.Familia
 WHERE NOT EXISTS(SELECT 1 FROM dbo.LinhaProduto x WHERE x.FamiliaID=f.FamiliaID AND x.Nome=c.Linha);
 SET @Linhas+=@@ROWCOUNT;
 INSERT dbo.Marca(Nome) SELECT m.Nome FROM #Marca m WHERE NOT EXISTS(SELECT 1 FROM dbo.Marca x WHERE x.Nome=m.Nome);
 SET @Linhas+=@@ROWCOUNT;
 INSERT dbo.Fabricante(Nome) SELECT f.Nome FROM #Fabricante f WHERE NOT EXISTS(SELECT 1 FROM dbo.Fabricante x WHERE x.Nome=f.Nome);
 SET @Linhas+=@@ROWCOUNT;
 DECLARE @Existentes INT=(SELECT COUNT(*) FROM dbo.Produto);
 IF @Existentes<>0
 BEGIN
   IF @Existentes<>@Qtd OR EXISTS(SELECT 1 FROM stg.Tally t WHERE t.N<=@Qtd AND NOT EXISTS(
     SELECT 1 FROM dbo.Produto p WHERE p.ProdutoCodigo='PRD'+RIGHT('000000'+CONVERT(VARCHAR(6),t.N),6)))
     THROW 51004,'Lote de produtos parcial ou diferente. Revise; nao completar silenciosamente.',1;
   IF EXISTS(SELECT 1 FROM dbo.Produto p WHERE NOT EXISTS(SELECT 1 FROM dbo.ProdutoPrecoHistorico h
      WHERE h.ProdutoID=p.ProdutoID AND h.DataInicio=p.DataCadastro))
     THROW 51005,'Produtos existentes sem historico inicial.',1;
 END
 ELSE
 BEGIN
   ;WITH origem AS(
     SELECT t.N,c.*,pr.U AS UPreco,mg.U AS UMargem,dt.U AS UData,
       ps.U AS UPeso,gi.U AS UGiro,
       ROW_NUMBER() OVER(ORDER BY gi.U,t.N) AS OrdemGiro,
       CONVERT(INT,FLOOR(mc.U*12))+1 AS MarcaNumero,
       CONVERT(INT,FLOOR(fb.U*15))+1 AS FabricanteNumero
     FROM stg.Tally t JOIN #Catalogo c ON c.Numero=((t.N-1)%28)+1
     CROSS APPLY stg.fn_U(@Seed,'prd_preco',t.N) pr
     CROSS APPLY stg.fn_U(@Seed,'prd_margem',t.N) mg
     CROSS APPLY stg.fn_U(@Seed,'prd_cadastro',t.N) dt
     CROSS APPLY stg.fn_U(@Seed,'prd_peso',t.N) ps
     CROSS APPLY stg.fn_U(@Seed,'prd_giro',t.N) gi
     CROSS APPLY stg.fn_U(@Seed,'prd_marca',t.N) mc
     CROSS APPLY stg.fn_U(@Seed,'prd_fabricante',t.N) fb WHERE t.N BETWEEN 1 AND @Qtd
   ),perfil AS(
     SELECT o.*,
        CASE WHEN OrdemGiro<=FLOOR(@Qtd*0.20) THEN 'A' WHEN OrdemGiro<=FLOOR(@Qtd*0.50) THEN 'B' ELSE 'C' END AS Giro,
        CAST(ROUND(PrecoMin+(PrecoMax-PrecoMin)*UPreco,2) AS DECIMAL(18,2)) AS Preco,
        CASE WHEN UData<0.90 THEN @Di ELSE DATEADD(DAY,
           CONVERT(INT,FLOOR((UData-0.90)/0.10*(DATEDIFF(DAY,@Di,@Df)+1))),@Di) END AS Cadastro
     FROM origem o
   ),valores AS(
     SELECT p.*,CAST(CASE Giro WHEN 'A' THEN 0.15+UMargem*0.15
          WHEN 'B' THEN 0.22+UMargem*0.18 ELSE 0.28+UMargem*0.22 END AS DECIMAL(9,4)) AS Margem
     FROM perfil p
   )
   INSERT dbo.Produto(ProdutoCodigo,SKU,DescricaoProduto,LinhaID,MarcaID,FabricanteID,CA,
      UnidadeMedida,Peso,CustoMedio,PrecoTabela,MargemAlvo,ClasseGiro,DataCadastro,DataDescontinuacao,Status)
   SELECT 'PRD'+RIGHT('000000'+CONVERT(VARCHAR(6),v.N),6),
      'GDN-'+RIGHT('000000'+CONVERT(VARCHAR(6),v.N),6),
      v.Linha+' - Modelo Sintetico '+RIGHT('000000'+CONVERT(VARCHAR(6),v.N),6),
      l.LinhaID,m.MarcaID,fab.FabricanteID,
      CASE WHEN v.Categoria='Acessorios de Seguranca' THEN NULL ELSE 'SIM'+RIGHT('000000'+CONVERT(VARCHAR(6),v.N),6) END,
      v.Unidade,CAST(ROUND(v.PesoBase*(0.80+v.UPeso*0.40),3) AS DECIMAL(9,3)),
      CAST(ROUND(v.Preco*(1-v.Margem),4) AS DECIMAL(18,4)),v.Preco,v.Margem,v.Giro,v.Cadastro,NULL,'ATIVO'
   FROM valores v
   JOIN dbo.CategoriaProduto ca ON ca.Nome=v.Categoria
   JOIN dbo.FamiliaProduto fm ON fm.CategoriaID=ca.CategoriaID AND fm.Nome=v.Familia
   JOIN dbo.LinhaProduto l ON l.FamiliaID=fm.FamiliaID AND l.Nome=v.Linha
   JOIN #Marca tm ON tm.Numero=v.MarcaNumero JOIN dbo.Marca m ON m.Nome=tm.Nome
   JOIN #Fabricante tf ON tf.Numero=v.FabricanteNumero JOIN dbo.Fabricante fab ON fab.Nome=tf.Nome;
   DECLARE @Inseridos INT=@@ROWCOUNT;
   SET @Linhas+=@Inseridos;
   IF @Inseridos<>@Qtd THROW 51006,'Quantidade de produtos inesperada. Carga desfeita.',1;
   INSERT dbo.ProdutoPrecoHistorico(ProdutoID,DataInicio,DataFim,PrecoTabela,CustoMedio)
   SELECT ProdutoID,DataCadastro,NULL,PrecoTabela,CustoMedio FROM dbo.Produto;
   SET @Linhas+=@@ROWCOUNT;
 END;
 IF EXISTS(SELECT 1 FROM dbo.Produto WHERE DataCadastro<@Di OR DataCadastro>@Df OR CustoMedio>=PrecoTabela)
   THROW 51007,'Produto com data/custo incompativel com a carga inicial.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '10_Insert_Products.sql','Catalogo e historico inicial',@Inicio,'OK',@Linhas,NULL;
 DROP TABLE #Catalogo; DROP TABLE #Marca; DROP TABLE #Fabricante;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#Catalogo') IS NOT NULL DROP TABLE #Catalogo;
 IF OBJECT_ID('tempdb..#Marca') IS NOT NULL DROP TABLE #Marca;
 IF OBJECT_ID('tempdb..#Fabricante') IS NOT NULL DROP TABLE #Fabricante;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '10_Insert_Products.sql','Catalogo e historico inicial',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT 'CategoriaProduto' AS Tabela,COUNT(*) AS Quantidade FROM dbo.CategoriaProduto
UNION ALL SELECT 'FamiliaProduto',COUNT(*) FROM dbo.FamiliaProduto
UNION ALL SELECT 'LinhaProduto',COUNT(*) FROM dbo.LinhaProduto
UNION ALL SELECT 'Marca',COUNT(*) FROM dbo.Marca
UNION ALL SELECT 'Fabricante',COUNT(*) FROM dbo.Fabricante
UNION ALL SELECT 'Produto',COUNT(*) FROM dbo.Produto
UNION ALL SELECT 'ProdutoPrecoHistorico',COUNT(*) FROM dbo.ProdutoPrecoHistorico;
SELECT ClasseGiro,COUNT(*) AS Quantidade,MIN(PrecoTabela) AS MenorPreco,MAX(PrecoTabela) AS MaiorPreco,
       AVG(MargemAlvo) AS MargemAlvoMedia FROM dbo.Produto GROUP BY ClasseGiro ORDER BY ClasseGiro;
SELECT MIN(DataCadastro) AS PrimeiroCadastro,MAX(DataCadastro) AS UltimoCadastro FROM dbo.Produto;
SELECT TOP(10) p.ProdutoCodigo,p.DescricaoProduto,c.Nome AS Categoria,f.Nome AS Familia,l.Nome AS Linha,
       p.CustoMedio,p.PrecoTabela,p.ClasseGiro,p.CA
FROM dbo.Produto p JOIN dbo.LinhaProduto l ON l.LinhaID=p.LinhaID
JOIN dbo.FamiliaProduto f ON f.FamiliaID=l.FamiliaID
JOIN dbo.CategoriaProduto c ON c.CategoriaID=f.CategoriaID ORDER BY p.ProdutoCodigo;
GO

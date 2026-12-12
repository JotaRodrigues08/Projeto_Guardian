-- GUARDIAN | 13_Insert_SalesTargets.sql | Revisao 1 | SQL Server
-- Etapa 4: metas mensais individuais. Nao gera transacoes nem metas de gerentes.
-- Dependencias: 06,08,09_Insert_SalesStructure e dados de apoio.
-- Grain: vendedor + mes. Perfil de potencial = hash estavel do codigo do vendedor.
-- Meses de ponta: marco/abril/setembro/outubro/novembro. Janeiro/dezembro menores.
-- Percentual em escala 0..1. Valores totalmente sinteticos.
-- Responsavel/filial: alocacao vigente na data de atribuicao da meta no mes.
-- Para admitidos dentro do mes, atribuicao = data de admissao.
-- Desligamento e DataFim do historico sao inclusivos neste modelo.
-- Meta proporcional aos dias corridos de vinculo no mes (nao ao prazo de extracao).
-- Nao consolida metas de equipe: calculadas por agregacao posteriormente.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
         @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
         @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Seed IS NULL OR @Di IS NULL OR @Df IS NULL OR @Df<@Di
    THROW 51301,'Parametros invalidos: seed/periodo.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Vendedor)
    THROW 51302,'Estrutura comercial ausente. Execute 09_Insert_SalesStructure.',1;
 IF (SELECT COUNT(*) FROM dw.DimCalendario WHERE Data BETWEEN @Di AND @Df)<>DATEDIFF(DAY,@Di,@Df)+1
    THROW 51303,'Calendario incompleto. Execute 08.',1;
 IF OBJECT_ID('tempdb..#MetaEsperada') IS NOT NULL DROP TABLE #MetaEsperada;
 IF OBJECT_ID('tempdb..#HistoricoInvalido') IS NOT NULL DROP TABLE #HistoricoInvalido;
 CREATE TABLE #MetaEsperada(
   VendedorID INT NOT NULL,Ano SMALLINT NOT NULL,Mes TINYINT NOT NULL,
   FilialID INT NOT NULL,MetaFaturamento DECIMAL(18,2) NOT NULL,
   MetaMargemPercentual DECIMAL(9,4) NOT NULL,
   PRIMARY KEY(VendedorID,Ano,Mes)
 );
 BEGIN TRANSACTION;
 -- Nao usa Status atual para decidir se vendedor estava empregado no passado.
 -- Historico e datas de vinculo determinam a elegibilidade.
 ;WITH meses AS(
   SELECT DISTINCT DATEFROMPARTS(Ano,MesNumero,1) AS Periodo
   FROM dw.DimCalendario WHERE Data BETWEEN @Di AND @Df
 ),elegiveis AS(
   SELECT v.VendedorID,v.VendedorCodigo,v.DataAdmissao,v.DataDesligamento,m.Periodo,
      CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END AS DataAtribuicao
   FROM dbo.Vendedor v CROSS JOIN meses m
   WHERE v.DataAdmissao<=EOMONTH(m.Periodo) AND v.DataAdmissao<=@Df
     AND (v.DataDesligamento IS NULL OR v.DataDesligamento>=m.Periodo)
 ),checagem AS(
   SELECT e.VendedorID,e.Periodo,COUNT(h.VendedorHistoricoID) AS Quantidade
   FROM elegiveis e LEFT JOIN dbo.VendedorHistorico h ON h.VendedorID=e.VendedorID
     AND h.DataInicio<=e.DataAtribuicao AND (h.DataFim IS NULL OR h.DataFim>=e.DataAtribuicao)
   GROUP BY e.VendedorID,e.Periodo
 )
 SELECT * INTO #HistoricoInvalido FROM checagem WHERE Quantidade<>1;
 IF EXISTS(SELECT 1 FROM #HistoricoInvalido)
    THROW 51304,'Historico ausente ou sobreposto na atribuicao da meta mensal.',1;
 DROP TABLE #HistoricoInvalido;

 ;WITH meses AS(
   SELECT DISTINCT DATEFROMPARTS(Ano,MesNumero,1) AS Periodo
   FROM dw.DimCalendario WHERE Data BETWEEN @Di AND @Df
 ),elegiveis AS(
   SELECT v.VendedorID,v.VendedorCodigo,v.DataDesligamento,m.Periodo,
     CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END AS DataAtribuicao
   FROM dbo.Vendedor v CROSS JOIN meses m
   WHERE v.DataAdmissao<=EOMONTH(m.Periodo) AND v.DataAdmissao<=@Df
     AND (v.DataDesligamento IS NULL OR v.DataDesligamento>=m.Periodo)
 ),base AS(
   SELECT e.*,h.FilialID,
     CASE WHEN e.DataDesligamento<EOMONTH(e.Periodo) THEN e.DataDesligamento ELSE EOMONTH(e.Periodo) END AS FimVinculoMes,
     MONTH(e.Periodo) AS MesNumero,YEAR(e.Periodo) AS AnoNumero,
     -- 20% aproximadamente com potencial alto, 50% medio, 30% menor.
     -- Potencial nao garante realizado: realizado sera gerado nas vendas.
     CASE WHEN pot.U<0.20 THEN 450000.0+esc.U*350000
          WHEN pot.U<0.70 THEN 160000.0+esc.U*220000 ELSE 60000.0+esc.U*90000 END AS BaseMensal,
     CAST(0.20+mg.U*0.18 AS DECIMAL(9,4)) AS Margem,
     0.95+ruido.U*0.10 AS Variacao,
     CASE MONTH(e.Periodo) WHEN 1 THEN 0.78 WHEN 2 THEN 0.90 WHEN 3 THEN 1.12
       WHEN 4 THEN 1.10 WHEN 5 THEN 1.00 WHEN 6 THEN 0.98 WHEN 7 THEN 0.96
       WHEN 8 THEN 1.04 WHEN 9 THEN 1.14 WHEN 10 THEN 1.18 WHEN 11 THEN 1.16 ELSE 0.80 END AS Sazonalidade
   FROM elegiveis e
   JOIN dbo.VendedorHistorico h ON h.VendedorID=e.VendedorID
     AND h.DataInicio<=e.DataAtribuicao AND (h.DataFim IS NULL OR h.DataFim>=e.DataAtribuicao)
   CROSS APPLY stg.fn_U(@Seed,'meta_potencial',CONVERT(BIGINT,SUBSTRING(e.VendedorCodigo,4,4))) pot
   CROSS APPLY stg.fn_U(@Seed,'meta_escala',CONVERT(BIGINT,SUBSTRING(e.VendedorCodigo,4,4))) esc
   CROSS APPLY stg.fn_U(@Seed,'meta_margem',CONVERT(BIGINT,SUBSTRING(e.VendedorCodigo,4,4))) mg
   CROSS APPLY stg.fn_U(@Seed,'meta_mes',CONVERT(BIGINT,SUBSTRING(e.VendedorCodigo,4,4))*1000000+YEAR(e.Periodo)*100+MONTH(e.Periodo)) ruido
 )
 INSERT #MetaEsperada(VendedorID,Ano,Mes,FilialID,MetaFaturamento,MetaMargemPercentual)
 SELECT VendedorID,AnoNumero,MesNumero,FilialID,
   CAST(ROUND(BaseMensal*Sazonalidade*Variacao*
      POWER(CAST(1.08 AS FLOAT),AnoNumero-YEAR(@Di))*
      (DATEDIFF(DAY,DataAtribuicao,FimVinculoMes)+1.0)/DAY(EOMONTH(Periodo)),2) AS DECIMAL(18,2)),Margem
 FROM base;
 -- Comparar metas ja existentes: divergencias nao sao sobrescritas.
 IF EXISTS(
   SELECT m.VendedorID,m.Ano,m.Mes,m.FilialID,m.MetaFaturamento,m.MetaMargemPercentual
   FROM dbo.MetaVendedor m JOIN #MetaEsperada e ON e.VendedorID=m.VendedorID AND e.Ano=m.Ano AND e.Mes=m.Mes
   EXCEPT
   SELECT VendedorID,Ano,Mes,FilialID,MetaFaturamento,MetaMargemPercentual FROM #MetaEsperada
 ) THROW 51305,'Metas existentes divergem da geracao. Revise parametros/historico; nao sobrescrever.',1;
 INSERT dbo.MetaVendedor(Ano,Mes,VendedorID,FilialID,MetaFaturamento,MetaMargemPercentual)
 SELECT e.Ano,e.Mes,e.VendedorID,e.FilialID,e.MetaFaturamento,e.MetaMargemPercentual
 FROM #MetaEsperada e WHERE NOT EXISTS(SELECT 1 FROM dbo.MetaVendedor m
   WHERE m.VendedorID=e.VendedorID AND m.Ano=e.Ano AND m.Mes=e.Mes);
 SET @Linhas=@@ROWCOUNT;
 IF EXISTS(
   SELECT VendedorID,Ano,Mes,FilialID,MetaFaturamento,MetaMargemPercentual FROM #MetaEsperada
   EXCEPT
   SELECT VendedorID,Ano,Mes,FilialID,MetaFaturamento,MetaMargemPercentual FROM dbo.MetaVendedor
 ) THROW 51306,'Metas faltantes ou inconsistentes apos carga.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '13_Insert_SalesTargets.sql','Metas mensais de vendedor',@Inicio,'OK',@Linhas,NULL;
 -- Contagem dinamica, considerando admissoes/desligamentos.
 SELECT (SELECT COUNT(*) FROM #MetaEsperada) AS QuantidadeEsperada,
   (SELECT COUNT(*) FROM dbo.MetaVendedor m JOIN #MetaEsperada e
      ON e.VendedorID=m.VendedorID AND e.Ano=m.Ano AND e.Mes=m.Mes) AS QuantidadeAtual;
 DROP TABLE #MetaEsperada;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#MetaEsperada') IS NOT NULL DROP TABLE #MetaEsperada;
 IF OBJECT_ID('tempdb..#HistoricoInvalido') IS NOT NULL DROP TABLE #HistoricoInvalido;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '13_Insert_SalesTargets.sql','Metas mensais de vendedor',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- Padrao: 56 vendedores x 34 meses = 1904 metas.
SELECT COUNT(*) AS TotalMetas,COUNT(DISTINCT VendedorID) AS Vendedores,
       MIN(Periodo) AS PrimeiroMes,MAX(Periodo) AS UltimoMes FROM dbo.MetaVendedor;
SELECT Ano,Mes,COUNT(*) AS VendedoresComMeta,SUM(MetaFaturamento) AS MetaFaturamento,
       SUM(MetaMargem) AS MetaMargem,
       CAST(SUM(MetaMargem)/NULLIF(SUM(MetaFaturamento),0) AS DECIMAL(9,4)) AS MargemAlvoPonderada
FROM dbo.MetaVendedor GROUP BY Ano,Mes ORDER BY Ano,Mes;
SELECT f.FilialCodigo,m.Ano,SUM(m.MetaFaturamento) AS MetaFaturamento,SUM(m.MetaMargem) AS MetaMargem
FROM dbo.MetaVendedor m JOIN dbo.Filial f ON f.FilialID=m.FilialID
GROUP BY f.FilialCodigo,m.Ano ORDER BY m.Ano,f.FilialCodigo;
GO

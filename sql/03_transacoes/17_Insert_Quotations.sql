-- GUARDIAN | 17_Insert_Quotations.sql | Revisao 1 | SQL Server
-- 50000 cotacoes; 3..6 itens distintos por cotacao. Nenhum pedido/venda e criado.
-- Dependencias: scripts 06..16 concluidos. Historicos inclusivos.
-- Dados sinteticos. Hashes usam codigos naturais, nao os IDENTITY.
-- Usa distribuicoes acumuladas diarias (tempdb) com busca indexada.
-- Politica segura de reexecucao: se existir cotacao, interrompe sem excluir/substituir.
-- Para recarga consciente: rotina de manutencao nivel 1 (simular antes).
-- Status CONVERTIDA/PARCIAL somente depois que pedidos efetivamente existirem.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
   @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
   @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')),
   @Qtd INT=50000;
 IF @Seed IS NULL OR @Di IS NULL OR @Df IS NULL OR @Df<@Di
    THROW 51701,'Parametros invalidos.',1;
 IF EXISTS(SELECT 1 FROM dbo.Cotacao) OR EXISTS(SELECT 1 FROM dbo.CotacaoItem)
    THROW 51702,'Carga de cotacoes ja existente. Nao sobrescrever. Revise antes de uma recarga nivel 1.',1;
 IF (SELECT COUNT(*) FROM stg.Tally WHERE N<=@Qtd)<>@Qtd THROW 51703,'Tally insuficiente.',1;
 IF NOT EXISTS(SELECT 1 FROM stg.Gen_Parametro WHERE ParametroNome='HISTORICOS_15_APLICADOS'
    AND ParametroValor=CONCAT('REV1|',@Seed)) THROW 51704,'Historicos 15 ausentes ou seed divergente.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.MotivoCancelamento WHERE Codigo='COT05')
    THROW 51705,'Motivo COT05 ausente.',1;
 IF OBJECT_ID('tempdb..#Dia') IS NOT NULL DROP TABLE #Dia;
 IF OBJECT_ID('tempdb..#CD') IS NOT NULL DROP TABLE #CD;
 IF OBJECT_ID('tempdb..#PD') IS NOT NULL DROP TABLE #PD;
 IF OBJECT_ID('tempdb..#Q') IS NOT NULL DROP TABLE #Q;
 IF OBJECT_ID('tempdb..#Item') IS NOT NULL DROP TABLE #Item;
 BEGIN TRANSACTION;
 -- Dias uteis conforme calendario sintetico Guardian. Peso sazonal inteiro.
 ;WITH d AS(
   SELECT Data,CONVERT(BIGINT,CASE MesNumero WHEN 1 THEN 78 WHEN 2 THEN 90 WHEN 3 THEN 112
    WHEN 4 THEN 110 WHEN 5 THEN 100 WHEN 6 THEN 98 WHEN 7 THEN 96 WHEN 8 THEN 104
    WHEN 9 THEN 114 WHEN 10 THEN 118 WHEN 11 THEN 116 ELSE 80 END) AS Peso
   FROM dw.DimCalendario WHERE Data BETWEEN @Di AND @Df AND DiaUtil=1
 ),a AS(
   SELECT *,SUM(Peso) OVER(ORDER BY Data ROWS UNBOUNDED PRECEDING) AS Limite FROM d
 ) SELECT Data,Peso,Limite INTO #Dia FROM a;
 CREATE UNIQUE CLUSTERED INDEX CX_Dia ON #Dia(Limite);
 CREATE UNIQUE INDEX UX_Dia_Data ON #Dia(Data);
 DECLARE @TotalDias BIGINT=(SELECT MAX(Limite) FROM #Dia);
 IF @TotalDias IS NULL THROW 51706,'Calendario sem dias uteis.',1;

 -- Clientes elegiveis no dia e vendedor/filial HISTORICOS.
 ;WITH b AS(
   SELECT d.Data,c.ClienteID,c.ClienteCodigo,h.VendedorID,vh.FilialID,
     gp.FatorDemanda,pv.ProbConversao,
     CONVERT(BIGINT,ROUND(gp.FatorDemanda*pv.FatorVolume*1000,0)) AS Peso
   FROM #Dia d JOIN dbo.Cliente c ON c.DataCadastro<=d.Data
     AND (c.DataInativacao IS NULL OR d.Data<c.DataInativacao)
   JOIN dbo.ClienteSituacaoHistorico sh ON sh.ClienteID=c.ClienteID AND sh.DataInicio<=d.Data
     AND (sh.DataFim IS NULL OR sh.DataFim>=d.Data) AND sh.Status='ATIVO'
   JOIN dbo.ClienteVendedorHistorico h ON h.ClienteID=c.ClienteID AND h.DataInicio<=d.Data
     AND (h.DataFim IS NULL OR h.DataFim>=d.Data)
   JOIN dbo.Vendedor v ON v.VendedorID=h.VendedorID AND v.DataAdmissao<=d.Data
     AND (v.DataDesligamento IS NULL OR v.DataDesligamento>=d.Data)
   JOIN dbo.VendedorHistorico vh ON vh.VendedorID=v.VendedorID AND vh.DataInicio<=d.Data
     AND (vh.DataFim IS NULL OR vh.DataFim>=d.Data)
   JOIN stg.Gen_ClientePerfil gp ON gp.ClienteID=c.ClienteID AND gp.Seed=@Seed
   JOIN stg.Gen_VendedorPerfil pv ON pv.VendedorID=v.VendedorID AND pv.Seed=@Seed
 ),a AS(
   SELECT *,SUM(Peso) OVER(PARTITION BY Data ORDER BY ClienteCodigo ROWS UNBOUNDED PRECEDING) AS Limite,
            SUM(Peso) OVER(PARTITION BY Data) AS Total FROM b
 )
 SELECT Data,ClienteID,VendedorID,FilialID,FatorDemanda,ProbConversao,Limite,Total INTO #CD FROM a;
 CREATE UNIQUE CLUSTERED INDEX CX_CD ON #CD(Data,Limite);
 -- Produtos disponiveis comercialmente e custo/preco da data.
 ;WITH b AS(
   SELECT d.Data,p.ProdutoID,p.ProdutoCodigo,h.PrecoTabela,h.CustoMedio,
      CONVERT(BIGINT,ROUND(g.PesoSelecao*1000,0)) AS Peso
   FROM #Dia d JOIN dbo.Produto p ON p.DataCadastro<=d.Data
     AND (p.DataDescontinuacao IS NULL OR d.Data<p.DataDescontinuacao)
   JOIN dbo.ProdutoSituacaoHistorico sh ON sh.ProdutoID=p.ProdutoID AND sh.DataInicio<=d.Data
     AND (sh.DataFim IS NULL OR sh.DataFim>=d.Data) AND sh.Status='ATIVO'
   JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=p.ProdutoID AND h.DataInicio<=d.Data
     AND (h.DataFim IS NULL OR h.DataFim>=d.Data)
   JOIN stg.Gen_ProdutoPerfil g ON g.ProdutoID=p.ProdutoID AND g.Seed=@Seed
 ),a AS(
   SELECT *,SUM(Peso) OVER(PARTITION BY Data ORDER BY ProdutoCodigo ROWS UNBOUNDED PRECEDING) AS Limite,
      SUM(Peso) OVER(PARTITION BY Data) AS Total FROM b
 ) SELECT Data,ProdutoID,PrecoTabela,CustoMedio,Peso,Limite,Total INTO #PD FROM a;
 CREATE UNIQUE CLUSTERED INDEX CX_PD ON #PD(Data,Limite);
 -- Amostragem sistematica de ate seis itens distintos: nenhum produto pode ocupar >=1/6 da distribuicao.
 IF EXISTS(SELECT 1 FROM #PD WHERE Peso*6>=Total)
    THROW 51707,'Catalogo elegivel insuficiente para selecao ponderada de itens distintos.',1;
 IF EXISTS(SELECT 1 FROM #Dia d WHERE NOT EXISTS(SELECT 1 FROM #CD c WHERE c.Data=d.Data)
    OR NOT EXISTS(SELECT 1 FROM #PD p WHERE p.Data=d.Data))
    THROW 51708,'Dia sem clientes/produtos elegiveis.',1;

 -- Cotacoes: escolhe dia, cliente ponderado e quantidade de itens deterministica.
 SELECT t.N,d.Data,c.ClienteID,c.VendedorID,c.FilialID,c.FatorDemanda,c.ProbConversao,
    3+CONVERT(INT,FLOOR(ni.U*4)) AS QtdItens,
    DATEADD(DAY,7+CONVERT(INT,FLOOR(val.U*15)),d.Data) AS Validade,
    st.U AS UStatus,
    CAST(NULL AS VARCHAR(20)) COLLATE DATABASE_DEFAULT AS StatusCotacao
 INTO #Q FROM stg.Tally t
 CROSS APPLY stg.fn_U(@Seed,'cot_dia',t.N) rd
 CROSS APPLY(SELECT TOP(1) Data FROM #Dia WHERE Limite>CONVERT(BIGINT,FLOOR(rd.U*@TotalDias)) ORDER BY Limite) d
 CROSS APPLY stg.fn_U(@Seed,'cot_cliente',t.N) rc
 CROSS APPLY(SELECT TOP(1) Total FROM #CD WHERE Data=d.Data ORDER BY Limite DESC) ct
 CROSS APPLY(SELECT TOP(1) * FROM #CD WHERE Data=d.Data AND Limite>CONVERT(BIGINT,FLOOR(rc.U*ct.Total)) ORDER BY Limite) c
 CROSS APPLY stg.fn_U(@Seed,'cot_itens',t.N) ni
 CROSS APPLY stg.fn_U(@Seed,'cot_validade',t.N) val
 CROSS APPLY stg.fn_U(@Seed,'cot_status',t.N) st
 WHERE t.N BETWEEN 1 AND @Qtd;
 IF (SELECT COUNT(*) FROM #Q)<>@Qtd THROW 51709,'Falha ao preparar cotacoes.',1;
 CREATE UNIQUE CLUSTERED INDEX CX_Q ON #Q(N);
 -- ProbConversao orienta aprovacao, NAO e conversao realizada em pedido.
 UPDATE #Q SET StatusCotacao=CASE WHEN UStatus<0.04 THEN 'CANCELADA'
   WHEN UStatus<0.04+ProbConversao*0.90 THEN 'APROVADA'
   WHEN Validade>@Df THEN 'ABERTA'
   WHEN UStatus<0.85 THEN 'PERDIDA' ELSE 'EXPIRADA' END;
 INSERT dbo.Cotacao(CotacaoCodigo,DataCotacao,ClienteID,VendedorID,FilialID,StatusCotacao,Validade,ValorCotacao,MotivoCancelamentoID)
 SELECT 'COT'+RIGHT('000000'+CONVERT(VARCHAR(6),q.N),6),q.Data,q.ClienteID,q.VendedorID,q.FilialID,
   q.StatusCotacao,q.Validade,0,
   CASE WHEN q.StatusCotacao IN ('CANCELADA','PERDIDA') THEN m.MotivoCancelamentoID END
 FROM #Q q CROSS JOIN dbo.MotivoCancelamento m WHERE m.Codigo='COT05';
 SET @Linhas=@@ROWCOUNT;
 IF @Linhas<>@Qtd THROW 51710,'Quantidade de cabecalhos incorreta.',1;

 -- Fracao inicial aleatoria + passos equidistantes: favorece giro alto sem repetir produto na cotacao.
 SELECT q.N,k.N AS NumeroItem,p.ProdutoID,
   CAST(CASE WHEN q.FatorDemanda<2 THEN 1+FLOOR(qty.U*15)
       WHEN q.FatorDemanda<6 THEN 15+FLOOR(qty.U*80) ELSE 80+FLOOR(qty.U*320) END AS DECIMAL(18,3)) AS Quantidade,
   CAST(p.PrecoTabela AS DECIMAL(18,4)) AS PrecoUnitario,p.CustoMedio,
   CAST(descn.U*0.08 AS DECIMAL(9,4)) AS DescontoPercentual
 INTO #Item FROM #Q q JOIN stg.Tally k ON k.N<=q.QtdItens
 CROSS APPLY stg.fn_U(@Seed,'cot_produto',q.N) rp
 CROSS APPLY(SELECT TOP(1) Total FROM #PD WHERE Data=q.Data ORDER BY Limite DESC) pt
 CROSS APPLY(SELECT (rp.U+(k.N-1)*1.0/q.QtdItens)-FLOOR(rp.U+(k.N-1)*1.0/q.QtdItens) AS Fracao) fr
 CROSS APPLY(SELECT TOP(1) ProdutoID,PrecoTabela,CustoMedio FROM #PD
   WHERE Data=q.Data AND Limite>CONVERT(BIGINT,FLOOR(fr.Fracao*pt.Total)) ORDER BY Limite) p
 CROSS APPLY stg.fn_U(@Seed,'cot_quantidade',CONVERT(BIGINT,q.N)*10+k.N) qty
 CROSS APPLY stg.fn_U(@Seed,'cot_desconto',CONVERT(BIGINT,q.N)*10+k.N) descn;
 IF (SELECT COUNT_BIG(*) FROM #Item)<>(SELECT SUM(CONVERT(BIGINT,QtdItens)) FROM #Q)
    THROW 51711,'Quantidade de itens preparada incorreta.',1;
 IF EXISTS(SELECT 1 FROM #Item GROUP BY N,ProdutoID HAVING COUNT(*)>1)
    THROW 51712,'Produto repetido na mesma cotacao.',1;
 INSERT dbo.CotacaoItem(CotacaoID,ProdutoID,Quantidade,PrecoUnitario,Desconto,ValorBruto,ValorLiquido,MargemEstimada)
 SELECT c.CotacaoID,i.ProdutoID,i.Quantidade,i.PrecoUnitario,v.DescValor,v.Bruto,
    v.Bruto-v.DescValor,v.Bruto-v.DescValor-CAST(ROUND(i.Quantidade*i.CustoMedio,2) AS DECIMAL(18,2))
 FROM #Item i JOIN dbo.Cotacao c ON c.CotacaoCodigo='COT'+RIGHT('000000'+CONVERT(VARCHAR(6),i.N),6)
 CROSS APPLY(SELECT CAST(ROUND(i.Quantidade*i.PrecoUnitario,2) AS DECIMAL(18,2)) AS Bruto,
     CAST(ROUND(ROUND(i.Quantidade*i.PrecoUnitario,2)*i.DescontoPercentual,2) AS DECIMAL(18,2)) AS DescValor) v;
 SET @Linhas+=@@ROWCOUNT;
 UPDATE c SET ValorCotacao=a.Total,DataAtualizacao=@Inicio
 FROM dbo.Cotacao c JOIN(SELECT CotacaoID,SUM(ValorLiquido) AS Total FROM dbo.CotacaoItem GROUP BY CotacaoID) a ON a.CotacaoID=c.CotacaoID;
 IF EXISTS(SELECT 1 FROM dbo.Cotacao c LEFT JOIN dbo.CotacaoItem i ON i.CotacaoID=c.CotacaoID
   GROUP BY c.CotacaoID,c.ValorCotacao HAVING COUNT(i.CotacaoItemID)=0 OR c.ValorCotacao<>SUM(i.ValorLiquido))
    THROW 51713,'Cabecalho/itens nao reconciliados.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '17_Insert_Quotations.sql','Cotacoes e itens',@Inicio,'OK',@Linhas,NULL;
 DROP TABLE #Dia; DROP TABLE #CD; DROP TABLE #PD; DROP TABLE #Q; DROP TABLE #Item;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#Dia') IS NOT NULL DROP TABLE #Dia;
 IF OBJECT_ID('tempdb..#CD') IS NOT NULL DROP TABLE #CD;
 IF OBJECT_ID('tempdb..#PD') IS NOT NULL DROP TABLE #PD;
 IF OBJECT_ID('tempdb..#Q') IS NOT NULL DROP TABLE #Q;
 IF OBJECT_ID('tempdb..#Item') IS NOT NULL DROP TABLE #Item;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '17_Insert_Quotations.sql','Cotacoes e itens',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT COUNT_BIG(*) AS Cotacoes,MIN(DataCotacao) AS PrimeiraCotacao,MAX(DataCotacao) AS UltimaCotacao FROM dbo.Cotacao;
SELECT COUNT_BIG(*) AS ItensCotacao,MIN(Quantidade) AS MenorQuantidade,MAX(Quantidade) AS MaiorQuantidade FROM dbo.CotacaoItem;
SELECT StatusCotacao,COUNT_BIG(*) AS Quantidade,SUM(ValorCotacao) AS Valor FROM dbo.Cotacao GROUP BY StatusCotacao;
SELECT YEAR(DataCotacao) AS Ano,MONTH(DataCotacao) AS Mes,COUNT_BIG(*) AS Cotacoes,SUM(ValorCotacao) AS Valor
FROM dbo.Cotacao GROUP BY YEAR(DataCotacao),MONTH(DataCotacao) ORDER BY Ano,Mes;
-- Esperado ZERO em cada regra abaixo.
SELECT 'Cliente fora da vigencia' AS Regra,COUNT_BIG(*) AS Ocorrencias
FROM dbo.Cotacao q JOIN dbo.Cliente c ON c.ClienteID=q.ClienteID
WHERE q.DataCotacao<c.DataCadastro OR q.DataCotacao>=c.DataInativacao
UNION ALL
SELECT 'Produto fora da vigencia',COUNT_BIG(*) FROM dbo.Cotacao q JOIN dbo.CotacaoItem i ON i.CotacaoID=q.CotacaoID
JOIN dbo.Produto p ON p.ProdutoID=i.ProdutoID WHERE q.DataCotacao<p.DataCadastro OR q.DataCotacao>=p.DataDescontinuacao
UNION ALL
SELECT 'Responsavel comercial historico divergente',COUNT_BIG(*) FROM dbo.Cotacao q WHERE NOT EXISTS(
 SELECT 1 FROM dbo.ClienteVendedorHistorico h WHERE h.ClienteID=q.ClienteID AND h.VendedorID=q.VendedorID
 AND h.DataInicio<=q.DataCotacao AND (h.DataFim IS NULL OR h.DataFim>=q.DataCotacao))
UNION ALL
SELECT 'Filial historica divergente',COUNT_BIG(*) FROM dbo.Cotacao q WHERE NOT EXISTS(
 SELECT 1 FROM dbo.VendedorHistorico h WHERE h.VendedorID=q.VendedorID AND h.FilialID=q.FilialID
 AND h.DataInicio<=q.DataCotacao AND (h.DataFim IS NULL OR h.DataFim>=q.DataCotacao));
GO

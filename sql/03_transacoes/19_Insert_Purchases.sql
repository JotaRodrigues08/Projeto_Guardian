-- GUARDIAN | 19_Insert_Purchases.sql | Revisao 1 | SQL Server
-- Dependencias: fornecedores 12, perfis 14, historicos 15, pedidos 18.
-- Somente Compra/CompraItem: NAO movimenta estoque neste arquivo.
-- Modelo sintetico de planejamento semanal: necessidade conhecida dos pedidos filhos.
-- Cada lote chega no maximo no primeiro dia de demanda da semana; estoque sera criado no 20.
-- Compras planejadas antecipadamente sao previsao sintetica (nao exigem pedido ja existente).
-- Quantidade = demanda semanal + UM lote de seguranca na primeira compra de produto/deposito.
-- Nao adiciona percentual extra em todas as semanas: evita acumulo artificial de sobras.
-- Excecao inicial/novos produtos: prazo de compra reduzido quando nao existe historico anterior.
-- Recebimentos no mesmo dia da demanda devem preceder saidas no script de estoque.
-- Custos sao sinteticos, do historico de preco/custo NA DATA DO RECEBIMENTO.
-- Todos os lotes desta carga sao recebidos integralmente. Pendencias/recebimentos parciais ficam para cenario posterior.
-- Reexecucao: bloqueia compras existentes. Nao sobrescreve nem limpa automaticamente.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
   @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
   @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Seed IS NULL OR @Di IS NULL OR @Df IS NULL THROW 51901,'Parametros invalidos.',1;
 IF EXISTS(SELECT 1 FROM dbo.Compra) OR EXISTS(SELECT 1 FROM dbo.CompraItem)
    THROW 51902,'Compras existentes: revisar antes de recarregar. Nenhum dado foi substituido.',1;
 IF EXISTS(SELECT 1 FROM dbo.EstoqueMovimentacao)
    THROW 51903,'Estoque ja carregado. Nao executar planejamento retroativo nesta revisao.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.PedidoItem)
    THROW 51904,'Execute/valide primeiro o 18 de pedidos.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Fornecedor WHERE Status='ATIVO')
    THROW 51905,'Fornecedores ausentes. Execute 12.',1;
 IF OBJECT_ID('tempdb..#Falhas19') IS NOT NULL DROP TABLE #Falhas19;
 IF OBJECT_ID('tempdb..#D19') IS NOT NULL DROP TABLE #D19;
 IF OBJECT_ID('tempdb..#F19') IS NOT NULL DROP TABLE #F19;
 IF OBJECT_ID('tempdb..#L19') IS NOT NULL DROP TABLE #L19;
 IF OBJECT_ID('tempdb..#H19') IS NOT NULL DROP TABLE #H19;
 BEGIN TRANSACTION;
 -- Produto/filial/deposito/semana: pedidos pais nao participam da demanda.
 ;WITH demanda AS(
   SELECT i.ProdutoID,p.FilialID,i.DepositoID,cal.InicioSemana,
      MIN(p.DataPedido) AS PrimeiraDemanda,SUM(i.Quantidade) AS QtdDemandada
   FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID
   JOIN dw.DimCalendario cal ON cal.Data=p.DataPedido
   WHERE p.PedidoTipo='FILHO' AND p.StatusPedido<>'CANCELADO' AND i.StatusItem<>'CANCELADO'
   GROUP BY i.ProdutoID,p.FilialID,i.DepositoID,cal.InicioSemana
 )
 SELECT d.*,ROW_NUMBER() OVER(PARTITION BY ProdutoID,FilialID,DepositoID ORDER BY InicioSemana) AS OrdemLote
 INTO #D19 FROM demanda d;
 IF NOT EXISTS(SELECT 1 FROM #D19) THROW 51906,'Nenhuma demanda elegivel.',1;
 IF EXISTS(SELECT 1 FROM #D19 x LEFT JOIN dbo.Deposito d ON d.DepositoID=x.DepositoID AND d.FilialID=x.FilialID
    WHERE d.DepositoID IS NULL) THROW 51907,'Pedido sem deposito coerente com a filial.',1;
 -- Fornecedores por especialidade, em ordem de codigo natural (sem depender de IDENTITY).
 SELECT FornecedorID,CategoriaFornecedor,
    ROW_NUMBER() OVER(PARTITION BY CategoriaFornecedor ORDER BY FornecedorCodigo) AS RN,
    COUNT(*) OVER(PARTITION BY CategoriaFornecedor) AS Total
 INTO #F19 FROM dbo.Fornecedor WHERE Status='ATIVO';
 CREATE INDEX IX_F19 ON #F19(CategoriaFornecedor,RN);
 IF EXISTS(SELECT 1 FROM #D19 d JOIN dbo.Produto p ON p.ProdutoID=d.ProdutoID
    JOIN dbo.LinhaProduto l ON l.LinhaID=p.LinhaID JOIN dbo.FamiliaProduto fm ON fm.FamiliaID=l.FamiliaID
    JOIN dbo.CategoriaProduto c ON c.CategoriaID=fm.CategoriaID
    WHERE NOT EXISTS(SELECT 1 FROM #F19 f WHERE f.CategoriaFornecedor=c.Nome))
    THROW 51908,'Categoria demandada sem fornecedor especializado.',1;
 ;WITH base AS(
 SELECT d.*,p.DataCadastro,p.DataDescontinuacao,p.ProdutoCodigo,g.PrazoReposicaoDias,g.LoteBaseUnidades,
    c.Nome AS Categoria,
    CASE WHEN d.OrdemLote=1 THEN d.QtdDemandada+g.LoteBaseUnidades ELSE d.QtdDemandada END AS Quantidade,
    CASE WHEN DATEADD(DAY,-2,d.PrimeiraDemanda)<p.DataCadastro THEN p.DataCadastro
         WHEN DATEADD(DAY,-2,d.PrimeiraDemanda)<@Di THEN @Di ELSE DATEADD(DAY,-2,d.PrimeiraDemanda) END AS Recebimento
 FROM #D19 d JOIN dbo.Produto p ON p.ProdutoID=d.ProdutoID
 JOIN stg.Gen_ProdutoPerfil g ON g.ProdutoID=p.ProdutoID AND g.Seed=@Seed
 JOIN dbo.LinhaProduto l ON l.LinhaID=p.LinhaID
 JOIN dbo.FamiliaProduto fm ON fm.FamiliaID=l.FamiliaID
 JOIN dbo.CategoriaProduto c ON c.CategoriaID=fm.CategoriaID
 ),datas AS(
 SELECT b.*,
    CASE WHEN DATEADD(DAY,-PrazoReposicaoDias,Recebimento)<DataCadastro THEN DataCadastro
         WHEN DATEADD(DAY,-PrazoReposicaoDias,Recebimento)<@Di THEN @Di
         ELSE DATEADD(DAY,-PrazoReposicaoDias,Recebimento) END AS Compra
 FROM base b
 )
 SELECT b.ProdutoID,b.FilialID,b.DepositoID,b.InicioSemana,b.PrimeiraDemanda,b.QtdDemandada,b.Quantidade,
    b.Compra AS DataCompra,b.Recebimento AS DataRecebimento,f.FornecedorID,h.CustoMedio AS CustoUnitario,
    b.PrazoReposicaoDias
 INTO #L19 FROM datas b
 CROSS APPLY stg.fn_U(@Seed,'cmp_fornecedor',CONVERT(BIGINT,SUBSTRING(b.ProdutoCodigo,4,6))) rnd
 CROSS APPLY(SELECT TOP(1) Total FROM #F19 WHERE CategoriaFornecedor=b.Categoria ORDER BY RN) tot
 JOIN #F19 f ON f.CategoriaFornecedor=b.Categoria AND f.RN=1+CONVERT(INT,FLOOR(rnd.U*tot.Total))
 JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=b.ProdutoID AND h.DataInicio<=b.Recebimento
    AND (h.DataFim IS NULL OR h.DataFim>=b.Recebimento);
 IF (SELECT COUNT(*) FROM #L19)<>(SELECT COUNT(*) FROM #D19)
    THROW 51909,'Perfil, fornecedor ou custo historico ausente/sobreposto.',1;
 IF EXISTS(SELECT 1 FROM #L19 x JOIN dbo.Fornecedor f ON f.FornecedorID=x.FornecedorID
    JOIN dbo.Produto p ON p.ProdutoID=x.ProdutoID
    WHERE x.DataCompra<f.DataCadastro OR x.DataCompra<p.DataCadastro
       OR x.DataCompra<@Di OR x.DataRecebimento>@Df OR x.DataRecebimento<x.DataCompra
       OR x.DataRecebimento>x.PrimeiraDemanda
       OR x.DataRecebimento>=p.DataDescontinuacao OR x.CustoUnitario<=0)
    THROW 51910,'Datas/custo incompativeis com abastecimento inicial.',1;
 -- Agrupa produtos somente quando fornecedor, filial, deposito e datas coincidem.
 ;WITH h AS(
 SELECT DISTINCT FornecedorID,FilialID,DepositoID,DataCompra,DataRecebimento FROM #L19
 )
 SELECT ROW_NUMBER() OVER(ORDER BY DataCompra,DataRecebimento,FornecedorID,FilialID,DepositoID) AS N,* INTO #H19 FROM h;
 INSERT dbo.Compra(FornecedorID,FilialID,DepositoID,DataCompra,DataPrevistaEntrega,DataRecebimento,
    NumeroDocumento,StatusCompra,ValorTotal)
 SELECT FornecedorID,FilialID,DepositoID,DataCompra,DataRecebimento,DataRecebimento,
    'CMP'+RIGHT('000000000'+CONVERT(VARCHAR(9),N),9),'RECEBIDA',0 FROM #H19;
 SET @Linhas=@@ROWCOUNT;
 -- Mesmo produto pode aparecer em lotes de planejamento diferentes: agrega por documento/produto
 -- antes de inserir, respeitando UNIQUE(CompraID, ProdutoID).
 ;WITH itens AS(
 SELECT h.N,l.ProdutoID,SUM(l.Quantidade) AS Quantidade,MIN(l.CustoUnitario) AS CustoUnitario,
    MAX(l.CustoUnitario) AS CustoMaximo
 FROM #L19 l JOIN #H19 h ON h.FornecedorID=l.FornecedorID AND h.FilialID=l.FilialID
    AND h.DepositoID=l.DepositoID AND h.DataCompra=l.DataCompra AND h.DataRecebimento=l.DataRecebimento
 GROUP BY h.N,l.ProdutoID
 )
 INSERT dbo.CompraItem(CompraID,ProdutoID,Quantidade,CustoUnitario,ValorTotal)
 SELECT c.CompraID,i.ProdutoID,i.Quantidade,i.CustoUnitario,
    CAST(ROUND(i.Quantidade*i.CustoUnitario,2) AS DECIMAL(18,2))
 FROM itens i JOIN #H19 h ON h.N=i.N
 JOIN dbo.Compra c ON c.FornecedorID=h.FornecedorID
    AND c.NumeroDocumento='CMP'+RIGHT('000000000'+CONVERT(VARCHAR(9),h.N),9)
 WHERE i.CustoUnitario=i.CustoMaximo;
 SET @Linhas+=@@ROWCOUNT;
 UPDATE c SET ValorTotal=a.Total,DataAtualizacao=@Inicio
 FROM dbo.Compra c JOIN(SELECT CompraID,SUM(ValorTotal) AS Total FROM dbo.CompraItem GROUP BY CompraID) a ON a.CompraID=c.CompraID;
 IF EXISTS(SELECT 1 FROM dbo.Compra c LEFT JOIN dbo.CompraItem i ON i.CompraID=c.CompraID
    GROUP BY c.CompraID,c.ValorTotal HAVING COUNT(i.CompraItemID)=0 OR c.ValorTotal<>SUM(i.ValorTotal))
    THROW 51911,'Compras sem itens ou valor nao reconciliado.',1;
 -- Compara demanda cumulativa x fornecimento cumulativo em TODAS as datas com demanda.
 ;WITH di AS(
 SELECT i.ProdutoID,p.FilialID,i.DepositoID,p.DataPedido AS Data,SUM(i.Quantidade) AS Qtd
 FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID
 WHERE p.PedidoTipo='FILHO' AND p.StatusPedido<>'CANCELADO' AND i.StatusItem<>'CANCELADO'
 GROUP BY i.ProdutoID,p.FilialID,i.DepositoID,p.DataPedido
 ),cu AS(
 SELECT *,SUM(Qtd) OVER(PARTITION BY ProdutoID,FilialID,DepositoID ORDER BY Data ROWS UNBOUNDED PRECEDING) AS DemandaAcumulada FROM di
 )
 SELECT COUNT_BIG(*) AS Falhas INTO #Falhas19 FROM cu d
 WHERE d.DemandaAcumulada>ISNULL((SELECT SUM(i.Quantidade) FROM dbo.CompraItem i
   JOIN dbo.Compra c ON c.CompraID=i.CompraID
   WHERE i.ProdutoID=d.ProdutoID AND c.FilialID=d.FilialID AND c.DepositoID=d.DepositoID
     AND c.DataRecebimento<=d.Data AND c.StatusCompra='RECEBIDA'),0);
 IF EXISTS(SELECT 1 FROM #Falhas19 WHERE Falhas>0)
    THROW 51912,'Abastecimento cumulativo insuficiente antes de uma demanda.',1;
 DROP TABLE #Falhas19;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '19_Insert_Purchases.sql','Compras recebidas planejadas pela demanda',@Inicio,'OK',@Linhas,NULL;
 SELECT COUNT(*) AS LotesPlanejados,
   SUM(CASE WHEN DATEDIFF(DAY,DataCompra,DataRecebimento)<PrazoReposicaoDias THEN 1 ELSE 0 END) AS LotesComPrazoReduzidoInicial
 FROM #L19;
 DROP TABLE #D19; DROP TABLE #F19; DROP TABLE #L19; DROP TABLE #H19;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#D19') IS NOT NULL DROP TABLE #D19;
 IF OBJECT_ID('tempdb..#F19') IS NOT NULL DROP TABLE #F19;
 IF OBJECT_ID('tempdb..#L19') IS NOT NULL DROP TABLE #L19;
 IF OBJECT_ID('tempdb..#H19') IS NOT NULL DROP TABLE #H19;
 IF OBJECT_ID('tempdb..#Falhas19') IS NOT NULL DROP TABLE #Falhas19;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '19_Insert_Purchases.sql','Compras recebidas planejadas pela demanda',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
SELECT COUNT_BIG(*) AS Compras,SUM(ValorTotal) AS ValorCompras,MIN(DataCompra) AS PrimeiraCompra,
   MAX(DataRecebimento) AS UltimoRecebimento FROM dbo.Compra;
SELECT COUNT_BIG(*) AS ItensCompra,SUM(Quantidade) AS QuantidadeComprada,SUM(ValorTotal) AS ValorItens FROM dbo.CompraItem;
SELECT f.FilialCodigo,COUNT_BIG(*) AS Compras,SUM(c.ValorTotal) AS Valor FROM dbo.Compra c
 JOIN dbo.Filial f ON f.FilialID=c.FilialID GROUP BY f.FilialCodigo;
SELECT StatusCompra,COUNT_BIG(*) AS Quantidade FROM dbo.Compra GROUP BY StatusCompra;
-- Zero esperado; ainda NAO e validacao de saldo fisico de estoque, que sera carregado no 20.
SELECT 'Recebimento antes da compra' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.Compra WHERE DataRecebimento<DataCompra
UNION ALL SELECT 'Deposito de outra filial',COUNT_BIG(*) FROM dbo.Compra c
JOIN dbo.Deposito d ON d.DepositoID=c.DepositoID WHERE d.FilialID<>c.FilialID
UNION ALL SELECT 'Item comprado antes do cadastro do produto',COUNT_BIG(*) FROM dbo.CompraItem i
JOIN dbo.Compra c ON c.CompraID=i.CompraID JOIN dbo.Produto p ON p.ProdutoID=i.ProdutoID WHERE c.DataCompra<p.DataCadastro;
GO

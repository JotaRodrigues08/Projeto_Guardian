-- GUARDIAN | 18_Insert_Orders.sql | Revisao 1 | SQL Server
-- Dependencia: 17_Insert_Quotations concluido. Sem NF, venda, expedicao ou estoque nesta carga.
-- Ate 15000 negociacoes PAI e 2 FILHOS por pai. Itens EXCLUSIVAMENTE nos filhos.
-- Os dois filhos representam lotes operacionais/faturamentos distintos na mesma filial.
-- DataPedido = DataCotacao nesta simulacao: negociacao aprovada no proprio dia.
-- Regra explicita: nao inventa dias posteriores que ultrapassem vigencia/preco/responsavel.
-- Parcial: converte 80% da quantidade de cada item (inteiro, minimo 1); restante fica na cotacao.
-- Cerca de 20% das cotacoes selecionadas sao parciais (hash, nao percentual exato).
-- MUDANCA DOCUMENTADA: acrescenta PedidoItem.CotacaoItemID (BIGINT NULL) + FK/indice.
-- Rastreabilidade item cotacao -> item pedido; manter essa coluna no DDL consolidado.
-- Novas linhas continuam compativeis com a limpeza do 16 (PedidoItem antes de CotacaoItem).
-- Reexecucao segura: interrompe se ja existirem pedidos; nao exclui nem sobrescreve.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 IF EXISTS(SELECT 1 FROM dbo.Pedido) OR EXISTS(SELECT 1 FROM dbo.PedidoItem)
    THROW 51801,'Pedidos ja existentes. Nao duplicar; planejar recarga antes de prosseguir.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Cotacao WHERE StatusCotacao='APROVADA')
    THROW 51802,'Nao ha cotacoes aprovadas. Execute/valide o 17.',1;
 DECLARE @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED'));
 IF @Seed IS NULL THROW 51803,'SEED invalida.',1;
 IF OBJECT_ID('tempdb..#O18') IS NOT NULL DROP TABLE #O18;
 IF OBJECT_ID('tempdb..#L18') IS NOT NULL DROP TABLE #L18;
 IF OBJECT_ID('tempdb..#I18') IS NOT NULL DROP TABLE #I18;
 -- DDL separado do DML para compilar referencia a coluna nova via SQL dinamico.
 IF COL_LENGTH('dbo.PedidoItem','CotacaoItemID') IS NULL
    ALTER TABLE dbo.PedidoItem ADD CotacaoItemID BIGINT NULL;
 IF OBJECT_ID('dbo.FK_PedidoItem_CotacaoItem_Origem','F') IS NULL
    EXEC(N'ALTER TABLE dbo.PedidoItem WITH CHECK ADD CONSTRAINT FK_PedidoItem_CotacaoItem_Origem FOREIGN KEY(CotacaoItemID) REFERENCES dbo.CotacaoItem(CotacaoItemID);');
 IF NOT EXISTS(SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('dbo.PedidoItem') AND name='IX_PedidoItem_CotacaoItem')
    EXEC(N'CREATE INDEX IX_PedidoItem_CotacaoItem ON dbo.PedidoItem(CotacaoItemID) WHERE CotacaoItemID IS NOT NULL;');
 BEGIN TRANSACTION;
 ;WITH candidatas AS(
    SELECT TOP(15000) c.CotacaoID,c.CotacaoCodigo,c.ClienteID,c.VendedorID,c.FilialID,c.DataCotacao,
       cl.CondicaoPagamentoID
    FROM dbo.Cotacao c JOIN dbo.Cliente cl ON cl.ClienteID=c.ClienteID
    WHERE c.StatusCotacao='APROVADA'
      AND EXISTS(SELECT 1 FROM dbo.CotacaoItem i WHERE i.CotacaoID=c.CotacaoID AND i.Quantidade>=4)
    ORDER BY c.CotacaoCodigo
 )
 SELECT ROW_NUMBER() OVER(ORDER BY mix.U,c.CotacaoCodigo) AS N,c.*,
    CAST(CASE WHEN part.U<0.20 THEN 1 ELSE 0 END AS BIT) AS Parcial,
    dep.DepositoID
 INTO #O18 FROM candidatas c
 CROSS APPLY stg.fn_U(@Seed,'ped_ordem',CONVERT(BIGINT,SUBSTRING(c.CotacaoCodigo,4,6))) mix
 CROSS APPLY stg.fn_U(@Seed,'ped_parcial',CONVERT(BIGINT,SUBSTRING(c.CotacaoCodigo,4,6))) part
 OUTER APPLY(SELECT TOP(1) DepositoID FROM dbo.Deposito d
    WHERE d.FilialID=c.FilialID AND d.TipoDeposito='PRINCIPAL' ORDER BY DepositoCodigo) dep;
 DECLARE @Pais INT=(SELECT COUNT(*) FROM #O18);
 IF @Pais=0 THROW 51804,'Nenhuma cotacao elegivel para divisao operacional.',1;
 IF EXISTS(SELECT 1 FROM #O18 WHERE DepositoID IS NULL)
    THROW 51805,'Filial sem deposito principal.',1;
 -- Verificar coerencia temporal no proprio dia da negociacao.
 IF EXISTS(SELECT 1 FROM #O18 o JOIN dbo.Cliente c ON c.ClienteID=o.ClienteID
    WHERE o.DataCotacao<c.DataCadastro OR o.DataCotacao>=c.DataInativacao)
    THROW 51806,'Cliente fora de vigencia.',1;
 IF EXISTS(SELECT 1 FROM #O18 o WHERE NOT EXISTS(SELECT 1 FROM dbo.VendedorHistorico h
    JOIN dbo.Vendedor v ON v.VendedorID=h.VendedorID WHERE h.VendedorID=o.VendedorID AND h.FilialID=o.FilialID
      AND h.DataInicio<=o.DataCotacao AND (h.DataFim IS NULL OR h.DataFim>=o.DataCotacao)
      AND v.DataAdmissao<=o.DataCotacao AND (v.DataDesligamento IS NULL OR v.DataDesligamento>=o.DataCotacao)))
    THROW 51807,'Responsavel/filial sem vigencia no pedido.',1;
 -- OBSERVACAO: escolha TOP por codigo favoreceria datas apenas se codigo fosse cronologico;
 -- no 17, os codigos tem datas hash distribuidas em todo o periodo.
 INSERT dbo.Pedido(PedidoCodigo,PedidoPaiID,PedidoTipo,CotacaoID,ClienteID,VendedorID,FilialID,
    CondicaoPagamentoID,DataPedido,StatusPedido,ValorPedido,MotivoCancelamentoID)
 SELECT 'PAI'+RIGHT('000000'+CONVERT(VARCHAR(6),N),6),NULL,'PAI',CotacaoID,ClienteID,VendedorID,FilialID,
    CondicaoPagamentoID,DataCotacao,'DIVIDIDO',0,NULL FROM #O18;
 SET @Linhas+=@@ROWCOUNT;
 INSERT dbo.Pedido(PedidoCodigo,PedidoPaiID,PedidoTipo,CotacaoID,ClienteID,VendedorID,FilialID,
    CondicaoPagamentoID,DataPedido,StatusPedido,ValorPedido,MotivoCancelamentoID)
 SELECT 'FIL'+RIGHT('000000'+CONVERT(VARCHAR(6),o.N),6)+'-'+CONVERT(VARCHAR(1),k.K),p.PedidoID,'FILHO',NULL,
    o.ClienteID,o.VendedorID,o.FilialID,o.CondicaoPagamentoID,o.DataCotacao,'ABERTO',0,NULL
 FROM #O18 o JOIN dbo.Pedido p ON p.PedidoCodigo='PAI'+RIGHT('000000'+CONVERT(VARCHAR(6),o.N),6)
 CROSS JOIN(VALUES(1),(2)) k(K);
 SET @Linhas+=@@ROWCOUNT;
 -- Preparar quantidade comercial convertida; so divide quando ha unidades inteiras.
 SELECT o.N,o.CotacaoID,o.DataCotacao,o.DepositoID,i.CotacaoItemID,i.ProdutoID,i.PrecoUnitario,
    i.Quantidade AS QuantidadeCotada,
    CAST(CASE WHEN o.Parcial=1 THEN CASE WHEN FLOOR(i.Quantidade*0.80)<1 THEN 1 ELSE FLOOR(i.Quantidade*0.80) END
         ELSE i.Quantidade END AS DECIMAL(18,3)) AS QuantidadeConvertida,
    i.Desconto AS DescontoCotado
 INTO #L18 FROM #O18 o JOIN dbo.CotacaoItem i ON i.CotacaoID=o.CotacaoID;
 IF EXISTS(SELECT 1 FROM #L18 l JOIN dbo.Produto p ON p.ProdutoID=l.ProdutoID
    WHERE l.DataCotacao<p.DataCadastro OR l.DataCotacao>=p.DataDescontinuacao)
    THROW 51808,'Produto fora de vigencia.',1;
 IF EXISTS(SELECT 1 FROM #L18 l WHERE (SELECT COUNT(*) FROM dbo.ProdutoPrecoHistorico h
    WHERE h.ProdutoID=l.ProdutoID AND h.DataInicio<=l.DataCotacao AND (h.DataFim IS NULL OR h.DataFim>=l.DataCotacao))<>1)
    THROW 51809,'Custo historico ausente ou sobreposto.',1;
 ;WITH totais AS(
 SELECT l.*,CAST(ROUND(l.DescontoCotado*l.QuantidadeConvertida/l.QuantidadeCotada,2) AS DECIMAL(18,2)) AS DescontoConvertido,
    FLOOR(l.QuantidadeConvertida/2) AS QtdFilho2 FROM #L18 l
 ),divisao AS(
 SELECT t.*,k.K,CAST(CASE k.K WHEN 1 THEN QuantidadeConvertida-QtdFilho2 ELSE QtdFilho2 END AS DECIMAL(18,3)) AS Quantidade
 FROM totais t CROSS JOIN(VALUES(1),(2)) k(K)
 ),valores AS(
 SELECT d.*,CAST(ROUND(DescontoConvertido*(QuantidadeConvertida-QtdFilho2)/QuantidadeConvertida,2) AS DECIMAL(18,2)) AS DescontoFilho1
 FROM divisao d WHERE Quantidade>0
 )
 SELECT v.N,v.K,v.CotacaoItemID,v.ProdutoID,v.DepositoID,v.Quantidade,v.PrecoUnitario,
    CAST(CASE v.K WHEN 1 THEN v.DescontoFilho1 ELSE v.DescontoConvertido-v.DescontoFilho1 END AS DECIMAL(18,2)) AS Desconto,
    CAST(ROUND(v.Quantidade*v.PrecoUnitario,2) AS DECIMAL(18,2)) AS ValorBruto,
    CAST(ROUND(v.Quantidade*h.CustoMedio,2) AS DECIMAL(18,2)) AS Custo
 INTO #I18 FROM valores v JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=v.ProdutoID
    AND h.DataInicio<=v.DataCotacao AND (h.DataFim IS NULL OR h.DataFim>=v.DataCotacao);
 -- SQL dinamico necessario quando CotacaoItemID foi criada na mesma execucao do batch.
 EXEC sys.sp_executesql N'
 INSERT dbo.PedidoItem(PedidoID,PedidoTipo,ProdutoID,DepositoID,Quantidade,PrecoUnitario,Desconto,
    ValorBruto,ValorLiquido,Custo,StatusItem,CotacaoItemID)
 SELECT p.PedidoID,''FILHO'',i.ProdutoID,i.DepositoID,i.Quantidade,i.PrecoUnitario,i.Desconto,
    i.ValorBruto,i.ValorBruto-i.Desconto,i.Custo,''ABERTO'',i.CotacaoItemID
 FROM #I18 i JOIN dbo.Pedido p ON p.PedidoCodigo=''FIL''+RIGHT(''000000''+CONVERT(VARCHAR(6),i.N),6)+''-''+CONVERT(VARCHAR(1),i.K);';
 SET @Linhas+=(SELECT COUNT_BIG(*) FROM #I18);
 UPDATE p SET ValorPedido=a.Total,DataAtualizacao=@Inicio
 FROM dbo.Pedido p JOIN(SELECT PedidoID,SUM(ValorLiquido) AS Total FROM dbo.PedidoItem GROUP BY PedidoID) a
 ON a.PedidoID=p.PedidoID;
 UPDATE pai SET ValorPedido=a.Total,DataAtualizacao=@Inicio
 FROM dbo.Pedido pai JOIN(SELECT PedidoPaiID,SUM(ValorPedido) AS Total FROM dbo.Pedido
    WHERE PedidoTipo='FILHO' GROUP BY PedidoPaiID) a ON a.PedidoPaiID=pai.PedidoID;
 UPDATE c SET StatusCotacao=CASE WHEN o.Parcial=1 THEN 'CONVERTIDA_PARCIAL' ELSE 'CONVERTIDA' END,
    DataAtualizacao=@Inicio FROM dbo.Cotacao c JOIN #O18 o ON o.CotacaoID=c.CotacaoID;
 IF (SELECT COUNT(*) FROM dbo.Pedido WHERE PedidoTipo='PAI')<>@Pais
 OR (SELECT COUNT(*) FROM dbo.Pedido WHERE PedidoTipo='FILHO')<>2*@Pais
    THROW 51810,'Contagem inesperada de pais/filhos.',1;
 IF EXISTS(SELECT 1 FROM dbo.Pedido p WHERE p.PedidoTipo='FILHO'
   AND NOT EXISTS(SELECT 1 FROM dbo.PedidoItem i WHERE i.PedidoID=p.PedidoID))
    THROW 51811,'Filho sem itens.',1;
 DECLARE @Divergencias BIGINT;
 EXEC sys.sp_executesql N'
 SELECT @D=COUNT_BIG(*) FROM #L18 l OUTER APPLY(
   SELECT SUM(i.Quantidade) AS Qtd FROM dbo.PedidoItem i WHERE i.CotacaoItemID=l.CotacaoItemID) a
 WHERE a.Qtd IS NULL OR a.Qtd<>l.QuantidadeConvertida OR a.Qtd>l.QuantidadeCotada;',
 N'@D BIGINT OUTPUT',@D=@Divergencias OUTPUT;
 IF @Divergencias<>0 THROW 51812,'Conversao de quantidade inconsistente.',1;
 IF EXISTS(SELECT 1 FROM dbo.Pedido p LEFT JOIN dbo.PedidoItem i ON i.PedidoID=p.PedidoID
    WHERE p.PedidoTipo='FILHO' GROUP BY p.PedidoID,p.ValorPedido
    HAVING p.ValorPedido<>SUM(i.ValorLiquido)) THROW 51813,'Valor filho nao reconciliado.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '18_Insert_Orders.sql','Pedidos pai/filho e itens',@Inicio,'OK',@Linhas,NULL;
 DROP TABLE #O18; DROP TABLE #L18; DROP TABLE #I18;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#O18') IS NOT NULL DROP TABLE #O18;
 IF OBJECT_ID('tempdb..#L18') IS NOT NULL DROP TABLE #L18;
 IF OBJECT_ID('tempdb..#I18') IS NOT NULL DROP TABLE #I18;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '18_Insert_Orders.sql','Pedidos pai/filho e itens',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- Nao somar valores de PAI e FILHO no mesmo indicador: duplicaria a negociacao.
SELECT PedidoTipo,COUNT_BIG(*) AS Quantidade,SUM(ValorPedido) AS ValorPorNivel FROM dbo.Pedido GROUP BY PedidoTipo;
SELECT COUNT_BIG(*) AS ItensOperacionais FROM dbo.PedidoItem;
SELECT StatusCotacao,COUNT_BIG(*) AS Quantidade FROM dbo.Cotacao GROUP BY StatusCotacao;
-- Esperado zero em cada regra.
SELECT 'Pai com quantidade de filhos diferente de dois' AS Regra,COUNT_BIG(*) AS Ocorrencias FROM dbo.Pedido p
WHERE p.PedidoTipo='PAI' AND (SELECT COUNT(*) FROM dbo.Pedido f WHERE f.PedidoPaiID=p.PedidoID)<>2
UNION ALL
SELECT 'Pai com valor divergente',COUNT_BIG(*) FROM dbo.Pedido p WHERE p.PedidoTipo='PAI'
AND p.ValorPedido<>(SELECT SUM(f.ValorPedido) FROM dbo.Pedido f WHERE f.PedidoPaiID=p.PedidoID)
UNION ALL
SELECT 'Itens indevidos no pai',COUNT_BIG(*) FROM dbo.PedidoItem i JOIN dbo.Pedido p ON p.PedidoID=i.PedidoID WHERE p.PedidoTipo='PAI';
GO

-- GUARDIAN | 16_Maintenance_And_Validation.sql | Revisao 1
-- EXECUTAR ESTE ARQUIVO NAO APAGA DADOS: cria/atualiza procedures e executa apenas validacao.
-- Substitui COMPLETAMENTE stg.usp_LimparDadosOLTP do 06.
-- Mudanca deliberada: nivel 1 preserva metas (planejamento) e TODOS os dados mestres/historicos/perfis.
-- Nivel 2 = nivel 1 + metas, cadastros gerados, historicos, perfis e marcador do 15.
-- Nivel 3 = nivel 2 + cadastros de apoio.
-- Preserva sempre: schemas, constraints, indices, parametros (exceto marcador no nivel 2/3),
-- Tally, DimCalendario, logs e regras de validacao.
-- Nao limpa DW. Se houver qualquer linha em outra tabela dw, bloqueia a limpeza real.
-- ATENCAO: backup/ambiente isolado; nunca executar limpeza durante outras cargas.
USE GuardianEPI;
GO
CREATE OR ALTER PROCEDURE stg.usp_LimparDadosOLTP
 @Nivel TINYINT=1,
 @Executar BIT=0,
 @Confirmacao VARCHAR(40)=NULL
AS
BEGIN
 SET NOCOUNT ON;
 SET XACT_ABORT ON;
 IF @Nivel IS NULL OR @Nivel NOT BETWEEN 1 AND 3
    THROW 51601,'Nivel deve ser 1, 2 ou 3.',1;
 IF @Executar IS NULL THROW 51602,'Executar deve ser 0 ou 1.',1;
 IF @@TRANCOUNT<>0 THROW 51603,'Execute esta rotina fora de outra transacao.',1;
 DECLARE @Plano TABLE(Ordem INT PRIMARY KEY,Esquema SYSNAME,Tabela SYSNAME,Nivel TINYINT);
 INSERT @Plano VALUES
(1,'dbo','Recebimento',1),
 (2,'dbo','TituloReceberHistorico',1),
 (3,'dbo','TituloReceberParcela',1),
 (4,'dbo','TituloReceber',1),
 (5,'dbo','Renegociacao',1),
 (6,'dbo','Entrega',1),
 (7,'dbo','DevolucaoItem',1),
 (8,'dbo','Devolucao',1),
 (9,'dbo','VendaItem',1),
 (10,'dbo','Venda',1),
 (11,'dbo','NotaFiscalItem',1),
 (12,'dbo','NotaFiscal',1),
 (13,'dbo','Expedicao',1),
 (14,'dbo','EstoqueMovimentacao',1),
 (15,'dbo','CompraItem',1),
 (16,'dbo','Compra',1),
 (17,'dbo','PedidoItem',1),
 (18,'dbo','Pedido',1),
 (19,'dbo','CotacaoItem',1),
 (20,'dbo','Cotacao',1),
 (21,'dbo','MetaVendedor',2),
 (22,'stg','Gen_ClientePerfil',2),
 (23,'stg','Gen_ProdutoPerfil',2),
 (24,'stg','Gen_VendedorPerfil',2),
 (25,'dbo','ClienteSituacaoHistorico',2),
 (26,'dbo','ClienteVendedorHistorico',2),
 (27,'dbo','Cliente',2),
 (28,'dbo','VendedorHistorico',2),
 (29,'dbo','Vendedor',2),
 (30,'dbo','Gerente',2),
 (31,'dbo','Diretor',2),
 (32,'dbo','ProdutoSituacaoHistorico',2),
 (33,'dbo','ProdutoPrecoHistorico',2),
 (34,'dbo','Produto',2),
 (35,'dbo','LinhaProduto',2),
 (36,'dbo','FamiliaProduto',2),
 (37,'dbo','CategoriaProduto',2),
 (38,'dbo','Marca',2),
 (39,'dbo','Fabricante',2),
 (40,'dbo','Fornecedor',2),
 (41,'dbo','Transportadora',3),
 (42,'dbo','Subsegmento',3),
 (43,'dbo','Segmento',3),
 (44,'dbo','CondicaoPagamentoParcela',3),
 (45,'dbo','CondicaoPagamento',3),
 (46,'dbo','CanalVenda',3),
 (47,'dbo','Deposito',3),
 (48,'dbo','Filial',3),
 (49,'dbo','Regiao',3),
 (50,'dbo','Empresa',3),
 (51,'dbo','FormaPagamento',3),
 (52,'dbo','Banco',3),
 (53,'dbo','MotivoCancelamento',3),
 (54,'dbo','MotivoDevolucao',3),
 (55,'dbo','ClienteRiscoRegra',3);
 IF @Executar=0
 BEGIN
   SELECT Ordem,Esquema,Tabela,Nivel,
       CASE WHEN OBJECT_ID(QUOTENAME(Esquema)+'.'+QUOTENAME(Tabela),'U') IS NULL THEN 'TABELA AUSENTE - IGNORADA' ELSE 'PREVISTA PARA EXCLUSAO' END AS Acao
   FROM @Plano WHERE Nivel<=@Nivel ORDER BY Ordem;
   SELECT 'SIMULACAO: nenhum dado foi apagado.' AS Resultado,
       CASE WHEN @Nivel>=2 THEN 'Marcador HISTORICOS_15_APLICADOS tambem seria removido.' ELSE 'Metas e marcador do 15 preservados.' END AS Observacao;
   RETURN;
 END;
 IF @Confirmacao IS NULL OR @Confirmacao COLLATE Latin1_General_100_BIN2 <> 'APAGAR_DADOS_GUARDIAN'
    THROW 51604,'Limpeza real requer Confirmacao = APAGAR_DADOS_GUARDIAN.',1;
 DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@SQL NVARCHAR(MAX),@Objeto NVARCHAR(300),
    @Esquema SYSNAME,@Tabela SYSNAME,@I INT=1,@Max INT=(SELECT MAX(Ordem) FROM @Plano),
    @N BIGINT=0,@Total BIGINT=0,@TemDados BIT=0;
 DECLARE @Resumo TABLE(Ordem INT,Objeto NVARCHAR(300),LinhasExcluidas BIGINT);
 BEGIN TRY
   BEGIN TRANSACTION;
   -- Protecao contra DW carregado, sem usar estimativas de particoes.
   DECLARE @DW TABLE(Id INT IDENTITY(1,1),Nome NVARCHAR(300));
   INSERT @DW(Nome) SELECT QUOTENAME(s.name)+'.'+QUOTENAME(t.name)
     FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
     WHERE s.name='dw' AND t.name<>'DimCalendario';
   DECLARE @J INT=1,@JM INT=(SELECT COUNT(*) FROM @DW);
   WHILE @J<=@JM
   BEGIN
     SELECT @Objeto=Nome FROM @DW WHERE Id=@J;
     SET @TemDados=0;
     SET @SQL=N'SELECT @B=CASE WHEN EXISTS(SELECT 1 FROM '+@Objeto+N') THEN 1 ELSE 0 END;';
     EXEC sys.sp_executesql @SQL,N'@B BIT OUTPUT',@B=@TemDados OUTPUT;
     IF @TemDados=1 THROW 51605,'DW contem dados: definir estrategia de limpeza/reconciliacao do DW antes de apagar o OLTP.',1;
     SET @J+=1;
   END;
   WHILE @I<=@Max
   BEGIN
     SET @Tabela=NULL;
     SELECT @Esquema=Esquema,@Tabela=Tabela FROM @Plano WHERE Ordem=@I AND Nivel<=@Nivel;
     IF @Tabela IS NOT NULL
     BEGIN
       SET @Objeto=QUOTENAME(@Esquema)+'.'+QUOTENAME(@Tabela);
       IF OBJECT_ID(@Objeto,'U') IS NOT NULL
       BEGIN
         SET @N=0;
         -- Auto-FK de Pedido: filhos antes dos pais, constraints sempre habilitadas.
         IF @Esquema='dbo' AND @Tabela='Pedido'
           SET @SQL=N'DELETE dbo.Pedido WHERE PedidoPaiID IS NOT NULL; SET @D=@@ROWCOUNT; DELETE dbo.Pedido; SET @D=@D+@@ROWCOUNT;';
         ELSE SET @SQL=N'DELETE FROM '+@Objeto+N'; SET @D=@@ROWCOUNT;';
         EXEC sys.sp_executesql @SQL,N'@D BIGINT OUTPUT',@D=@N OUTPUT;
         SET @Total+=@N;
         INSERT @Resumo VALUES(@I,@Objeto,@N);
         -- So reinicia identity de tabelas que efetivamente tiveram linhas removidas.
         -- Limpeza e reseed na mesma transacao; nao usa TRUNCATE nem desabilita FKs.
         IF @N>0 AND EXISTS(SELECT 1 FROM sys.identity_columns WHERE object_id=OBJECT_ID(@Objeto))
         BEGIN
           SET @SQL=N'DBCC CHECKIDENT ('''+REPLACE(@Objeto,'''','''''')+N''', RESEED, 0) WITH NO_INFOMSGS;';
           EXEC sys.sp_executesql @SQL;
         END;
       END;
     END;
     SET @I+=1;
   END;
   IF @Nivel>=2
   BEGIN
     DELETE stg.Gen_Parametro WHERE ParametroNome='HISTORICOS_15_APLICADOS';
     SET @Total+=@@ROWCOUNT;
   END;
   COMMIT;
   EXEC audit.usp_RegistrarExecucao '16_Maintenance_And_Validation.sql','Limpeza explicita OLTP',@Inicio,'OK',@Total,NULL;
   SELECT * FROM @Resumo ORDER BY Ordem;
   SELECT @Total AS LinhasExcluidasIncluindoMarcador,@Nivel AS NivelExecutado;
 END TRY
 BEGIN CATCH
   IF XACT_STATE()<>0 ROLLBACK;
   DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
   EXEC audit.usp_RegistrarExecucao '16_Maintenance_And_Validation.sql','Limpeza explicita OLTP',@Inicio,'FALHA',0,@Erro;
   THROW;
 END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE audit.usp_ValidarDadosMestres
AS
BEGIN
 SET NOCOUNT ON;
 -- Esta validacao e de leitura: nao altera dados nem registra falso OK.
 IF OBJECT_ID('dbo.ClienteSituacaoHistorico','U') IS NULL OR OBJECT_ID('dbo.ProdutoSituacaoHistorico','U') IS NULL
    THROW 51610,'Execute o script 15 antes desta validacao.',1;
 CREATE TABLE #H(
   Tipo VARCHAR(30) COLLATE DATABASE_DEFAULT NOT NULL,EntidadeID INT NOT NULL,
   Inicio DATE NOT NULL,Fim DATE NULL
 );
 INSERT #H
 SELECT 'Vendedor',VendedorID,DataInicio,DataFim FROM dbo.VendedorHistorico
 UNION ALL SELECT 'ClienteVendedor',ClienteID,DataInicio,DataFim FROM dbo.ClienteVendedorHistorico
 UNION ALL SELECT 'ProdutoPreco',ProdutoID,DataInicio,DataFim FROM dbo.ProdutoPrecoHistorico
 UNION ALL SELECT 'ClienteSituacao',ClienteID,DataInicio,DataFim FROM dbo.ClienteSituacaoHistorico
 UNION ALL SELECT 'ProdutoSituacao',ProdutoID,DataInicio,DataFim FROM dbo.ProdutoSituacaoHistorico;
 CREATE TABLE #R(Regra VARCHAR(12),Descricao VARCHAR(200),Inconsistencias BIGINT);
 ;WITH h AS(
   SELECT *,ROW_NUMBER() OVER(PARTITION BY Tipo,EntidadeID ORDER BY Inicio) AS RN,
     LAG(Fim) OVER(PARTITION BY Tipo,EntidadeID ORDER BY Inicio) AS FimAnterior
   FROM #H
 )
 INSERT #R
 SELECT 'H01','Intervalos invalidos (fim anterior ao inicio)',COUNT_BIG(*) FROM #H WHERE Fim<Inicio
 UNION ALL
 SELECT 'H02','Sobreposicoes ou versao sem fim antes de outra versao',COUNT_BIG(*) FROM h
 WHERE RN>1 AND (FimAnterior IS NULL OR Inicio<=FimAnterior)
 UNION ALL
 SELECT 'H03','Lacunas entre versoes consecutivas',COUNT_BIG(*) FROM h
 WHERE RN>1 AND FimAnterior IS NOT NULL AND DATEDIFF(DAY,FimAnterior,Inicio)>1;
 ;WITH entidades AS(
   SELECT 'Vendedor' AS Tipo,VendedorID AS ID FROM dbo.Vendedor
   UNION ALL SELECT 'ClienteVendedor',ClienteID FROM dbo.Cliente
   UNION ALL SELECT 'ProdutoPreco',ProdutoID FROM dbo.Produto
   UNION ALL SELECT 'ClienteSituacao',ClienteID FROM dbo.Cliente
   UNION ALL SELECT 'ProdutoSituacao',ProdutoID FROM dbo.Produto
 )
 INSERT #R SELECT 'H04','Entidades sem exatamente uma versao corrente por tipo de historico',COUNT_BIG(*)
 FROM entidades e WHERE (SELECT COUNT(*) FROM #H h WHERE h.Tipo=e.Tipo AND h.EntidadeID=e.ID AND h.Fim IS NULL)<>1;
 INSERT #R
 SELECT 'H05','Vendedor atual diverge da alocacao corrente',COUNT_BIG(*)
 FROM dbo.Vendedor v JOIN dbo.VendedorHistorico h ON h.VendedorID=v.VendedorID AND h.DataFim IS NULL
 WHERE v.FilialID<>h.FilialID OR v.RegiaoID<>h.RegiaoID OR v.GerenteID<>h.GerenteID
 UNION ALL
 SELECT 'H06','Responsavel atual do cliente diverge do historico',COUNT_BIG(*)
 FROM dbo.Cliente c JOIN dbo.ClienteVendedorHistorico h ON h.ClienteID=c.ClienteID AND h.DataFim IS NULL
 WHERE c.VendedorID<>h.VendedorID
 UNION ALL
 SELECT 'H07','Preco/custo atual diverge do historico',COUNT_BIG(*)
 FROM dbo.Produto p JOIN dbo.ProdutoPrecoHistorico h ON h.ProdutoID=p.ProdutoID AND h.DataFim IS NULL
 WHERE p.PrecoTabela<>h.PrecoTabela OR p.CustoMedio<>h.CustoMedio
 UNION ALL
 SELECT 'H08','Situacao atual do cliente diverge do historico',COUNT_BIG(*)
 FROM dbo.Cliente c JOIN dbo.ClienteSituacaoHistorico h ON h.ClienteID=c.ClienteID AND h.DataFim IS NULL
 WHERE c.Status<>h.Status
 UNION ALL
 SELECT 'H09','Situacao atual do produto diverge do historico',COUNT_BIG(*)
 FROM dbo.Produto p JOIN dbo.ProdutoSituacaoHistorico h ON h.ProdutoID=p.ProdutoID AND h.DataFim IS NULL
 WHERE p.Status<>h.Status;
 INSERT #R
 SELECT 'M01','Metas sem exatamente uma alocacao historica na atribuicao mensal',COUNT_BIG(*)
 FROM dbo.MetaVendedor m JOIN dbo.Vendedor v ON v.VendedorID=m.VendedorID
 WHERE (SELECT COUNT(*) FROM dbo.VendedorHistorico h WHERE h.VendedorID=m.VendedorID
   AND h.DataInicio<=CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END
   AND (h.DataFim IS NULL OR h.DataFim>=CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END))<>1
 UNION ALL
 SELECT 'M02','Filial da meta difere da alocacao historica',COUNT_BIG(*)
 FROM dbo.MetaVendedor m JOIN dbo.Vendedor v ON v.VendedorID=m.VendedorID
 JOIN dbo.VendedorHistorico h ON h.VendedorID=m.VendedorID
   AND h.DataInicio<=CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END
   AND (h.DataFim IS NULL OR h.DataFim>=CASE WHEN v.DataAdmissao>m.Periodo THEN v.DataAdmissao ELSE m.Periodo END)
 WHERE m.FilialID<>h.FilialID;
 INSERT #R
 SELECT 'P01','Vendedores sem perfil de geracao',COUNT_BIG(*) FROM dbo.Vendedor v
 WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_VendedorPerfil p WHERE p.VendedorID=v.VendedorID)
 UNION ALL
 SELECT 'P02','Clientes sem perfil de geracao',COUNT_BIG(*) FROM dbo.Cliente c
 WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_ClientePerfil p WHERE p.ClienteID=c.ClienteID)
 UNION ALL
 SELECT 'P03','Produtos sem perfil de geracao',COUNT_BIG(*) FROM dbo.Produto p
 WHERE NOT EXISTS(SELECT 1 FROM stg.Gen_ProdutoPerfil g WHERE g.ProdutoID=p.ProdutoID)
 UNION ALL
 SELECT 'P04','Perfis com seed diferente da configurada',COUNT_BIG(*) FROM(
 SELECT Seed FROM stg.Gen_VendedorPerfil UNION ALL SELECT Seed FROM stg.Gen_ClientePerfil
 UNION ALL SELECT Seed FROM stg.Gen_ProdutoPerfil) x
 WHERE Seed<>TRY_CONVERT(INT,stg.fn_Param('SEED'));
 INSERT #R SELECT 'C01','Condicoes com quantidade/soma de parcelas divergentes',COUNT_BIG(*)
 FROM dbo.CondicaoPagamento c WHERE c.QtdParcelas<>(SELECT COUNT(*) FROM dbo.CondicaoPagamentoParcela p WHERE p.CondicaoPagamentoID=c.CondicaoPagamentoID)
 OR ISNULL((SELECT SUM(p.Percentual) FROM dbo.CondicaoPagamentoParcela p WHERE p.CondicaoPagamentoID=c.CondicaoPagamentoID),0)<>100;
 INSERT #R SELECT 'G01','Constraints FK/CHECK desabilitadas ou nao confiaveis',COUNT_BIG(*) FROM(
 SELECT is_disabled,is_not_trusted FROM sys.foreign_keys
 UNION ALL SELECT is_disabled,is_not_trusted FROM sys.check_constraints) q WHERE is_disabled=1 OR is_not_trusted=1;
 SELECT Regra,Descricao,Inconsistencias,
   CASE WHEN Inconsistencias=0 THEN 'OK' ELSE 'VERIFICAR' END AS StatusValidacao FROM #R ORDER BY Regra;
 SELECT SUM(Inconsistencias) AS TotalOcorrencias,
   CASE WHEN SUM(Inconsistencias)=0 THEN 'VALIDACOES IMPLEMENTADAS SEM OCORRENCIAS' ELSE 'REVISAR ANTES DAS TRANSACOES' END AS Resultado FROM #R;
 -- Total = ocorrencias de regras, nao quantidade de entidades distintas.
 DROP TABLE #H; DROP TABLE #R;
END;
GO
-- UNICA EXECUCAO AUTOMATICA: validacao de leitura. NENHUMA LIMPEZA E CHAMADA.
EXEC audit.usp_ValidarDadosMestres;
GO
/* EXEMPLOS SOMENTE COMENTADOS:
-- Simular a ordem de exclusao (nao apaga):
EXEC stg.usp_LimparDadosOLTP @Nivel=2;
-- EXCLUSAO REAL: so por decisao explicita do operador (retire o comentario conscientemente).
EXEC stg.usp_LimparDadosOLTP @Nivel=2,@Executar=1,@Confirmacao='APAGAR_DADOS_GUARDIAN';
-- Recarga nivel 2: 09 estrutura -> 10 clientes -> 11 produtos -> 12 fornecedores -> 13 metas -> 14 perfis -> 15 historicos.
-- Recarga nivel 3: 07 apoio -> mesma sequencia acima.
-- Calendario permanece: mudar periodo exige estrategia propria, nao alterar parametros silenciosamente.
-- Nao reexecutar o 06 depois deste arquivo: ele substituiria a procedure pela versao antiga.
*/

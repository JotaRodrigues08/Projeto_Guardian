-- 28A_Preflight_Deliveries_R2.sql | Leitura de metadados, sem alteracao de dados
-- Corrige truncamento do exportador: cada celula de Conteudo tem ate 2000 caracteres.
-- Exportar TODOS os resultados/linhas para JSON ou CSV. Nao exportar so uma selecao.
USE GuardianEPI;
GO
SET NOCOUNT ON;
DECLARE @Json NVARCHAR(MAX);
SELECT @Json=(
 SELECT
 TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM')) AS DataFim,
 TRY_CONVERT(DATE,stg.fn_Param('DATA_REFERENCIA')) AS DataReferencia,
 TRY_CONVERT(INT,stg.fn_Param('SEED')) AS Seed,
 JSON_QUERY((SELECT s.name AS Esquema,t.name AS Tabela,
 (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id=t.object_id AND p.index_id IN(0,1)) AS LinhasCatalogo,
 JSON_QUERY((SELECT c.column_id AS Ordem,c.name AS Coluna,TYPE_NAME(c.user_type_id) AS Tipo,
 c.max_length AS TamanhoBytes,c.precision AS Precisao,c.scale AS Escala,c.is_nullable AS AceitaNulo,
 c.is_identity AS Identidade,c.is_computed AS Calculada,dc.definition AS ValorPadrao,
 cmp.definition AS ExpressaoCalculada
 FROM sys.columns c LEFT JOIN sys.default_constraints dc ON dc.object_id=c.default_object_id
 LEFT JOIN sys.computed_columns cmp ON cmp.object_id=c.object_id AND cmp.column_id=c.column_id
 WHERE c.object_id=t.object_id ORDER BY c.column_id FOR JSON PATH)) AS Colunas,
 JSON_QUERY((SELECT name AS Restricao,definition AS Definicao,is_disabled AS Desabilitada,
 is_not_trusted AS NaoConfiavel FROM sys.check_constraints WHERE parent_object_id=t.object_id FOR JSON PATH)) AS Checks,
 JSON_QUERY((SELECT i.name AS Indice,i.is_unique AS Unico,i.is_primary_key AS ChavePrimaria,i.filter_definition AS Filtro,
 JSON_QUERY((SELECT c.name AS Coluna,ic.key_ordinal AS Ordem,ic.is_included_column AS Incluida
 FROM sys.index_columns ic JOIN sys.columns c ON c.object_id=ic.object_id AND c.column_id=ic.column_id
 WHERE ic.object_id=i.object_id AND ic.index_id=i.index_id ORDER BY ic.index_column_id FOR JSON PATH)) AS Colunas
 FROM sys.indexes i WHERE i.object_id=t.object_id AND i.index_id>0 FOR JSON PATH)) AS Indices
 FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id
 WHERE s.name IN('dbo','stg') AND (t.name LIKE '%Entreg%' OR t.name LIKE '%Exped%'
 OR t.name LIKE '%Transport%' OR t.name LIKE '%Pedido%' OR t.name LIKE '%Nota%'
 OR t.name LIKE '%Fiscal%' OR t.name LIKE '%Cliente%' OR t.name LIKE '%Filial%'
 OR t.name LIKE '%Calend%' OR t.name LIKE '%Param%' OR t.name LIKE '%Rota%'
 OR t.name LIKE '%Fatur%' OR t.name LIKE '%Venda%')
 ORDER BY s.name,t.name FOR JSON PATH)) AS Tabelas,
 JSON_QUERY((SELECT fk.name AS Restricao,SCHEMA_NAME(pt.schema_id) AS EsquemaOrigem,
 pt.name AS TabelaOrigem,pc.name AS ColunaOrigem,SCHEMA_NAME(rt.schema_id) AS EsquemaDestino,
 rt.name AS TabelaDestino,rc.name AS ColunaDestino,fkc.constraint_column_id AS Ordem,
 fk.is_disabled AS Desabilitada,fk.is_not_trusted AS NaoConfiavel
 FROM sys.foreign_keys fk JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id=fk.object_id
 JOIN sys.tables pt ON pt.object_id=fk.parent_object_id JOIN sys.tables rt ON rt.object_id=fk.referenced_object_id
 JOIN sys.columns pc ON pc.object_id=pt.object_id AND pc.column_id=fkc.parent_column_id
 JOIN sys.columns rc ON rc.object_id=rt.object_id AND rc.column_id=fkc.referenced_column_id
 WHERE SCHEMA_NAME(pt.schema_id) IN('dbo','stg') ORDER BY pt.name,fk.name,fkc.constraint_column_id FOR JSON PATH)) AS Relacionamentos,
 JSON_QUERY((SELECT s.name AS Esquema,o.name AS Objeto,o.type_desc AS Tipo,m.definition AS Definicao
 FROM sys.objects o JOIN sys.schemas s ON s.schema_id=o.schema_id
 LEFT JOIN sys.sql_modules m ON m.object_id=o.object_id
 WHERE s.name IN('dbo','stg') AND o.type IN('FN','IF','TF','P','TR','V') AND(
 o.name LIKE '%Entreg%' OR o.name LIKE '%Exped%' OR o.name LIKE '%Pedido%'
 OR o.name LIKE '%Prazo%' OR o.name IN('fn_U','fn_Param') OR o.type='TR')
 ORDER BY s.name,o.name FOR JSON PATH)) AS Modulos
 FOR JSON PATH,WITHOUT_ARRAY_WRAPPER);
IF ISJSON(@Json)<>1 THROW 52800,'Falha ao gerar JSON de metadados.',1;
;WITH partes AS(
 SELECT 1 AS Parte UNION ALL
 SELECT Parte+1 FROM partes WHERE Parte*2000<LEN(@Json)
)
SELECT Parte,CONVERT(INT,CEILING(LEN(@Json)/2000.0)) AS TotalPartes,
 LEN(@Json) AS TotalCaracteres,LEN(SUBSTRING(@Json,(Parte-1)*2000+1,2000)) AS CaracteresParte,
 SUBSTRING(@Json,(Parte-1)*2000+1,2000) AS Conteudo
FROM partes ORDER BY Parte OPTION(MAXRECURSION 0);
GO

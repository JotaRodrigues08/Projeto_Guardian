-- 06_CreateDimensions.sql | Guardian EPI | Infraestrutura de geracao (D27: este arquivo NAO cria dimensoes do DW; elas ficam em 21_CreateDW.sql)
-- Conteudo: parametros (seed/volumes), tabela de numeros, funcoes deterministicas, log e rotina de limpeza/recarga.
USE GuardianEPI;
GO
-- 1) PARAMETROS (editaveis; os scripts de carga leem daqui)
INSERT stg.Gen_Parametro (ParametroNome, ParametroValor, Descricao)
SELECT v.n, v.v, v.d
FROM (VALUES
 ('SEED','20260101',N'Semente global: mesma semente = mesmos dados'),
 ('DATA_INICIO','2024-01-01',N'Inicio do historico'),
 ('DATA_FIM','2026-10-31',N'Fim do historico'),
 ('DATA_REFERENCIA','2026-10-31',N'Data de referencia padrao da carteira (parametrizavel nas consultas)'),
 ('QTD_CLIENTES','1200',N'Minimo exigido: 1000'),
 ('QTD_PRODUTOS','2100',N'Minimo exigido: 2000'),
 ('QTD_VENDEDORES','56',N'Minimo exigido: 50'),
 ('QTD_GERENTES','8',N'Um por regiao comercial'),
 ('QTD_DIRETORES','3',N''),
 ('QTD_FORNECEDORES','120',N'Minimo exigido: 100'),
 ('PCT_CLIENTE_PEQUENO_MEDIO','0.80',N'Porte do cliente'),
 ('PCT_CLIENTE_GRANDE','0.15',N''),
 ('PCT_CLIENTE_ESTRATEGICO','0.05',N''),
 ('PCT_TITULOS_90MAIS_MIN','0.03',N'Titulos vencidos ha mais de 90 dias (faixa alvo)'),
 ('PCT_TITULOS_90MAIS_MAX','0.05',N'')
) v(n,v,d)
WHERE NOT EXISTS (SELECT 1 FROM stg.Gen_Parametro p WHERE p.ParametroNome = v.n);
GO
-- 2) TABELA DE NUMEROS (1..2.000.000) para geracao set-based (sem loops/cursores)
IF OBJECT_ID(N'stg.Tally', N'U') IS NULL
    CREATE TABLE stg.Tally (N INT NOT NULL CONSTRAINT PK_Tally PRIMARY KEY CLUSTERED);
GO
IF NOT EXISTS (SELECT 1 FROM stg.Tally)
BEGIN
    ;WITH n AS (
        SELECT TOP (2000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS N
        FROM sys.all_objects a CROSS JOIN sys.all_objects b)
    INSERT stg.Tally WITH (TABLOCK) (N) SELECT N FROM n;
END
GO
-- 3) FUNCOES DETERMINISTICAS
CREATE OR ALTER FUNCTION stg.fn_Param (@Nome VARCHAR(60)) RETURNS VARCHAR(200)
AS BEGIN RETURN (SELECT ParametroValor FROM stg.Gen_Parametro WHERE ParametroNome = @Nome); END;
GO
-- U em [0,1): depende apenas de (Seed, Stream, Key). Stream = nome do "fluxo" aleatorio (ex.: 'cli_porte').
CREATE OR ALTER FUNCTION stg.fn_U (@Seed INT, @Stream VARCHAR(40), @Key BIGINT)
RETURNS TABLE AS RETURN
SELECT CAST((CAST(SUBSTRING(HASHBYTES('SHA2_256', CONCAT(@Seed, '|', @Stream, '|', @Key)), 1, 4) AS INT) & 2147483647) / 2147483648.0 AS DECIMAL(12,10)) AS U;
GO
-- Inteiro uniforme em [@Min, @Max]
CREATE OR ALTER FUNCTION stg.fn_RandInt (@Seed INT, @Stream VARCHAR(40), @Key BIGINT, @Min INT, @Max INT)
RETURNS TABLE AS RETURN
SELECT @Min + CAST(FLOOR(u.U * (@Max - @Min + 1)) AS INT) AS V FROM stg.fn_U(@Seed, @Stream, @Key) u;
GO
-- 4) LOG DE EXECUCAO
CREATE OR ALTER PROCEDURE audit.usp_RegistrarExecucao
    @Script VARCHAR(100), @Etapa VARCHAR(100) = NULL, @Inicio DATETIME2(0), @Status VARCHAR(12) = 'OK',
    @Linhas BIGINT = NULL, @Mensagem VARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT audit.ExecucaoLog (Script, Etapa, InicioEm, FimEm, Status, LinhasAfetadas, Mensagem)
    VALUES (@Script, @Etapa, @Inicio, SYSDATETIME(), @Status, @Linhas, @Mensagem);
END;
GO
-- 5) LIMPEZA / RECARGA: apaga na ordem inversa das FKs e reinicia os IDENTITY.
--    @Nivel 1 = so transacoes | 2 = + cadastros gerados (clientes, produtos, vendedores...) | 3 = + dados de apoio
CREATE OR ALTER PROCEDURE stg.usp_LimparDadosOLTP @Nivel TINYINT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t TABLE (Ord INT IDENTITY(1,1), Tabela SYSNAME, Nivel TINYINT);
    INSERT @t (Tabela, Nivel) VALUES
     ('Recebimento',1),('TituloReceberHistorico',1),('TituloReceberParcela',1),('TituloReceber',1),('Renegociacao',1),
     ('Entrega',1),('DevolucaoItem',1),('Devolucao',1),('VendaItem',1),('Venda',1),('NotaFiscalItem',1),('NotaFiscal',1),
     ('Expedicao',1),('EstoqueMovimentacao',1),('CompraItem',1),('Compra',1),('PedidoItem',1),('Pedido',1),
     ('CotacaoItem',1),('Cotacao',1),('MetaVendedor',1),
     ('ClienteVendedorHistorico',2),('Cliente',2),('VendedorHistorico',2),('Vendedor',2),('Gerente',2),('Diretor',2),
     ('ProdutoPrecoHistorico',2),('Produto',2),('LinhaProduto',2),('FamiliaProduto',2),('CategoriaProduto',2),
     ('Marca',2),('Fabricante',2),('Fornecedor',2),
     ('Transportadora',3),('Subsegmento',3),('Segmento',3),('CondicaoPagamentoParcela',3),('CondicaoPagamento',3),
     ('CanalVenda',3),('Deposito',3),('Filial',3),('Regiao',3),('Empresa',3),('FormaPagamento',3),('Banco',3),
     ('MotivoCancelamento',3),('MotivoDevolucao',3),('ClienteRiscoRegra',3);
    DECLARE @i INT = 1, @max INT = (SELECT MAX(Ord) FROM @t), @tab SYSNAME, @sql NVARCHAR(400), @n INT;
    WHILE @i <= @max
    BEGIN
        SELECT @tab = Tabela FROM @t WHERE Ord = @i AND Nivel <= @Nivel;
        IF @tab IS NOT NULL
        BEGIN
            SET @n = 0;
            IF @tab = 'Pedido'   -- auto-relacao: filhos primeiro
            BEGIN
                DELETE dbo.Pedido WHERE PedidoPaiID IS NOT NULL; SET @n += @@ROWCOUNT;
            END;
            SET @sql = N'DELETE dbo.' + QUOTENAME(@tab) + N';';
            EXEC sys.sp_executesql @sql; SET @n += @@ROWCOUNT;
            IF @n > 0
            BEGIN
                SET @sql = N'DBCC CHECKIDENT (''dbo.' + @tab + N''', RESEED, 0) WITH NO_INFOMSGS;';
                EXEC sys.sp_executesql @sql;
            END;
        END;
        SET @tab = NULL; SET @i += 1;
    END;
END;
GO
DECLARE @ini DATETIME2(0) = SYSDATETIME();
EXEC audit.usp_RegistrarExecucao '06_CreateDimensions.sql', 'Infra de geracao', @ini, 'OK', NULL, NULL;
GO

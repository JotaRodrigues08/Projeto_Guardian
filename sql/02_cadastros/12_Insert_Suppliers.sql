-- GUARDIAN | 12_Insert_Suppliers.sql | Revisao 1
-- Cadastros totalmente sinteticos. Nomes explicitamente ficticios.
-- CNPJ numerico com primeiro DV deliberadamente invalido (mesma regra dos clientes).
-- Cidades/UF sao referencias geograficas; nao representam enderecos reais de empresas.
-- Apenas cadastro: associacoes produto/fornecedor surgirao nas compras.
-- Reexecutavel para o mesmo lote inicial; nao sobrescreve cadastros alterados.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Linhas BIGINT=0;
BEGIN TRY
 DECLARE @Qtd INT=TRY_CONVERT(INT,stg.fn_Param('QTD_FORNECEDORES')),
         @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
         @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO'));
 IF @Qtd IS NULL OR @Qtd<100 OR @Qtd>999999
    THROW 51201,'QTD_FORNECEDORES deve estar entre 100 e 999999.',1;
 IF @Seed IS NULL OR @Di IS NULL
    THROW 51202,'Parametros SEED/DATA_INICIO ausentes ou invalidos.',1;
 IF (SELECT COUNT(*) FROM stg.Tally WHERE N BETWEEN 1 AND @Qtd)<>@Qtd
    THROW 51203,'Tally insuficiente: execute o script 06.',1;
 IF OBJECT_ID('tempdb..#FornecedorEsperado') IS NOT NULL DROP TABLE #FornecedorEsperado;
 CREATE TABLE #FornecedorEsperado(
    Numero INT NOT NULL PRIMARY KEY,
    FornecedorCodigo VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
    CNPJ CHAR(14) COLLATE DATABASE_DEFAULT NOT NULL,
    RazaoSocial VARCHAR(150) COLLATE DATABASE_DEFAULT NOT NULL,
    NomeFantasia VARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL,
    CategoriaFornecedor VARCHAR(40) COLLATE DATABASE_DEFAULT NOT NULL,
    Cidade VARCHAR(80) COLLATE DATABASE_DEFAULT NOT NULL,
    Estado CHAR(2) COLLATE DATABASE_DEFAULT NOT NULL,
    DataCadastro DATE NOT NULL,
    Status VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL
 );
 -- Distribuicao geografica ponderada: SP concentra mais fornecedores.
 -- Todos cadastrados ANTES do inicio historico: elegiveis para compras desde 01/01/2024.
 INSERT #FornecedorEsperado
 SELECT t.N,c.Codigo,
        b.Base12+CONVERT(CHAR(1),(dv.DV1+1)%10)+'0',
        'Fornecedor Sintetico '+c.Codigo+' Ltda',
        'Fornecedor Ficticio '+c.Codigo,
        CHOOSE(((t.N-1)%10)+1,
          'Protecao da Cabeca','Protecao Ocular e Facial','Protecao Auditiva',
          'Protecao Respiratoria','Protecao das Maos','Protecao dos Pes',
          'Protecao Corporal','Protecao Contra Quedas','Protecao para Soldagem','Acessorios de Seguranca'),
        CASE WHEN geo.U<0.20 THEN 'Guarulhos' WHEN geo.U<0.40 THEN 'Sao Paulo'
             WHEN geo.U<0.55 THEN 'Campinas' WHEN geo.U<0.65 THEN 'Curitiba'
             WHEN geo.U<0.73 THEN 'Joinville' WHEN geo.U<0.80 THEN 'Belo Horizonte'
             WHEN geo.U<0.86 THEN 'Rio de Janeiro' WHEN geo.U<0.91 THEN 'Goiania'
             WHEN geo.U<0.96 THEN 'Recife' ELSE 'Porto Alegre' END,
        CASE WHEN geo.U<0.55 THEN 'SP' WHEN geo.U<0.65 THEN 'PR'
             WHEN geo.U<0.73 THEN 'SC' WHEN geo.U<0.80 THEN 'MG'
             WHEN geo.U<0.86 THEN 'RJ' WHEN geo.U<0.91 THEN 'GO'
             WHEN geo.U<0.96 THEN 'PE' ELSE 'RS' END,
        DATEADD(DAY,-(1+CONVERT(INT,FLOOR(dt.U*1460))),@Di),'ATIVO'
 FROM stg.Tally t
 CROSS APPLY stg.fn_U(@Seed,'for_geografia',t.N) geo
 CROSS APPLY stg.fn_U(@Seed,'for_cadastro',t.N) dt
 CROSS APPLY(SELECT 'FOR'+RIGHT('000000'+CONVERT(VARCHAR(6),t.N),6) AS Codigo) c
 CROSS APPLY(SELECT '980'+RIGHT('000000000'+CONVERT(VARCHAR(9),t.N),9) AS Base12) b
 -- Expressao escalar: sem SUM correlacionado (evita o erro 8124).
 CROSS APPLY(SELECT (
    CONVERT(INT,SUBSTRING(b.Base12,1,1))*5+
    CONVERT(INT,SUBSTRING(b.Base12,2,1))*4+
    CONVERT(INT,SUBSTRING(b.Base12,3,1))*3+
    CONVERT(INT,SUBSTRING(b.Base12,4,1))*2+
    CONVERT(INT,SUBSTRING(b.Base12,5,1))*9+
    CONVERT(INT,SUBSTRING(b.Base12,6,1))*8+
    CONVERT(INT,SUBSTRING(b.Base12,7,1))*7+
    CONVERT(INT,SUBSTRING(b.Base12,8,1))*6+
    CONVERT(INT,SUBSTRING(b.Base12,9,1))*5+
    CONVERT(INT,SUBSTRING(b.Base12,10,1))*4+
    CONVERT(INT,SUBSTRING(b.Base12,11,1))*3+
    CONVERT(INT,SUBSTRING(b.Base12,12,1))*2)%11 AS Resto) soma
 CROSS APPLY(SELECT CASE WHEN soma.Resto<2 THEN 0 ELSE 11-soma.Resto END AS DV1) dv
 WHERE t.N BETWEEN 1 AND @Qtd;
 IF (SELECT COUNT(*) FROM #FornecedorEsperado)<>@Qtd
    THROW 51204,'Falha na preparacao do lote de fornecedores.',1;
 BEGIN TRANSACTION;
 DECLARE @Existentes INT=(SELECT COUNT(*) FROM dbo.Fornecedor WITH (TABLOCKX,HOLDLOCK));
 IF @Existentes=0
 BEGIN
    INSERT dbo.Fornecedor(FornecedorCodigo,CNPJ,RazaoSocial,NomeFantasia,
         CategoriaFornecedor,Cidade,Estado,DataCadastro,Status)
    SELECT FornecedorCodigo,CNPJ,RazaoSocial,NomeFantasia,
         CategoriaFornecedor,Cidade,Estado,DataCadastro,Status
    FROM #FornecedorEsperado;
    SET @Linhas=@@ROWCOUNT;
 END;
 -- Valida tanto lote novo quanto reexecucao. Nao completa lote parcial silenciosamente.
 IF (SELECT COUNT(*) FROM dbo.Fornecedor)<>@Qtd
    THROW 51205,'Lote existente parcial ou com quantidade diferente. Revise a carga.',1;
 IF EXISTS(
    SELECT FornecedorCodigo,CNPJ,RazaoSocial,NomeFantasia,CategoriaFornecedor,Cidade,Estado,DataCadastro,Status
    FROM #FornecedorEsperado
    EXCEPT
    SELECT FornecedorCodigo,CNPJ,RazaoSocial,NomeFantasia,CategoriaFornecedor,Cidade,Estado,DataCadastro,Status
    FROM dbo.Fornecedor
 )
    THROW 51206,'Fornecedores existentes divergem do lote esperado. Verifique seed ou alteracoes cadastrais.',1;
 IF EXISTS(SELECT 1 FROM dbo.Fornecedor WHERE DataCadastro>=@Di)
    THROW 51207,'Data de cadastro incompativel com esta carga inicial.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '12_Insert_Suppliers.sql','Fornecedores - cadastro inicial',@Inicio,'OK',@Linhas,NULL;
 DROP TABLE #FornecedorEsperado;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#FornecedorEsperado') IS NOT NULL DROP TABLE #FornecedorEsperado;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '12_Insert_Suppliers.sql','Fornecedores - cadastro inicial',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- 1) Contagem total (padrao: 120)
SELECT COUNT_BIG(*) AS QuantidadeAtual,
       TRY_CONVERT(INT,stg.fn_Param('QTD_FORNECEDORES')) AS QuantidadeEsperada,
       CASE WHEN COUNT_BIG(*)=TRY_CONVERT(INT,stg.fn_Param('QTD_FORNECEDORES'))
            THEN 'OK' ELSE 'VERIFICAR' END AS StatusValidacao
FROM dbo.Fornecedor;
-- 2) Categorias (padrao: 12 por categoria)
SELECT CategoriaFornecedor,COUNT(*) AS Quantidade
FROM dbo.Fornecedor GROUP BY CategoriaFornecedor ORDER BY CategoriaFornecedor;
-- 3) Distribuicao geografica
SELECT Estado,COUNT(*) AS Quantidade FROM dbo.Fornecedor GROUP BY Estado ORDER BY Quantidade DESC,Estado;
-- 4) Datas anteriores ao inicio do historico
SELECT MIN(DataCadastro) AS PrimeiroCadastro,MAX(DataCadastro) AS UltimoCadastro,
       TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')) AS InicioHistorico FROM dbo.Fornecedor;
-- 5) Amostra
SELECT TOP(10) FornecedorCodigo,CNPJ,RazaoSocial,CategoriaFornecedor,Cidade,Estado,DataCadastro
FROM dbo.Fornecedor ORDER BY FornecedorCodigo;
GO

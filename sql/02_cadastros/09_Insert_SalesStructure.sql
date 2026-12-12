-- GUARDIAN | 11_Insert_SalesStructure.sql | Revisao 2
-- SQL Server. Execute apos 06/07 e antes do 09.
-- Correcao: texto de #Equipe usa COLLATE DATABASE_DEFAULT.
-- Reexecucao permitida no estado inicial; nao sobrescreve historicos/transferencias.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(), @Linhas BIGINT=0;
BEGIN TRY
    DECLARE @Qtd INT=TRY_CONVERT(INT,stg.fn_Param('QTD_VENDEDORES')),
            @Ng INT=TRY_CONVERT(INT,stg.fn_Param('QTD_GERENTES')),
            @Nd INT=TRY_CONVERT(INT,stg.fn_Param('QTD_DIRETORES')),
            @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO'));
    IF @Qtd IS NULL OR @Qtd<50 OR @Qtd>9999
        THROW 51101,'QTD_VENDEDORES deve estar entre 50 e 9999.',1;
    IF @Ng IS NULL OR @Ng<>8 OR @Nd IS NULL OR @Nd<>3
        THROW 51102,'Esta estrutura requer 8 gerentes e 3 diretores.',1;
    IF @Di IS NULL OR @Di<CONVERT(DATE,'20240101',112)
        THROW 51103,'DATA_INICIO ausente ou anterior a 2024-01-01.',1;
    IF (SELECT COUNT(*) FROM stg.Tally WHERE N BETWEEN 1 AND @Qtd)<>@Qtd
        THROW 51104,'Execute primeiro o script 06: Tally insuficiente.',1;

    IF OBJECT_ID('tempdb..#Equipe') IS NOT NULL DROP TABLE #Equipe;
    CREATE TABLE #Equipe (
        GerenteCodigo VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        DiretorCodigo VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
        RegiaoCodigo  VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
        FilialCodigo  VARCHAR(10) COLLATE DATABASE_DEFAULT NOT NULL,
        Numero INT NOT NULL
    );
    INSERT #Equipe VALUES
      ('GER001','DIR001','R01','MTZ',1),
      ('GER002','DIR001','R02','MTZ',2),
      ('GER003','DIR001','R03','UN01',3),
      ('GER004','DIR002','R04','MTZ',4),
      ('GER005','DIR002','R05','UN01',5),
      ('GER006','DIR003','R06','UN02',6),
      ('GER007','DIR003','R07','UN01',7),
      ('GER008','DIR002','R08','MTZ',8);
    IF EXISTS (SELECT 1 FROM #Equipe e
        LEFT JOIN dbo.Regiao r ON r.RegiaoCodigo=e.RegiaoCodigo
        LEFT JOIN dbo.Filial f ON f.FilialCodigo=e.FilialCodigo
        WHERE r.RegiaoID IS NULL OR f.FilialID IS NULL)
        THROW 51105,'Regioes/filiais ausentes. Execute/corrija o script 07.',1;

    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM dbo.Diretor WHERE DiretorCodigo NOT IN ('DIR001','DIR002','DIR003'))
        THROW 51106,'Diretores externos ao lote. Revise antes de carregar.',1;
    IF EXISTS (SELECT 1 FROM dbo.Gerente g WHERE NOT EXISTS
        (SELECT 1 FROM #Equipe e WHERE e.GerenteCodigo=g.GerenteCodigo))
        THROW 51107,'Gerentes externos ao lote. Revise antes de carregar.',1;
    IF EXISTS (SELECT 1 FROM dbo.Vendedor v WHERE NOT EXISTS
        (SELECT 1 FROM stg.Tally t WHERE t.N<=@Qtd
         AND v.VendedorCodigo='VEN'+RIGHT('0000'+CONVERT(VARCHAR(4),t.N),4)))
        THROW 51108,'Vendedores externos ao lote/quantidade parametrizada. Revise a carga.',1;

    INSERT dbo.Diretor (DiretorCodigo,Nome,DataAdmissao,DataDesligamento,Status)
    SELECT d.Codigo,d.Nome,CONVERT(DATE,'20200106',112),NULL,'ATIVO'
    FROM (VALUES
       ('DIR001','Diretor Ficticio 001 - SP'),
       ('DIR002','Diretor Ficticio 002 - Leste e Nordeste'),
       ('DIR003','Diretor Ficticio 003 - Sul e Centro-Oeste')) d(Codigo,Nome)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Diretor x WHERE x.DiretorCodigo=d.Codigo);
    SET @Linhas+=@@ROWCOUNT;

    INSERT dbo.Gerente (GerenteCodigo,DiretorID,RegiaoID,Nome,DataAdmissao,DataDesligamento,Status)
    SELECT e.GerenteCodigo,d.DiretorID,r.RegiaoID,
           'Gerente Ficticio '+RIGHT(e.GerenteCodigo,3),CONVERT(DATE,'20210201',112),NULL,'ATIVO'
    FROM #Equipe e
    JOIN dbo.Diretor d ON d.DiretorCodigo=e.DiretorCodigo
    JOIN dbo.Regiao r ON r.RegiaoCodigo=e.RegiaoCodigo
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Gerente g WHERE g.GerenteCodigo=e.GerenteCodigo);
    SET @Linhas+=@@ROWCOUNT;

    INSERT dbo.Vendedor (VendedorCodigo,FilialID,RegiaoID,GerenteID,Nome,DataAdmissao,DataDesligamento,Status)
    SELECT 'VEN'+RIGHT('0000'+CONVERT(VARCHAR(4),t.N),4),
           f.FilialID,r.RegiaoID,g.GerenteID,
           'Vendedor Ficticio '+RIGHT('0000'+CONVERT(VARCHAR(4),t.N),4),
           DATEADD(DAY,(t.N-1)%700,CONVERT(DATE,'20220103',112)),NULL,'ATIVO'
    FROM stg.Tally t
    JOIN #Equipe e ON e.Numero=((t.N-1)%8)+1
    JOIN dbo.Gerente g ON g.GerenteCodigo=e.GerenteCodigo
    JOIN dbo.Regiao r ON r.RegiaoCodigo=e.RegiaoCodigo
    JOIN dbo.Filial f ON f.FilialCodigo=e.FilialCodigo
    WHERE t.N BETWEEN 1 AND @Qtd
      AND NOT EXISTS (SELECT 1 FROM dbo.Vendedor v
            WHERE v.VendedorCodigo='VEN'+RIGHT('0000'+CONVERT(VARCHAR(4),t.N),4));
    SET @Linhas+=@@ROWCOUNT;

    IF EXISTS (SELECT 1 FROM dbo.Diretor
               WHERE DataAdmissao>@Di OR DataDesligamento IS NOT NULL OR Status<>'ATIVO')
        THROW 51109,'Diretor existente incompativel com o estado inicial.',1;
    IF EXISTS (SELECT 1 FROM #Equipe e
        JOIN dbo.Gerente g ON g.GerenteCodigo=e.GerenteCodigo
        JOIN dbo.Diretor d ON d.DiretorCodigo=e.DiretorCodigo
        JOIN dbo.Regiao r ON r.RegiaoCodigo=e.RegiaoCodigo
        WHERE g.DiretorID<>d.DiretorID OR g.RegiaoID<>r.RegiaoID
           OR g.DataAdmissao>@Di OR g.DataDesligamento IS NOT NULL OR g.Status<>'ATIVO')
        THROW 51110,'Gerente existente diverge do mapeamento inicial.',1;
    IF EXISTS (SELECT 1 FROM stg.Tally t
        JOIN dbo.Vendedor v ON v.VendedorCodigo='VEN'+RIGHT('0000'+CONVERT(VARCHAR(4),t.N),4)
        JOIN #Equipe e ON e.Numero=((t.N-1)%8)+1
        JOIN dbo.Gerente g ON g.GerenteCodigo=e.GerenteCodigo
        JOIN dbo.Regiao r ON r.RegiaoCodigo=e.RegiaoCodigo
        JOIN dbo.Filial f ON f.FilialCodigo=e.FilialCodigo
        WHERE t.N<=@Qtd AND
           (v.FilialID<>f.FilialID OR v.RegiaoID<>r.RegiaoID OR v.GerenteID<>g.GerenteID
            OR v.DataAdmissao>@Di OR v.DataDesligamento IS NOT NULL OR v.Status<>'ATIVO'))
        THROW 51111,'Vendedor existente diverge do mapeamento inicial.',1;

    INSERT dbo.VendedorHistorico
        (VendedorID,FilialID,RegiaoID,GerenteID,DataInicio,DataFim,MotivoAlteracao)
    SELECT v.VendedorID,v.FilialID,v.RegiaoID,v.GerenteID,v.DataAdmissao,NULL,'Alocacao inicial sintetica'
    FROM dbo.Vendedor v
    WHERE NOT EXISTS (SELECT 1 FROM dbo.VendedorHistorico h WHERE h.VendedorID=v.VendedorID);
    SET @Linhas+=@@ROWCOUNT;
    IF EXISTS (SELECT 1 FROM dbo.Vendedor v
       WHERE (SELECT COUNT(*) FROM dbo.VendedorHistorico h WHERE h.VendedorID=v.VendedorID)<>1
       OR NOT EXISTS (SELECT 1 FROM dbo.VendedorHistorico h WHERE h.VendedorID=v.VendedorID
           AND h.FilialID=v.FilialID AND h.RegiaoID=v.RegiaoID AND h.GerenteID=v.GerenteID
           AND h.DataInicio=v.DataAdmissao AND h.DataFim IS NULL))
        THROW 51112,'Historico diverge da carga inicial. Nao reexecutar depois de simular transferencias.',1;
    IF (SELECT COUNT(*) FROM dbo.Diretor)<>3 OR (SELECT COUNT(*) FROM dbo.Gerente)<>8
       OR (SELECT COUNT(*) FROM dbo.Vendedor)<>@Qtd
        THROW 51113,'Contagem inesperada de diretores, gerentes ou vendedores.',1;
    COMMIT;
    EXEC audit.usp_RegistrarExecucao '11_Insert_SalesStructure.sql','Estrutura comercial inicial',@Inicio,'OK',@Linhas,NULL;
    DROP TABLE #Equipe;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK;
    IF OBJECT_ID('tempdb..#Equipe') IS NOT NULL DROP TABLE #Equipe;
    DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
    EXEC audit.usp_RegistrarExecucao '11_Insert_SalesStructure.sql','Estrutura comercial inicial',@Inicio,'FALHA',0,@Erro;
    THROW;
END CATCH;
GO
-- Validacao: parametros padrao = 3 diretores, 8 gerentes, 56 vendedores, 56 historicos.
SELECT 'Diretor' AS Tabela,COUNT(*) AS Quantidade FROM dbo.Diretor
UNION ALL SELECT 'Gerente',COUNT(*) FROM dbo.Gerente
UNION ALL SELECT 'Vendedor',COUNT(*) FROM dbo.Vendedor
UNION ALL SELECT 'VendedorHistorico',COUNT(*) FROM dbo.VendedorHistorico;
SELECT f.FilialCodigo,r.RegiaoCodigo,g.GerenteCodigo,d.DiretorCodigo,COUNT(*) AS Vendedores
FROM dbo.Vendedor v JOIN dbo.Filial f ON f.FilialID=v.FilialID
JOIN dbo.Regiao r ON r.RegiaoID=v.RegiaoID
JOIN dbo.Gerente g ON g.GerenteID=v.GerenteID
JOIN dbo.Diretor d ON d.DiretorID=g.DiretorID
GROUP BY f.FilialCodigo,r.RegiaoCodigo,g.GerenteCodigo,d.DiretorCodigo
ORDER BY r.RegiaoCodigo;
SELECT MIN(DataAdmissao) AS PrimeiraAdmissao,MAX(DataAdmissao) AS UltimaAdmissao FROM dbo.Vendedor;
GO

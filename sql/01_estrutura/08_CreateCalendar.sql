-- 08_CreateCalendar.sql | Guardian EPI | dw.DimCalendario (01/01/2024 a 31/10/2026, parametros em stg.Gen_Parametro)
-- Grain: 1 linha por dia, sem lacunas (requisito do Time Intelligence do DAX). DiaSemana: 1 = segunda ... 7 = domingo (independe de SET DATEFIRST).
USE GuardianEPI;
GO
IF OBJECT_ID(N'dw.DimCalendario', N'U') IS NULL
CREATE TABLE dw.DimCalendario (
    DataSK                 INT          NOT NULL CONSTRAINT PK_DimCalendario PRIMARY KEY CLUSTERED,   -- yyyymmdd
    Data                   DATE         NOT NULL CONSTRAINT UQ_DimCalendario_Data UNIQUE,
    Ano                    SMALLINT     NOT NULL,
    Mes                    CHAR(3)      NOT NULL,           -- Jan, Fev...
    MesNumero              TINYINT      NOT NULL,
    NomeMes                VARCHAR(15)  NOT NULL,
    AnoMes                 INT          NOT NULL,           -- 202410 (ordena corretamente)
    AnoMesRotulo           VARCHAR(8)   NOT NULL,           -- out/26
    Trimestre              TINYINT      NOT NULL,
    TrimestreRotulo        CHAR(2)      NOT NULL,           -- T1..T4
    AnoTrimestre           VARCHAR(7)   NOT NULL,           -- 2026-T4
    Semestre               TINYINT      NOT NULL,
    SemanaAno              TINYINT      NOT NULL,           -- semana ISO
    AnoSemanaISO           SMALLINT     NOT NULL,           -- ano ao qual a semana ISO pertence
    InicioSemana           DATE         NOT NULL,           -- segunda-feira
    Dia                    TINYINT      NOT NULL,
    DiaDoAno               SMALLINT     NOT NULL,
    DiaSemana              TINYINT      NOT NULL,
    NomeDiaSemana          VARCHAR(15)  NOT NULL,
    NomeDiaSemanaCurto     CHAR(3)      NOT NULL,
    FimDeSemana            BIT          NOT NULL,
    InicioMes              DATE         NOT NULL,
    FimMes                 DATE         NOT NULL,
    InicioAno              DATE         NOT NULL,
    FimAno                 DATE         NOT NULL,
    UltimoDiaMes           BIT          NOT NULL,
    Feriado                BIT          NOT NULL,
    NomeFeriado            VARCHAR(40)  NULL,
    DiaUtil                BIT          NOT NULL,
    DiaUtilNumeroMes       TINYINT      NULL,               -- 1o, 2o... dia util do mes (NULL se nao util)
    QtdDiasUteisMes        TINYINT      NOT NULL,
    OffsetMesReferencia    SMALLINT     NOT NULL,           -- 0 = mes da DATA_REFERENCIA; 1 = mes anterior...
    AteDataReferencia      BIT          NOT NULL            -- 1 se Data <= DATA_REFERENCIA
);
GO
DECLARE @ini DATETIME2(0) = SYSDATETIME();
DECLARE @di DATE = CAST(stg.fn_Param('DATA_INICIO') AS DATE),
        @df DATE = CAST(stg.fn_Param('DATA_FIM') AS DATE),
        @dr DATE = CAST(stg.fn_Param('DATA_REFERENCIA') AS DATE);

IF NOT EXISTS (SELECT 1 FROM dw.DimCalendario)
BEGIN
    -- Feriados nacionais (fixos + moveis). Moveis conferidos: Pascoa 2024-03-31, 2025-04-20, 2026-04-05.
    CREATE TABLE #Feriado (Data DATE NOT NULL PRIMARY KEY, Nome VARCHAR(40) NOT NULL);
    INSERT #Feriado (Data, Nome)
    SELECT DATEFROMPARTS(y.Y, f.M, f.D), f.Nome
    FROM (VALUES (2024),(2025),(2026)) y(Y)
    CROSS JOIN (VALUES (1,1,'Confraternização Universal'),(4,21,'Tiradentes'),(5,1,'Dia do Trabalho'),(9,7,'Independência'),
                       (10,12,'N. Sra. Aparecida'),(11,2,'Finados'),(11,15,'Proclamação da República'),
                       (11,20,'Consciência Negra'),(12,25,'Natal')) f(M,D,Nome);
    INSERT #Feriado (Data, Nome) VALUES
      ('2024-02-12','Carnaval (segunda)'),('2024-02-13','Carnaval (terça)'),('2024-03-29','Sexta-feira Santa'),('2024-05-30','Corpus Christi'),
      ('2025-03-03','Carnaval (segunda)'),('2025-03-04','Carnaval (terça)'),('2025-04-18','Sexta-feira Santa'),('2025-06-19','Corpus Christi'),
      ('2026-02-16','Carnaval (segunda)'),('2026-02-17','Carnaval (terça)'),('2026-04-03','Sexta-feira Santa'),('2026-06-04','Corpus Christi');

    ;WITH d AS (
        SELECT DATEADD(DAY, t.N - 1, @di) AS Data FROM stg.Tally t WHERE t.N <= DATEDIFF(DAY, @di, @df) + 1
    ), b AS (
        SELECT d.Data, YEAR(d.Data) AS Ano, MONTH(d.Data) AS MesNumero, DAY(d.Data) AS Dia,
               (DATEDIFF(DAY, '19000101', d.Data) % 7) + 1 AS DiaSemana, f.Nome AS NomeFeriado
        FROM d LEFT JOIN #Feriado f ON f.Data = d.Data
    ), u AS (
        SELECT b.*, CASE WHEN b.DiaSemana >= 6 OR b.NomeFeriado IS NOT NULL THEN 0 ELSE 1 END AS DiaUtil FROM b
    )
    INSERT dw.DimCalendario
    SELECT CONVERT(INT, CONVERT(CHAR(8), u.Data, 112)), u.Data, u.Ano,
           CHOOSE(u.MesNumero,'Jan','Fev','Mar','Abr','Mai','Jun','Jul','Ago','Set','Out','Nov','Dez'),
           u.MesNumero,
           CHOOSE(u.MesNumero,'Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro'),
           u.Ano * 100 + u.MesNumero,
           LOWER(CHOOSE(u.MesNumero,'Jan','Fev','Mar','Abr','Mai','Jun','Jul','Ago','Set','Out','Nov','Dez')) + '/' + RIGHT(CAST(u.Ano AS VARCHAR(4)), 2),
           (u.MesNumero + 2) / 3, 'T' + CAST((u.MesNumero + 2) / 3 AS CHAR(1)),
           CAST(u.Ano AS VARCHAR(4)) + '-T' + CAST((u.MesNumero + 2) / 3 AS CHAR(1)),
           (u.MesNumero + 5) / 6,
           DATEPART(ISO_WEEK, u.Data),
           CASE WHEN u.MesNumero = 1  AND DATEPART(ISO_WEEK, u.Data) >= 52 THEN u.Ano - 1
                WHEN u.MesNumero = 12 AND DATEPART(ISO_WEEK, u.Data) = 1   THEN u.Ano + 1 ELSE u.Ano END,
           DATEADD(DAY, -(u.DiaSemana - 1), u.Data),
           u.Dia, DATEPART(DAYOFYEAR, u.Data), u.DiaSemana,
           CHOOSE(u.DiaSemana,'Segunda-feira','Terça-feira','Quarta-feira','Quinta-feira','Sexta-feira','Sábado','Domingo'),
           CHOOSE(u.DiaSemana,'Seg','Ter','Qua','Qui','Sex','Sáb','Dom'),
           CASE WHEN u.DiaSemana >= 6 THEN 1 ELSE 0 END,
           DATEFROMPARTS(u.Ano, u.MesNumero, 1), EOMONTH(u.Data), DATEFROMPARTS(u.Ano, 1, 1), DATEFROMPARTS(u.Ano, 12, 31),
           CASE WHEN u.Data = EOMONTH(u.Data) THEN 1 ELSE 0 END,
           CASE WHEN u.NomeFeriado IS NULL THEN 0 ELSE 1 END, u.NomeFeriado,
           u.DiaUtil,
           CASE WHEN u.DiaUtil = 1 THEN SUM(u.DiaUtil) OVER (PARTITION BY u.Ano, u.MesNumero ORDER BY u.Data ROWS UNBOUNDED PRECEDING) END,
           SUM(u.DiaUtil) OVER (PARTITION BY u.Ano, u.MesNumero),
           DATEDIFF(MONTH, u.Data, @dr),
           CASE WHEN u.Data <= @dr THEN 1 ELSE 0 END
    FROM u;
    DROP TABLE #Feriado;
END;

-- VALIDACAO: dias esperados, sem lacunas, limites corretos
DECLARE @esperado INT = DATEDIFF(DAY, @di, @df) + 1;
IF (SELECT COUNT(*) FROM dw.DimCalendario) <> @esperado THROW 50010, 'DimCalendario: quantidade de dias diferente do esperado.', 1;
IF (SELECT MIN(Data) FROM dw.DimCalendario) <> @di OR (SELECT MAX(Data) FROM dw.DimCalendario) <> @df THROW 50011, 'DimCalendario: limites incorretos.', 1;
DECLARE @linhas BIGINT = (SELECT COUNT(*) FROM dw.DimCalendario);
EXEC audit.usp_RegistrarExecucao '08_CreateCalendar.sql', 'DimCalendario', @ini, 'OK', @linhas, NULL;
GO

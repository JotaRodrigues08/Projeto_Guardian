-- 02_CreateSchemas.sql | Guardian EPI
-- dbo = OLTP | stg = staging/parametros de geracao | dw = dimensional | mart = views analiticas | audit = logs e validacoes (D1)
USE GuardianEPI;
GO
IF SCHEMA_ID(N'stg')   IS NULL EXEC(N'CREATE SCHEMA stg   AUTHORIZATION dbo');
IF SCHEMA_ID(N'dw')    IS NULL EXEC(N'CREATE SCHEMA dw    AUTHORIZATION dbo');
IF SCHEMA_ID(N'mart')  IS NULL EXEC(N'CREATE SCHEMA mart  AUTHORIZATION dbo');
IF SCHEMA_ID(N'audit') IS NULL EXEC(N'CREATE SCHEMA audit AUTHORIZATION dbo');
GO

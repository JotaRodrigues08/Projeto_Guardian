-- 01_CreateDatabase.sql | Guardian EPI
-- Executar conectado ao master. Idempotente: so cria se nao existir.
USE master;
GO
IF DB_ID(N'GuardianEPI') IS NULL
    CREATE DATABASE GuardianEPI COLLATE Latin1_General_100_CI_AI;
GO
ALTER DATABASE GuardianEPI SET RECOVERY SIMPLE;                       -- ambiente de treino: log enxuto em cargas grandes
ALTER DATABASE GuardianEPI SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;  -- leitura sem bloqueio durante cargas
ALTER DATABASE GuardianEPI SET AUTO_UPDATE_STATISTICS ON;
GO
/* RECRIAR DO ZERO (use com cuidado; apaga TODO o banco):
USE master;
ALTER DATABASE GuardianEPI SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE GuardianEPI;
-- depois execute 01 a 05 novamente.
*/

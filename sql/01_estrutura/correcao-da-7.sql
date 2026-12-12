-- 07a_Fix_CondicaoCodigo.sql | Guardian EPI | Hotfix do erro 2628 (D30_60_90_120 tem 13 caracteres; coluna era VARCHAR(10))
-- Executar UMA vez, depois reexecutar o 07_Insert_MasterData.sql (idempotente: so insere o que falta).
-- Em recriacao do zero: rode este arquivo entre o 05 e o 07.
USE GuardianEPI;
GO
IF COL_LENGTH(N'dbo.CondicaoPagamento', N'CondicaoCodigo') < 20
    ALTER TABLE dbo.CondicaoPagamento ALTER COLUMN CondicaoCodigo VARCHAR(20) NOT NULL;   -- a UNIQUE existente e mantida
GO
SELECT COL_LENGTH(N'dbo.CondicaoPagamento', N'CondicaoCodigo') AS BytesCondicaoCodigo;   -- esperado: 20
GO

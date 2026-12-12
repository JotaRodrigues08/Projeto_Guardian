-- GuardianEPI_Backup_Full.sql | Backup manual do baseline para treino
-- Executar no SQL Server que hospeda GuardianEPI; NAO e um download pelo editor.
-- Gera .bak FULL COPY_ONLY CHECKSUM em arquivo novo com nome unico.
-- Nao usa FORMAT/INIT nem restaura/substitui banco. Nao e executado por este assistente.
-- Requer permissao BACKUP DATABASE e acesso da conta do servico SQL ao diretorio.
-- Se o caminho padrao nao existir/nao for gravavel, defina @Pasta manualmente.
-- Exemplos: N'C:\SQLBackups\' (Windows), N'/var/opt/mssql/backup/' (Linux/container).
-- Crie o diretorio fora do SQL e conceda permissao; nao use pasta do PC cliente remoto.
-- Guarde arquivo fora do disco/container de origem. Backup criptografado/TDE exige chaves.
USE master;
GO
SET NOCOUNT ON;
IF @@TRANCOUNT<>0 THROW 54000,'Execute fora de transacao.',1;
IF DB_ID(N'GuardianEPI') IS NULL THROW 54001,'Banco GuardianEPI nao encontrado nesta instancia.',1;
IF CONVERT(INT,SERVERPROPERTY('EngineEdition')) IN(5,6,8)
 THROW 54002,'Este script de BACKUP TO DISK e para SQL Server; revisar para servico Azure gerenciado.',1;
DECLARE @Pasta NVARCHAR(3500)=NULL; -- OPCIONAL: preencher com diretorio no servidor.
IF @Pasta IS NULL SET @Pasta=CONVERT(NVARCHAR(3500),SERVERPROPERTY('InstanceDefaultBackupPath'));
SELECT @@SERVERNAME AS Servidor,SERVERPROPERTY('ProductVersion') AS Versao,
 SERVERPROPERTY('Edition') AS Edicao,@@VERSION AS Ambiente,@Pasta AS PastaBackup,
 (SELECT is_encrypted FROM sys.databases WHERE name=N'GuardianEPI') AS BancoCriptografado;
IF NULLIF(LTRIM(RTRIM(@Pasta)),N'') IS NULL
 THROW 54003,'Pasta padrao indisponivel. Preencha @Pasta com diretorio existente no SERVIDOR.',1;
IF RIGHT(@Pasta,1) NOT IN(N'\',N'/')
 SET @Pasta+=CASE WHEN CHARINDEX(N'/',@Pasta)>0 THEN N'/' ELSE N'\' END;
DECLARE @Agora DATETIME2(0)=SYSDATETIME(),@Arquivo NVARCHAR(4000),@Nome NVARCHAR(128);
SET @Nome=N'GuardianEPI_baseline_'+CONVERT(NVARCHAR(8),@Agora,112)+N'_'+
 REPLACE(CONVERT(NVARCHAR(8),@Agora,108),N':',N'')+N'_'+LEFT(REPLACE(CONVERT(NVARCHAR(36),NEWID()),N'-',N''),8);
SET @Arquivo=@Pasta+@Nome+N'.bak';
BACKUP DATABASE [GuardianEPI]
TO DISK=@Arquivo
WITH COPY_ONLY,CHECKSUM,NOINIT,NOFORMAT,NAME=@Nome,STATS=10;
RESTORE VERIFYONLY FROM DISK=@Arquivo WITH FILE=1,CHECKSUM;
SELECT @Arquivo AS ArquivoBakNoServidor,@Nome AS NomeBackup,
 N'Backup e VERIFYONLY concluidos; ainda e necessario copiar o arquivo e testar restauracao.' AS Resultado;
GO
-- Nao execute RESTORE sobre a fonte para testar.
-- Teste em outro banco (ex.: GuardianEPI_Treino) e rode DBCC CHECKDB nessa copia.

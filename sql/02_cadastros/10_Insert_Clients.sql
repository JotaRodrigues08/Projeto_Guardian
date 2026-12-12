-- GUARDIAN | 09_Insert_Clients.sql | Revisao 2: elimina SUM correlacionado (erro 8124).
-- Ordem: 06 -> 07 -> 08 -> 11 -> 09. Nao desabilita FKs.
-- CNPJs numericos com primeiro DV propositalmente incorreto.
USE GuardianEPI;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Inicio DATETIME2(0)=SYSDATETIME(),@Inseridos BIGINT=0;
BEGIN TRY
 DECLARE @Qtd INT=TRY_CONVERT(INT,stg.fn_Param('QTD_CLIENTES')),
         @Seed INT=TRY_CONVERT(INT,stg.fn_Param('SEED')),
         @Di DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_INICIO')),
         @Df DATE=TRY_CONVERT(DATE,stg.fn_Param('DATA_FIM'));
 IF @Qtd IS NULL OR @Qtd<1000 OR @Qtd>999999 THROW 50901,'QTD_CLIENTES deve estar entre 1000 e 999999.',1;
 IF @Seed IS NULL OR @Di IS NULL OR @Df IS NULL OR @Df<@Di THROW 50902,'Parametros invalidos.',1;
 IF (SELECT COUNT(*) FROM stg.Tally WHERE N BETWEEN 1 AND @Qtd)<>@Qtd THROW 50903,'Tally insuficiente: execute 06.',1;
 IF NOT EXISTS(SELECT 1 FROM dbo.Vendedor WHERE DataAdmissao<=@Di AND DataDesligamento IS NULL AND Status='ATIVO')
    THROW 50904,'Execute primeiro o script 11: vendedores devem existir antes dos clientes (FK).',1;
 IF (SELECT COUNT(*) FROM dbo.Subsegmento)<30 OR (SELECT COUNT(*) FROM dbo.CondicaoPagamento)<10
    THROW 50905,'Dados de apoio incompletos: execute/corrija 07.',1;
 IF EXISTS(SELECT 1 FROM dbo.Cliente WHERE ClienteCodigo NOT LIKE 'CLI%')
    THROW 50906,'Existem clientes externos ao lote sintetico.',1;
 -- Remove temporarias deixadas por tentativas anteriores nesta sessao.
 IF OBJECT_ID('tempdb..#Vendedor') IS NOT NULL DROP TABLE #Vendedor;
 IF OBJECT_ID('tempdb..#Subsegmento') IS NOT NULL DROP TABLE #Subsegmento;
 IF OBJECT_ID('tempdb..#Cliente') IS NOT NULL DROP TABLE #Cliente;
 BEGIN TRANSACTION;
 DECLARE @Existentes INT=(SELECT COUNT(*) FROM dbo.Cliente);
 IF @Existentes<>0
 BEGIN
    IF @Existentes<>@Qtd OR EXISTS(
       SELECT 1 FROM stg.Tally t WHERE t.N<=@Qtd AND NOT EXISTS(
       SELECT 1 FROM dbo.Cliente c WHERE c.ClienteCodigo='CLI'+RIGHT('000000'+CONVERT(VARCHAR(6),t.N),6)))
       THROW 50907,'Lote parcial ou diferente. Revise a carga; nao completar silenciosamente.',1;
    IF EXISTS(SELECT 1 FROM dbo.Cliente c WHERE NOT EXISTS(
       SELECT 1 FROM dbo.ClienteVendedorHistorico h WHERE h.ClienteID=c.ClienteID AND h.DataInicio=c.DataCadastro))
       THROW 50908,'Clientes existentes sem historico inicial.',1;
 END
 ELSE
 BEGIN
    SELECT ROW_NUMBER() OVER(ORDER BY VendedorCodigo) AS RN,VendedorID,FilialID,RegiaoID
    INTO #Vendedor FROM dbo.Vendedor
    WHERE DataAdmissao<=@Di AND DataDesligamento IS NULL AND Status='ATIVO';
    SELECT ROW_NUMBER() OVER(ORDER BY s.Nome,ss.Nome) AS RN,ss.SubsegmentoID
    INTO #Subsegmento FROM dbo.Subsegmento ss JOIN dbo.Segmento s ON s.SegmentoID=ss.SegmentoID;
    DECLARE @Nv INT=(SELECT COUNT(*) FROM #Vendedor),@Ns INT=(SELECT COUNT(*) FROM #Subsegmento),
            @Pequenos INT=CONVERT(INT,FLOOR(@Qtd*0.80)),@Grandes INT=CONVERT(INT,FLOOR(@Qtd*0.15));
    ;WITH origem AS(
      SELECT t.N,ROW_NUMBER() OVER(ORDER BY porte.U,t.N) AS OrdemPorte,
             CONVERT(INT,FLOOR(resp.U*@Nv))+1 AS VendedorRN,
             CONVERT(INT,FLOOR(seg.U*@Ns))+1 AS SegmentoRN,
             dt.U AS UData,lim.U AS ULimite,can.U AS UCanal,pg.U AS UPagamento
      FROM stg.Tally t
      CROSS APPLY stg.fn_U(@Seed,'cli_porte',t.N) porte
      CROSS APPLY stg.fn_U(@Seed,'cli_vendedor',t.N) resp
      CROSS APPLY stg.fn_U(@Seed,'cli_segmento',t.N) seg
      CROSS APPLY stg.fn_U(@Seed,'cli_cadastro',t.N) dt
      CROSS APPLY stg.fn_U(@Seed,'cli_limite',t.N) lim
      CROSS APPLY stg.fn_U(@Seed,'cli_canal',t.N) can
      CROSS APPLY stg.fn_U(@Seed,'cli_pagamento',t.N) pg WHERE t.N BETWEEN 1 AND @Qtd
    ),base AS(
      SELECT o.*,v.VendedorID,v.FilialID,v.RegiaoID,ss.SubsegmentoID,
        CASE WHEN OrdemPorte<=@Pequenos THEN 'PEQUENO_MEDIO'
             WHEN OrdemPorte<=@Pequenos+@Grandes THEN 'GRANDE' ELSE 'ESTRATEGICO' END AS Porte,
        CASE WHEN UData<0.85 THEN @Di ELSE DATEADD(DAY,
          CONVERT(INT,FLOOR((UData-0.85)/0.15*(DATEDIFF(DAY,@Di,@Df)+1))),@Di) END AS Cadastro
      FROM origem o JOIN #Vendedor v ON v.RN=o.VendedorRN
      JOIN #Subsegmento ss ON ss.RN=o.SegmentoRN
    )
    SELECT b.*,'CLI'+RIGHT('000000'+CONVERT(VARCHAR(6),N),6) AS Codigo,
      CAST(CASE WHEN Porte='ESTRATEGICO' THEN 'GCT' WHEN UCanal<0.5 THEN 'EXT'
                WHEN UCanal<0.8 THEN 'TLV' ELSE 'B2B' END AS VARCHAR(10)) COLLATE DATABASE_DEFAULT AS CanalCodigo,
      CAST(CASE WHEN Porte='ESTRATEGICO' THEN CASE WHEN UPagamento<0.6 THEN 'D30_60_90' ELSE 'D30_60_90_120' END
           WHEN Porte='GRANDE' THEN CASE WHEN UPagamento<0.6 THEN 'D30_60' ELSE 'D28_56_84' END
           ELSE CASE WHEN UPagamento<0.15 THEN 'AVISTA' WHEN UPagamento<0.35 THEN 'D07'
                     WHEN UPagamento<0.6 THEN 'D14' WHEN UPagamento<0.8 THEN 'D28' ELSE 'D30' END END AS VARCHAR(20))
                     COLLATE DATABASE_DEFAULT AS CondicaoCodigo
    INTO #Cliente FROM base b;

    INSERT dbo.Cliente(ClienteCodigo,CNPJ,RazaoSocial,NomeFantasia,TipoCliente,SubsegmentoID,
       Cidade,Estado,RegiaoID,CEP,FilialID,DataCadastro,DataInativacao,Status,
       VendedorID,CanalVendaID,LimiteCredito,CondicaoPagamentoID)
    SELECT c.Codigo,j.Base12+CONVERT(CHAR(1),(dv.DV1+1)%10)+'0',
       'Empresa Sintetica '+c.Codigo+' Ltda','Cliente Ficticio '+c.Codigo,c.Porte,c.SubsegmentoID,
       CASE r.RegiaoCodigo WHEN 'R01' THEN 'Sao Paulo' WHEN 'R02' THEN 'Guarulhos'
          WHEN 'R03' THEN 'Campinas' WHEN 'R04' THEN 'Rio de Janeiro' WHEN 'R05' THEN 'Belo Horizonte'
          WHEN 'R06' THEN 'Curitiba' WHEN 'R07' THEN 'Goiania' ELSE 'Recife' END,
       CASE r.RegiaoCodigo WHEN 'R01' THEN 'SP' WHEN 'R02' THEN 'SP' WHEN 'R03' THEN 'SP'
          WHEN 'R04' THEN 'RJ' WHEN 'R05' THEN 'MG' WHEN 'R06' THEN 'PR' WHEN 'R07' THEN 'GO' ELSE 'PE' END,
       c.RegiaoID,'00000000',c.FilialID,c.Cadastro,NULL,'ATIVO',c.VendedorID,cv.CanalVendaID,
       CAST(ROUND(CASE c.Porte WHEN 'PEQUENO_MEDIO' THEN 5000+c.ULimite*45000
          WHEN 'GRANDE' THEN 75000+c.ULimite*225000 ELSE 400000+c.ULimite*1600000 END,2) AS DECIMAL(18,2)),
       cp.CondicaoPagamentoID
    FROM #Cliente c JOIN dbo.Regiao r ON r.RegiaoID=c.RegiaoID
    JOIN dbo.CanalVenda cv ON cv.CanalCodigo=c.CanalCodigo
    JOIN dbo.CondicaoPagamento cp ON cp.CondicaoCodigo=c.CondicaoCodigo
    CROSS APPLY(SELECT '990'+RIGHT('000000000'+CONVERT(VARCHAR(9),c.N),9) AS Base12) j
    -- Correcao 8124: expressao escalar com os 12 pesos, SEM agregacao correlacionada.
    CROSS APPLY(SELECT (
       CONVERT(INT,SUBSTRING(j.Base12,1,1))*5+
       CONVERT(INT,SUBSTRING(j.Base12,2,1))*4+
       CONVERT(INT,SUBSTRING(j.Base12,3,1))*3+
       CONVERT(INT,SUBSTRING(j.Base12,4,1))*2+
       CONVERT(INT,SUBSTRING(j.Base12,5,1))*9+
       CONVERT(INT,SUBSTRING(j.Base12,6,1))*8+
       CONVERT(INT,SUBSTRING(j.Base12,7,1))*7+
       CONVERT(INT,SUBSTRING(j.Base12,8,1))*6+
       CONVERT(INT,SUBSTRING(j.Base12,9,1))*5+
       CONVERT(INT,SUBSTRING(j.Base12,10,1))*4+
       CONVERT(INT,SUBSTRING(j.Base12,11,1))*3+
       CONVERT(INT,SUBSTRING(j.Base12,12,1))*2)%11 AS Resto) soma
    CROSS APPLY(SELECT CASE WHEN soma.Resto<2 THEN 0 ELSE 11-soma.Resto END AS DV1) dv;
    SET @Inseridos=@@ROWCOUNT;
    IF @Inseridos<>@Qtd THROW 50909,'Cadastros relacionados ausentes. Carga desfeita.',1;
    INSERT dbo.ClienteVendedorHistorico(ClienteID,VendedorID,DataInicio,DataFim)
    SELECT ClienteID,VendedorID,DataCadastro,NULL FROM dbo.Cliente;
 END;
 IF EXISTS(SELECT 1 FROM dbo.Cliente c JOIN dbo.Vendedor v ON v.VendedorID=c.VendedorID
           WHERE c.DataCadastro<v.DataAdmissao OR c.DataCadastro>@Df)
    THROW 50910,'Data de cadastro incompativel com admissao ou periodo.',1;
 COMMIT;
 EXEC audit.usp_RegistrarExecucao '09_Insert_Clients.sql','Clientes e historico inicial',@Inicio,'OK',@Inseridos,NULL;
 IF OBJECT_ID('tempdb..#Vendedor') IS NOT NULL DROP TABLE #Vendedor;
 IF OBJECT_ID('tempdb..#Subsegmento') IS NOT NULL DROP TABLE #Subsegmento;
 IF OBJECT_ID('tempdb..#Cliente') IS NOT NULL DROP TABLE #Cliente;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF OBJECT_ID('tempdb..#Vendedor') IS NOT NULL DROP TABLE #Vendedor;
 IF OBJECT_ID('tempdb..#Subsegmento') IS NOT NULL DROP TABLE #Subsegmento;
 IF OBJECT_ID('tempdb..#Cliente') IS NOT NULL DROP TABLE #Cliente;
 DECLARE @Erro VARCHAR(500)=LEFT(ERROR_MESSAGE(),500);
 EXEC audit.usp_RegistrarExecucao '09_Insert_Clients.sql','Clientes e historico inicial',@Inicio,'FALHA',0,@Erro;
 THROW;
END CATCH;
GO
-- Validacao: parametros padrao = 1200 clientes (960/180/60) e 1200 historicos iniciais.
SELECT TipoCliente,COUNT(*) AS Quantidade,SUM(LimiteCredito) AS LimiteCreditoTotal
FROM dbo.Cliente GROUP BY TipoCliente;
SELECT COUNT(*) AS Clientes,MIN(DataCadastro) AS PrimeiroCadastro,MAX(DataCadastro) AS UltimoCadastro FROM dbo.Cliente;
SELECT COUNT(*) AS HistoricosIniciais FROM dbo.ClienteVendedorHistorico;
SELECT TOP(5) ClienteCodigo,CNPJ,NomeFantasia,DataCadastro FROM dbo.Cliente ORDER BY ClienteCodigo;
GO

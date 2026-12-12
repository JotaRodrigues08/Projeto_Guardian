-- 07_Insert_MasterData.sql | Guardian EPI | Dados de apoio e estrutura da empresa (idempotente: NOT EXISTS por codigo)
-- D28: CNPJs sinteticos tem digito verificador INVALIDO de proposito, para nunca coincidir com CNPJ real.
USE GuardianEPI;
GO
SET NOCOUNT ON;
DECLARE @ini DATETIME2(0) = SYSDATETIME(), @n BIGINT = 0;

-- EMPRESA
INSERT dbo.Empresa (EmpresaCodigo, RazaoSocial, NomeFantasia, CNPJ)
SELECT v.c, v.r, v.f, v.j FROM (VALUES ('EMP01', N'Guardian Distribuidora de EPIs Ltda', N'Guardian EPI', '99000001000111')) v(c,r,f,j)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Empresa e WHERE e.EmpresaCodigo = v.c);
SET @n += @@ROWCOUNT;

-- REGIAO (regioes comerciais; 1 gerente por regiao)
INSERT dbo.Regiao (RegiaoCodigo, NomeRegiao, MacroRegiao)
SELECT v.c, v.n, v.m FROM (VALUES
 ('R01',N'São Paulo Capital',N'Sudeste'),('R02',N'Grande São Paulo',N'Sudeste'),('R03',N'Interior de São Paulo',N'Sudeste'),
 ('R04',N'Rio de Janeiro e Espírito Santo',N'Sudeste'),('R05',N'Minas Gerais',N'Sudeste'),('R06',N'Sul (PR, SC, RS)',N'Sul'),
 ('R07',N'Centro-Oeste',N'Centro-Oeste'),('R08',N'Nordeste',N'Nordeste')) v(c,n,m)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Regiao r WHERE r.RegiaoCodigo = v.c);
SET @n += @@ROWCOUNT;

-- FILIAL (Matriz, UN 01, UN 02)
INSERT dbo.Filial (EmpresaID, RegiaoID, FilialCodigo, NomeFilial, TipoFilial, CNPJ, Cidade, Estado, DataAbertura)
SELECT e.EmpresaID, r.RegiaoID, v.c, v.n, v.t, v.j, v.cid, v.uf, v.dt
FROM (VALUES
 ('MTZ',N'Guardian Matriz','MATRIZ','99000001000111',N'Guarulhos','SP','2008-03-10','R02'),
 ('UN01',N'Guardian UN 01','UN01','99000001000294',N'Campinas','SP','2014-06-02','R03'),
 ('UN02',N'Guardian UN 02','UN02','99000001000375',N'Curitiba','PR','2019-09-16','R06')) v(c,n,t,j,cid,uf,dt,reg)
JOIN dbo.Empresa e ON e.EmpresaCodigo = 'EMP01'
JOIN dbo.Regiao  r ON r.RegiaoCodigo = v.reg
WHERE NOT EXISTS (SELECT 1 FROM dbo.Filial f WHERE f.FilialCodigo = v.c);
SET @n += @@ROWCOUNT;

-- DEPOSITO (multiplos depositos)
INSERT dbo.Deposito (FilialID, DepositoCodigo, NomeDeposito, TipoDeposito)
SELECT f.FilialID, v.c, v.n, v.t FROM (VALUES
 ('MTZ','DEP-MTZ-01',N'Matriz - Principal','PRINCIPAL'),('MTZ','DEP-MTZ-02',N'Matriz - Avaria e Quarentena','AVARIA'),
 ('UN01','DEP-U01-01',N'UN 01 - Principal','PRINCIPAL'),('UN01','DEP-U01-02',N'UN 01 - Secundário','SECUNDARIO'),
 ('UN02','DEP-U02-01',N'UN 02 - Principal','PRINCIPAL')) v(fc,c,n,t)
JOIN dbo.Filial f ON f.FilialCodigo = v.fc
WHERE NOT EXISTS (SELECT 1 FROM dbo.Deposito d WHERE d.DepositoCodigo = v.c);
SET @n += @@ROWCOUNT;

-- CANAL DE VENDA
INSERT dbo.CanalVenda (CanalCodigo, NomeCanal)
SELECT v.c, v.n FROM (VALUES ('EXT',N'Vendas Externas'),('TLV',N'Televendas'),('B2B',N'E-commerce B2B'),('GCT',N'Grandes Contas'),('LIC',N'Licitações e Governo')) v(c,n)
WHERE NOT EXISTS (SELECT 1 FROM dbo.CanalVenda x WHERE x.CanalCodigo = v.c);
SET @n += @@ROWCOUNT;

-- CONDICAO DE PAGAMENTO e PARCELAS (percentual: ultima parcela absorve o arredondamento)
INSERT dbo.CondicaoPagamento (CondicaoCodigo, Descricao, QtdParcelas, AVista)
SELECT v.c, v.d, v.q, v.a FROM (VALUES
 ('AVISTA',N'À vista',1,1),
 ('D07',N'7 dias',1,0),
 ('D14',N'14 dias',1,0),
 ('D21',N'21 dias',1,0),
 ('D28',N'28 dias',1,0),
 ('D30',N'30 dias',1,0),
 ('D30_60',N'30/60',2,0),
 ('D30_60_90',N'30/60/90',3,0),
 ('D28_56_84',N'28/56/84',3,0),
 ('D30_60_90_120',N'30/60/90/120',4,0)) v(c,d,q,a)
WHERE NOT EXISTS (SELECT 1 FROM dbo.CondicaoPagamento x WHERE x.CondicaoCodigo = v.c);
SET @n += @@ROWCOUNT;

INSERT dbo.CondicaoPagamentoParcela (CondicaoPagamentoID, NumeroParcela, PrazoDias, Percentual)
SELECT c.CondicaoPagamentoID, v.p, v.dias,
       CAST(CASE WHEN v.p = c.QtdParcelas THEN 100.0 - ROUND(100.0 / c.QtdParcelas, 4) * (c.QtdParcelas - 1)
                 ELSE ROUND(100.0 / c.QtdParcelas, 4) END AS DECIMAL(9,4))
FROM (VALUES
 ('AVISTA',1,0),
 ('D07',1,7),
 ('D14',1,14),
 ('D21',1,21),
 ('D28',1,28),
 ('D30',1,30),
 ('D30_60',1,30),
 ('D30_60',2,60),
 ('D30_60_90',1,30),
 ('D30_60_90',2,60),
 ('D30_60_90',3,90),
 ('D28_56_84',1,28),
 ('D28_56_84',2,56),
 ('D28_56_84',3,84),
 ('D30_60_90_120',1,30),
 ('D30_60_90_120',2,60),
 ('D30_60_90_120',3,90),
 ('D30_60_90_120',4,120)) v(cc,p,dias)
JOIN dbo.CondicaoPagamento c ON c.CondicaoCodigo = v.cc
WHERE NOT EXISTS (SELECT 1 FROM dbo.CondicaoPagamentoParcela x WHERE x.CondicaoPagamentoID = c.CondicaoPagamentoID AND x.NumeroParcela = v.p);
SET @n += @@ROWCOUNT;

-- FORMA DE PAGAMENTO e BANCO (bancos ficticios)
INSERT dbo.FormaPagamento (Codigo, Descricao)
SELECT v.c, v.d FROM (VALUES ('BOLETO',N'Boleto bancário'),('PIX',N'Pix'),('TED',N'Transferência (TED)'),('CARTAO',N'Cartão corporativo'),('DEPOSITO',N'Depósito identificado')) v(c,d)
WHERE NOT EXISTS (SELECT 1 FROM dbo.FormaPagamento x WHERE x.Codigo = v.c);
SET @n += @@ROWCOUNT;
INSERT dbo.Banco (CodigoBanco, NomeBanco)
SELECT v.c, v.n FROM (VALUES ('901',N'Banco Alfa (fictício)'),('902',N'Banco Beta (fictício)'),('903',N'Banco Gama (fictício)'),('904',N'Banco Delta (fictício)')) v(c,n)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Banco x WHERE x.CodigoBanco = v.c);
SET @n += @@ROWCOUNT;

-- MOTIVOS
INSERT dbo.MotivoCancelamento (Codigo, Descricao, Origem)
SELECT v.c, v.d, v.o FROM (VALUES
 ('COT01',N'Preço acima do concorrente','COTACAO'),
 ('COT02',N'Prazo de entrega inadequado','COTACAO'),
 ('COT03',N'Condição de pagamento não aprovada','COTACAO'),
 ('COT04',N'Sem retorno do cliente','COTACAO'),
 ('COT05',N'Cliente desistiu da compra','COTACAO'),
 ('PED01',N'Crédito reprovado','PEDIDO'),
 ('PED02',N'Falta de estoque','PEDIDO'),
 ('PED03',N'Solicitação do cliente','PEDIDO'),
 ('PED04',N'Erro de cadastro','PEDIDO'),
 ('NF01',N'Erro de dados na NF','NF'),
 ('NF02',N'Cancelamento pelo cliente','NF'),
 ('NF03',N'Duplicidade de emissão','NF')) v(c,d,o)
WHERE NOT EXISTS (SELECT 1 FROM dbo.MotivoCancelamento x WHERE x.Codigo = v.c);
SET @n += @@ROWCOUNT;
INSERT dbo.MotivoDevolucao (Codigo, Descricao, Responsavel)
SELECT v.c, v.d, v.o FROM (VALUES
 ('DEV01',N'Produto errado enviado','GUARDIAN'),
 ('DEV02',N'Avaria no transporte','TRANSPORTADORA'),
 ('DEV03',N'Defeito de fabricação','FORNECEDOR'),
 ('DEV04',N'CA divergente ou vencido','FORNECEDOR'),
 ('DEV05',N'Pedido em duplicidade','CLIENTE'),
 ('DEV06',N'Desistência do cliente','CLIENTE'),
 ('DEV07',N'Atraso na entrega','TRANSPORTADORA'),
 ('DEV08',N'Divergência de quantidade','GUARDIAN')) v(c,d,o)
WHERE NOT EXISTS (SELECT 1 FROM dbo.MotivoDevolucao x WHERE x.Codigo = v.c);
SET @n += @@ROWCOUNT;

-- SEGMENTO e SUBSEGMENTO
INSERT dbo.Segmento (Nome)
SELECT v.n FROM (VALUES
 (N'Indústria'),
 (N'Construção Civil'),
 (N'Logística'),
 (N'Agronegócio'),
 (N'Energia'),
 (N'Mineração'),
 (N'Serviços'),
 (N'Saúde'),
 (N'Comércio'),
 (N'Transporte')) v(n)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Segmento x WHERE x.Nome = v.n);
SET @n += @@ROWCOUNT;
INSERT dbo.Subsegmento (SegmentoID, Nome)
SELECT s.SegmentoID, v.sub FROM (VALUES
 (N'Indústria',N'Metalúrgica'),
 (N'Indústria',N'Química e Petroquímica'),
 (N'Indústria',N'Alimentos e Bebidas'),
 (N'Construção Civil',N'Edificações'),
 (N'Construção Civil',N'Infraestrutura'),
 (N'Construção Civil',N'Instalações e Acabamentos'),
 (N'Logística',N'Armazéns e Centros de Distribuição'),
 (N'Logística',N'Operadores Logísticos'),
 (N'Logística',N'Operadores Portuários'),
 (N'Agronegócio',N'Agricultura'),
 (N'Agronegócio',N'Pecuária'),
 (N'Agronegócio',N'Agroindústria'),
 (N'Energia',N'Geração'),
 (N'Energia',N'Distribuição e Transmissão'),
 (N'Energia',N'Óleo e Gás'),
 (N'Mineração',N'Extração'),
 (N'Mineração',N'Beneficiamento'),
 (N'Mineração',N'Pedreiras e Britagem'),
 (N'Serviços',N'Facilities e Limpeza'),
 (N'Serviços',N'Manutenção Industrial'),
 (N'Serviços',N'Segurança Patrimonial'),
 (N'Saúde',N'Hospitais e Clínicas'),
 (N'Saúde',N'Laboratórios'),
 (N'Saúde',N'Odontologia'),
 (N'Comércio',N'Atacado'),
 (N'Comércio',N'Varejo Especializado'),
 (N'Comércio',N'Revendedores de EPI'),
 (N'Transporte',N'Rodoviário de Cargas'),
 (N'Transporte',N'Transporte Urbano'),
 (N'Transporte',N'Aéreo e Ferroviário')) v(seg,sub)
JOIN dbo.Segmento s ON s.Nome = v.seg
WHERE NOT EXISTS (SELECT 1 FROM dbo.Subsegmento x WHERE x.SegmentoID = s.SegmentoID AND x.Nome = v.sub);
SET @n += @@ROWCOUNT;

-- TRANSPORTADORA (ficticias)
INSERT dbo.Transportadora (TransportadoraCodigo, CNPJ, RazaoSocial, NomeFantasia)
SELECT v.c, v.j, v.r, v.f FROM (VALUES
 ('TRP01','99100001000185',N'Transportes Aurora Ltda',N'Transportes Aurora'),
 ('TRP02','99100002000120',N'Rodovia Norte Logística Ltda',N'Rodovia Norte Logística'),
 ('TRP03','99100003000174',N'Expresso Serra Azul Ltda',N'Expresso Serra Azul'),
 ('TRP04','99100004000119',N'Cargas Horizonte Ltda',N'Cargas Horizonte'),
 ('TRP05','99100005000163',N'TransMar Brasil Log Ltda',N'TransMar Brasil Log'),
 ('TRP06','99100006000116',N'Rápido Planalto Ltda',N'Rápido Planalto'),
 ('TRP07','99100007000152',N'Via Leste Transportes Ltda',N'Via Leste Transportes'),
 ('TRP08','99100008000107',N'Entrega Própria Guardian Ltda',N'Entrega Própria Guardian')) v(c,j,r,f)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Transportadora x WHERE x.TransportadoraCodigo = v.c);
SET @n += @@ROWCOUNT;

-- REGRAS DE RISCO DO CLIENTE (D19). Dias e % (0-100) sao intervalos inclusivos; vale a classe mais grave entre os dois criterios.
INSERT dbo.ClienteRiscoRegra (ClasseRisco, Ordem, DiasVencidoMin, DiasVencidoMax, PercVencidoMin, PercVencidoMax, Descricao)
SELECT v.c, v.o, v.dmin, v.dmax, v.pmin, v.pmax, v.d FROM (VALUES
 ('REGULAR',1,0,5,0,0,N'Sem vencido ou atraso de até 5 dias; % vencido = 0'),
 ('ATENCAO',2,6,30,0.0001,20,N'Atraso de 6 a 30 dias OU % vencido até 20%'),
 ('RISCO',3,31,90,20.0001,40,N'Atraso de 31 a 90 dias OU % vencido de 20% a 40%'),
 ('ALTO RISCO',4,91,180,40.0001,NULL,N'Atraso de 91 a 180 dias OU % vencido acima de 40%'),
 ('CRITICO',5,181,NULL,999,NULL,N'Atraso acima de 180 dias (PercVencidoMin=999: sem criterio percentual)')) v(c,o,dmin,dmax,pmin,pmax,d)
WHERE NOT EXISTS (SELECT 1 FROM dbo.ClienteRiscoRegra x WHERE x.ClasseRisco = v.c);
SET @n += @@ROWCOUNT;

-- VALIDACAO INTERNA
IF EXISTS (SELECT 1 FROM dbo.CondicaoPagamentoParcela GROUP BY CondicaoPagamentoID HAVING SUM(Percentual) <> 100)
    THROW 50001, 'Condicao de pagamento com soma de percentuais diferente de 100.', 1;
IF (SELECT COUNT(*) FROM dbo.Filial) <> 3 THROW 50002, 'Esperadas 3 filiais.', 1;
EXEC audit.usp_RegistrarExecucao '07_Insert_MasterData.sql', 'Dados de apoio', @ini, 'OK', @n, NULL;
GO

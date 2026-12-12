-- 03_CreateTables_OLTP.sql | Guardian EPI | Tabelas (PK, DEFAULT, colunas calculadas). UNIQUE/CHECK/FK ficam em 04.
-- Idempotente: cada CREATE TABLE so executa se a tabela nao existir.
USE GuardianEPI;
GO

IF OBJECT_ID(N'dbo.Empresa', N'U') IS NULL
CREATE TABLE dbo.Empresa (
    EmpresaID INT IDENTITY(1,1) NOT NULL,
    EmpresaCodigo VARCHAR(10) NOT NULL,
    RazaoSocial VARCHAR(150) NOT NULL,
    NomeFantasia VARCHAR(100) NOT NULL,
    CNPJ CHAR(14) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Empresa_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Empresa_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Empresa PRIMARY KEY CLUSTERED (EmpresaID)
);
GO

IF OBJECT_ID(N'dbo.Regiao', N'U') IS NULL
CREATE TABLE dbo.Regiao (
    RegiaoID INT IDENTITY(1,1) NOT NULL,
    RegiaoCodigo VARCHAR(10) NOT NULL,
    NomeRegiao VARCHAR(60) NOT NULL,
    MacroRegiao VARCHAR(20) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Regiao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Regiao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Regiao PRIMARY KEY CLUSTERED (RegiaoID)
);
GO

IF OBJECT_ID(N'dbo.Filial', N'U') IS NULL
CREATE TABLE dbo.Filial (
    FilialID INT IDENTITY(1,1) NOT NULL,
    EmpresaID INT NOT NULL,
    RegiaoID INT NOT NULL,
    FilialCodigo VARCHAR(10) NOT NULL,
    NomeFilial VARCHAR(80) NOT NULL,
    TipoFilial VARCHAR(10) NOT NULL,
    CNPJ CHAR(14) NOT NULL,
    Cidade VARCHAR(80) NOT NULL,
    Estado CHAR(2) NOT NULL,
    DataAbertura DATE NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Filial_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Filial_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Filial PRIMARY KEY CLUSTERED (FilialID)
);
GO

IF OBJECT_ID(N'dbo.Deposito', N'U') IS NULL
CREATE TABLE dbo.Deposito (
    DepositoID INT IDENTITY(1,1) NOT NULL,
    FilialID INT NOT NULL,
    DepositoCodigo VARCHAR(10) NOT NULL,
    NomeDeposito VARCHAR(80) NOT NULL,
    TipoDeposito VARCHAR(20) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Deposito_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Deposito_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Deposito PRIMARY KEY CLUSTERED (DepositoID)
);
GO

IF OBJECT_ID(N'dbo.Diretor', N'U') IS NULL
CREATE TABLE dbo.Diretor (
    DiretorID INT IDENTITY(1,1) NOT NULL,
    DiretorCodigo VARCHAR(10) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    DataAdmissao DATE NOT NULL,
    DataDesligamento DATE NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Diretor_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Diretor_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Diretor_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Diretor PRIMARY KEY CLUSTERED (DiretorID)
);
GO

IF OBJECT_ID(N'dbo.Gerente', N'U') IS NULL
CREATE TABLE dbo.Gerente (
    GerenteID INT IDENTITY(1,1) NOT NULL,
    GerenteCodigo VARCHAR(10) NOT NULL,
    DiretorID INT NOT NULL,
    RegiaoID INT NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    DataAdmissao DATE NOT NULL,
    DataDesligamento DATE NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Gerente_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Gerente_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Gerente_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Gerente PRIMARY KEY CLUSTERED (GerenteID)
);
GO

IF OBJECT_ID(N'dbo.Vendedor', N'U') IS NULL
CREATE TABLE dbo.Vendedor (
    VendedorID INT IDENTITY(1,1) NOT NULL,
    VendedorCodigo VARCHAR(10) NOT NULL,
    FilialID INT NOT NULL,
    RegiaoID INT NOT NULL,
    GerenteID INT NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    DataAdmissao DATE NOT NULL,
    DataDesligamento DATE NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Vendedor_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Vendedor_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Vendedor_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Vendedor PRIMARY KEY CLUSTERED (VendedorID)
);
GO

IF OBJECT_ID(N'dbo.VendedorHistorico', N'U') IS NULL
CREATE TABLE dbo.VendedorHistorico (
    VendedorHistoricoID INT IDENTITY(1,1) NOT NULL,
    VendedorID INT NOT NULL,
    FilialID INT NOT NULL,
    RegiaoID INT NOT NULL,
    GerenteID INT NOT NULL,
    DataInicio DATE NOT NULL,
    DataFim DATE NULL,
    MotivoAlteracao VARCHAR(100) NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_VendedorHistorico_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_VendedorHistorico PRIMARY KEY CLUSTERED (VendedorHistoricoID)
);
GO

IF OBJECT_ID(N'dbo.CanalVenda', N'U') IS NULL
CREATE TABLE dbo.CanalVenda (
    CanalVendaID INT IDENTITY(1,1) NOT NULL,
    CanalCodigo VARCHAR(10) NOT NULL,
    NomeCanal VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CanalVenda_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CanalVenda_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CanalVenda PRIMARY KEY CLUSTERED (CanalVendaID)
);
GO

IF OBJECT_ID(N'dbo.CondicaoPagamento', N'U') IS NULL
CREATE TABLE dbo.CondicaoPagamento (
    CondicaoPagamentoID INT IDENTITY(1,1) NOT NULL,
    CondicaoCodigo VARCHAR(10) NOT NULL,
    Descricao VARCHAR(60) NOT NULL,
    QtdParcelas TINYINT NOT NULL,
    AVista BIT NOT NULL CONSTRAINT DF_CondicaoPagamento_AVista DEFAULT 0,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CondicaoPagamento_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CondicaoPagamento_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CondicaoPagamento PRIMARY KEY CLUSTERED (CondicaoPagamentoID)
);
GO

IF OBJECT_ID(N'dbo.CondicaoPagamentoParcela', N'U') IS NULL
CREATE TABLE dbo.CondicaoPagamentoParcela (
    CondicaoPagamentoParcelaID INT IDENTITY(1,1) NOT NULL,
    CondicaoPagamentoID INT NOT NULL,
    NumeroParcela TINYINT NOT NULL,
    PrazoDias SMALLINT NOT NULL,
    Percentual DECIMAL(9,4) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CondicaoPagamentoParcela_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CondicaoPagamentoParcela_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CondicaoPagamentoParcela PRIMARY KEY CLUSTERED (CondicaoPagamentoParcelaID)
);
GO

IF OBJECT_ID(N'dbo.Segmento', N'U') IS NULL
CREATE TABLE dbo.Segmento (
    SegmentoID INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Segmento_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Segmento_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Segmento PRIMARY KEY CLUSTERED (SegmentoID)
);
GO

IF OBJECT_ID(N'dbo.Subsegmento', N'U') IS NULL
CREATE TABLE dbo.Subsegmento (
    SubsegmentoID INT IDENTITY(1,1) NOT NULL,
    SegmentoID INT NOT NULL,
    Nome VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Subsegmento_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Subsegmento_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Subsegmento PRIMARY KEY CLUSTERED (SubsegmentoID)
);
GO

IF OBJECT_ID(N'dbo.Cliente', N'U') IS NULL
CREATE TABLE dbo.Cliente (
    ClienteID INT IDENTITY(1,1) NOT NULL,
    ClienteCodigo VARCHAR(10) NOT NULL,
    CNPJ CHAR(14) NOT NULL,
    RazaoSocial VARCHAR(150) NOT NULL,
    NomeFantasia VARCHAR(100) NOT NULL,
    TipoCliente VARCHAR(15) NOT NULL,
    SubsegmentoID INT NOT NULL,
    Cidade VARCHAR(80) NOT NULL,
    Estado CHAR(2) NOT NULL,
    RegiaoID INT NOT NULL,
    CEP CHAR(8) NOT NULL,
    FilialID INT NOT NULL,
    DataCadastro DATE NOT NULL,
    DataInativacao DATE NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Cliente_Status DEFAULT 'ATIVO',
    VendedorID INT NOT NULL,
    CanalVendaID INT NOT NULL,
    LimiteCredito DECIMAL(18,2) NOT NULL,
    CondicaoPagamentoID INT NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Cliente_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Cliente_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Cliente PRIMARY KEY CLUSTERED (ClienteID)
);
GO

IF OBJECT_ID(N'dbo.ClienteVendedorHistorico', N'U') IS NULL
CREATE TABLE dbo.ClienteVendedorHistorico (
    ClienteVendedorHistoricoID INT IDENTITY(1,1) NOT NULL,
    ClienteID INT NOT NULL,
    VendedorID INT NOT NULL,
    DataInicio DATE NOT NULL,
    DataFim DATE NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_ClienteVendedorHistorico_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_ClienteVendedorHistorico PRIMARY KEY CLUSTERED (ClienteVendedorHistoricoID)
);
GO

IF OBJECT_ID(N'dbo.Fornecedor', N'U') IS NULL
CREATE TABLE dbo.Fornecedor (
    FornecedorID INT IDENTITY(1,1) NOT NULL,
    FornecedorCodigo VARCHAR(10) NOT NULL,
    CNPJ CHAR(14) NOT NULL,
    RazaoSocial VARCHAR(150) NOT NULL,
    NomeFantasia VARCHAR(100) NOT NULL,
    CategoriaFornecedor VARCHAR(40) NOT NULL,
    Cidade VARCHAR(80) NOT NULL,
    Estado CHAR(2) NOT NULL,
    DataCadastro DATE NOT NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Fornecedor_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Fornecedor_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Fornecedor_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Fornecedor PRIMARY KEY CLUSTERED (FornecedorID)
);
GO

IF OBJECT_ID(N'dbo.Transportadora', N'U') IS NULL
CREATE TABLE dbo.Transportadora (
    TransportadoraID INT IDENTITY(1,1) NOT NULL,
    TransportadoraCodigo VARCHAR(10) NOT NULL,
    CNPJ CHAR(14) NOT NULL,
    RazaoSocial VARCHAR(150) NOT NULL,
    NomeFantasia VARCHAR(100) NOT NULL,
    Status VARCHAR(10) NOT NULL CONSTRAINT DF_Transportadora_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Transportadora_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Transportadora_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Transportadora PRIMARY KEY CLUSTERED (TransportadoraID)
);
GO

IF OBJECT_ID(N'dbo.MotivoCancelamento', N'U') IS NULL
CREATE TABLE dbo.MotivoCancelamento (
    MotivoCancelamentoID INT IDENTITY(1,1) NOT NULL,
    Codigo VARCHAR(10) NOT NULL,
    Descricao VARCHAR(100) NOT NULL,
    Origem VARCHAR(10) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_MotivoCancelamento_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_MotivoCancelamento_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_MotivoCancelamento PRIMARY KEY CLUSTERED (MotivoCancelamentoID)
);
GO

IF OBJECT_ID(N'dbo.MotivoDevolucao', N'U') IS NULL
CREATE TABLE dbo.MotivoDevolucao (
    MotivoDevolucaoID INT IDENTITY(1,1) NOT NULL,
    Codigo VARCHAR(10) NOT NULL,
    Descricao VARCHAR(100) NOT NULL,
    Responsavel VARCHAR(20) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_MotivoDevolucao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_MotivoDevolucao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_MotivoDevolucao PRIMARY KEY CLUSTERED (MotivoDevolucaoID)
);
GO

IF OBJECT_ID(N'dbo.CategoriaProduto', N'U') IS NULL
CREATE TABLE dbo.CategoriaProduto (
    CategoriaID INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CategoriaProduto_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CategoriaProduto_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CategoriaProduto PRIMARY KEY CLUSTERED (CategoriaID)
);
GO

IF OBJECT_ID(N'dbo.FamiliaProduto', N'U') IS NULL
CREATE TABLE dbo.FamiliaProduto (
    FamiliaID INT IDENTITY(1,1) NOT NULL,
    CategoriaID INT NOT NULL,
    Nome VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_FamiliaProduto_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_FamiliaProduto_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_FamiliaProduto PRIMARY KEY CLUSTERED (FamiliaID)
);
GO

IF OBJECT_ID(N'dbo.LinhaProduto', N'U') IS NULL
CREATE TABLE dbo.LinhaProduto (
    LinhaID INT IDENTITY(1,1) NOT NULL,
    FamiliaID INT NOT NULL,
    Nome VARCHAR(80) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_LinhaProduto_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_LinhaProduto_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_LinhaProduto PRIMARY KEY CLUSTERED (LinhaID)
);
GO

IF OBJECT_ID(N'dbo.Marca', N'U') IS NULL
CREATE TABLE dbo.Marca (
    MarcaID INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Marca_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Marca_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Marca PRIMARY KEY CLUSTERED (MarcaID)
);
GO

IF OBJECT_ID(N'dbo.Fabricante', N'U') IS NULL
CREATE TABLE dbo.Fabricante (
    FabricanteID INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Fabricante_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Fabricante_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Fabricante PRIMARY KEY CLUSTERED (FabricanteID)
);
GO

IF OBJECT_ID(N'dbo.Produto', N'U') IS NULL
CREATE TABLE dbo.Produto (
    ProdutoID INT IDENTITY(1,1) NOT NULL,
    ProdutoCodigo VARCHAR(10) NOT NULL,
    SKU VARCHAR(20) NOT NULL,
    DescricaoProduto VARCHAR(200) NOT NULL,
    LinhaID INT NOT NULL,
    MarcaID INT NOT NULL,
    FabricanteID INT NOT NULL,
    CA VARCHAR(10) NULL,
    UnidadeMedida VARCHAR(5) NOT NULL,
    Peso DECIMAL(9,3) NOT NULL,
    CustoMedio DECIMAL(18,4) NOT NULL,
    PrecoTabela DECIMAL(18,2) NOT NULL,
    MargemAlvo DECIMAL(9,4) NOT NULL,
    ClasseGiro CHAR(1) NOT NULL,
    DataCadastro DATE NOT NULL,
    DataDescontinuacao DATE NULL,
    Status VARCHAR(15) NOT NULL CONSTRAINT DF_Produto_Status DEFAULT 'ATIVO',
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Produto_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Produto_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Produto PRIMARY KEY CLUSTERED (ProdutoID)
);
GO

IF OBJECT_ID(N'dbo.ProdutoPrecoHistorico', N'U') IS NULL
CREATE TABLE dbo.ProdutoPrecoHistorico (
    ProdutoPrecoHistoricoID INT IDENTITY(1,1) NOT NULL,
    ProdutoID INT NOT NULL,
    DataInicio DATE NOT NULL,
    DataFim DATE NULL,
    PrecoTabela DECIMAL(18,2) NOT NULL,
    CustoMedio DECIMAL(18,4) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_ProdutoPrecoHistorico_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_ProdutoPrecoHistorico PRIMARY KEY CLUSTERED (ProdutoPrecoHistoricoID)
);
GO

IF OBJECT_ID(N'dbo.Cotacao', N'U') IS NULL
CREATE TABLE dbo.Cotacao (
    CotacaoID INT IDENTITY(1,1) NOT NULL,
    CotacaoCodigo VARCHAR(15) NOT NULL,
    DataCotacao DATE NOT NULL,
    ClienteID INT NOT NULL,
    VendedorID INT NOT NULL,
    FilialID INT NOT NULL,
    StatusCotacao VARCHAR(20) NOT NULL,
    Validade DATE NOT NULL,
    ValorCotacao DECIMAL(18,2) NOT NULL,
    MotivoCancelamentoID INT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Cotacao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Cotacao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Cotacao PRIMARY KEY CLUSTERED (CotacaoID)
);
GO

IF OBJECT_ID(N'dbo.CotacaoItem', N'U') IS NULL
CREATE TABLE dbo.CotacaoItem (
    CotacaoItemID BIGINT IDENTITY(1,1) NOT NULL,
    CotacaoID INT NOT NULL,
    ProdutoID INT NOT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    PrecoUnitario DECIMAL(18,4) NOT NULL,
    Desconto DECIMAL(18,2) NOT NULL,
    ValorBruto DECIMAL(18,2) NOT NULL,
    ValorLiquido DECIMAL(18,2) NOT NULL,
    MargemEstimada DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CotacaoItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CotacaoItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CotacaoItem PRIMARY KEY CLUSTERED (CotacaoItemID)
);
GO

IF OBJECT_ID(N'dbo.Pedido', N'U') IS NULL
CREATE TABLE dbo.Pedido (
    PedidoID INT IDENTITY(1,1) NOT NULL,
    PedidoCodigo VARCHAR(15) NOT NULL,
    PedidoPaiID INT NULL,
    PedidoTipo VARCHAR(5) NOT NULL,
    PedidoPaiTipo AS CAST(CASE WHEN PedidoPaiID IS NOT NULL THEN 'PAI' END AS VARCHAR(5)) PERSISTED,
    CotacaoID INT NULL,
    ClienteID INT NOT NULL,
    VendedorID INT NOT NULL,
    FilialID INT NOT NULL,
    CondicaoPagamentoID INT NOT NULL,
    DataPedido DATE NOT NULL,
    StatusPedido VARCHAR(25) NOT NULL,
    ValorPedido DECIMAL(18,2) NOT NULL,
    MotivoCancelamentoID INT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Pedido_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Pedido_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Pedido PRIMARY KEY CLUSTERED (PedidoID)
);
GO

IF OBJECT_ID(N'dbo.PedidoItem', N'U') IS NULL
CREATE TABLE dbo.PedidoItem (
    PedidoItemID BIGINT IDENTITY(1,1) NOT NULL,
    PedidoID INT NOT NULL,
    PedidoTipo VARCHAR(5) NOT NULL CONSTRAINT DF_PedidoItem_PedidoTipo DEFAULT 'FILHO',
    ProdutoID INT NOT NULL,
    DepositoID INT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    PrecoUnitario DECIMAL(18,4) NOT NULL,
    Desconto DECIMAL(18,2) NOT NULL,
    ValorBruto DECIMAL(18,2) NOT NULL,
    ValorLiquido DECIMAL(18,2) NOT NULL,
    Custo DECIMAL(18,2) NOT NULL,
    Margem AS CAST(ValorLiquido - Custo AS DECIMAL(18,2)) PERSISTED,
    StatusItem VARCHAR(15) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_PedidoItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_PedidoItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_PedidoItem PRIMARY KEY CLUSTERED (PedidoItemID)
);
GO

IF OBJECT_ID(N'dbo.Expedicao', N'U') IS NULL
CREATE TABLE dbo.Expedicao (
    ExpedicaoID BIGINT IDENTITY(1,1) NOT NULL,
    PedidoID INT NOT NULL,
    PedidoItemID BIGINT NOT NULL,
    FilialID INT NOT NULL,
    DepositoID INT NOT NULL,
    DataSeparacao DATE NULL,
    DataExpedicao DATE NULL,
    QuantidadeSeparada DECIMAL(18,3) NOT NULL,
    QuantidadeExpedida DECIMAL(18,3) NOT NULL,
    StatusExpedicao VARCHAR(15) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Expedicao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Expedicao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Expedicao PRIMARY KEY CLUSTERED (ExpedicaoID)
);
GO

IF OBJECT_ID(N'dbo.NotaFiscal', N'U') IS NULL
CREATE TABLE dbo.NotaFiscal (
    NotaFiscalID BIGINT IDENTITY(1,1) NOT NULL,
    NumeroNF INT NOT NULL,
    Serie SMALLINT NOT NULL,
    ChaveNFe CHAR(44) NOT NULL,
    DataEmissao DATE NOT NULL,
    DataSaida DATE NULL,
    PedidoID INT NOT NULL,
    ClienteID INT NOT NULL,
    FilialID INT NOT NULL,
    StatusNF VARCHAR(12) NOT NULL,
    ValorProdutos DECIMAL(18,2) NOT NULL,
    ValorDesconto DECIMAL(18,2) NOT NULL,
    ValorFrete DECIMAL(18,2) NOT NULL,
    ValorImpostos DECIMAL(18,2) NOT NULL,
    ValorTotal DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_NotaFiscal_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_NotaFiscal_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_NotaFiscal PRIMARY KEY CLUSTERED (NotaFiscalID)
);
GO

IF OBJECT_ID(N'dbo.NotaFiscalItem', N'U') IS NULL
CREATE TABLE dbo.NotaFiscalItem (
    NotaFiscalItemID BIGINT IDENTITY(1,1) NOT NULL,
    NotaFiscalID BIGINT NOT NULL,
    PedidoItemID BIGINT NOT NULL,
    ProdutoID INT NOT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    ValorUnitario DECIMAL(18,4) NOT NULL,
    ValorDesconto DECIMAL(18,2) NOT NULL,
    ValorTotal DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_NotaFiscalItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_NotaFiscalItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_NotaFiscalItem PRIMARY KEY CLUSTERED (NotaFiscalItemID)
);
GO

IF OBJECT_ID(N'dbo.Venda', N'U') IS NULL
CREATE TABLE dbo.Venda (
    VendaID BIGINT IDENTITY(1,1) NOT NULL,
    NotaFiscalID BIGINT NOT NULL,
    PedidoID INT NOT NULL,
    ClienteID INT NOT NULL,
    VendedorID INT NOT NULL,
    FilialID INT NOT NULL,
    DataVenda DATE NOT NULL,
    ValorBruto DECIMAL(18,2) NOT NULL,
    Desconto DECIMAL(18,2) NOT NULL,
    Impostos DECIMAL(18,2) NOT NULL,
    Frete DECIMAL(18,2) NOT NULL,
    ValorLiquido DECIMAL(18,2) NOT NULL,
    Custo DECIMAL(18,2) NOT NULL,
    MargemBruta AS CAST(ValorLiquido - Custo AS DECIMAL(18,2)) PERSISTED,
    MargemBrutaPercentual AS CAST(CASE WHEN ValorLiquido = 0 THEN 0 ELSE (ValorLiquido - Custo) / ValorLiquido END AS DECIMAL(9,4)) PERSISTED,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Venda_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Venda_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Venda PRIMARY KEY CLUSTERED (VendaID)
);
GO

IF OBJECT_ID(N'dbo.VendaItem', N'U') IS NULL
CREATE TABLE dbo.VendaItem (
    VendaItemID BIGINT IDENTITY(1,1) NOT NULL,
    VendaID BIGINT NOT NULL,
    NotaFiscalItemID BIGINT NOT NULL,
    ProdutoID INT NOT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    PrecoUnitario DECIMAL(18,4) NOT NULL,
    Desconto DECIMAL(18,2) NOT NULL,
    Impostos DECIMAL(18,2) NOT NULL,
    ValorBruto DECIMAL(18,2) NOT NULL,
    ValorLiquido DECIMAL(18,2) NOT NULL,
    CustoUnitario DECIMAL(18,4) NOT NULL,
    CustoTotal AS CAST(ROUND(Quantidade * CustoUnitario, 2) AS DECIMAL(18,2)) PERSISTED,
    MargemBruta AS CAST(ValorLiquido - ROUND(Quantidade * CustoUnitario, 2) AS DECIMAL(18,2)) PERSISTED,
    MargemPercentual AS CAST(CASE WHEN ValorLiquido = 0 THEN 0 ELSE (ValorLiquido - ROUND(Quantidade * CustoUnitario, 2)) / ValorLiquido END AS DECIMAL(9,4)) PERSISTED,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_VendaItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_VendaItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_VendaItem PRIMARY KEY CLUSTERED (VendaItemID)
);
GO

IF OBJECT_ID(N'dbo.Devolucao', N'U') IS NULL
CREATE TABLE dbo.Devolucao (
    DevolucaoID INT IDENTITY(1,1) NOT NULL,
    DevolucaoCodigo VARCHAR(15) NOT NULL,
    NotaFiscalOriginalID BIGINT NOT NULL,
    ClienteID INT NOT NULL,
    FilialID INT NOT NULL,
    DataDevolucao DATE NOT NULL,
    MotivoDevolucaoID INT NOT NULL,
    StatusDevolucao VARCHAR(12) NOT NULL,
    ValorDevolucao DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Devolucao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Devolucao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Devolucao PRIMARY KEY CLUSTERED (DevolucaoID)
);
GO

IF OBJECT_ID(N'dbo.DevolucaoItem', N'U') IS NULL
CREATE TABLE dbo.DevolucaoItem (
    DevolucaoItemID BIGINT IDENTITY(1,1) NOT NULL,
    DevolucaoID INT NOT NULL,
    NotaFiscalItemID BIGINT NOT NULL,
    ProdutoID INT NOT NULL,
    DepositoID INT NOT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    ValorUnitario DECIMAL(18,4) NOT NULL,
    ValorTotal DECIMAL(18,2) NOT NULL,
    Custo DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_DevolucaoItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_DevolucaoItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_DevolucaoItem PRIMARY KEY CLUSTERED (DevolucaoItemID)
);
GO

IF OBJECT_ID(N'dbo.Compra', N'U') IS NULL
CREATE TABLE dbo.Compra (
    CompraID INT IDENTITY(1,1) NOT NULL,
    FornecedorID INT NOT NULL,
    FilialID INT NOT NULL,
    DepositoID INT NOT NULL,
    DataCompra DATE NOT NULL,
    DataPrevistaEntrega DATE NULL,
    DataRecebimento DATE NULL,
    NumeroDocumento VARCHAR(20) NOT NULL,
    StatusCompra VARCHAR(12) NOT NULL,
    ValorTotal DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Compra_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Compra_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Compra PRIMARY KEY CLUSTERED (CompraID)
);
GO

IF OBJECT_ID(N'dbo.CompraItem', N'U') IS NULL
CREATE TABLE dbo.CompraItem (
    CompraItemID BIGINT IDENTITY(1,1) NOT NULL,
    CompraID INT NOT NULL,
    ProdutoID INT NOT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    CustoUnitario DECIMAL(18,4) NOT NULL,
    ValorTotal DECIMAL(18,2) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_CompraItem_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_CompraItem_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_CompraItem PRIMARY KEY CLUSTERED (CompraItemID)
);
GO

IF OBJECT_ID(N'dbo.EstoqueMovimentacao', N'U') IS NULL
CREATE TABLE dbo.EstoqueMovimentacao (
    EstoqueMovimentacaoID BIGINT IDENTITY(1,1) NOT NULL,
    DataMovimentacao DATE NOT NULL,
    FilialID INT NOT NULL,
    DepositoID INT NOT NULL,
    ProdutoID INT NOT NULL,
    TipoMovimentacao VARCHAR(15) NOT NULL,
    DocumentoOrigemTipo VARCHAR(20) NULL,
    DocumentoOrigemID BIGINT NULL,
    TransferenciaGrupoID BIGINT NULL,
    Quantidade DECIMAL(18,3) NOT NULL,
    CustoUnitario DECIMAL(18,4) NOT NULL,
    ValorMovimentacao AS CAST(ROUND(Quantidade * CustoUnitario, 2) AS DECIMAL(18,2)) PERSISTED,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_EstoqueMovimentacao_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_EstoqueMovimentacao PRIMARY KEY CLUSTERED (EstoqueMovimentacaoID)
);
GO

IF OBJECT_ID(N'dbo.MetaVendedor', N'U') IS NULL
CREATE TABLE dbo.MetaVendedor (
    MetaID INT IDENTITY(1,1) NOT NULL,
    Ano SMALLINT NOT NULL,
    Mes TINYINT NOT NULL,
    Periodo AS DATEFROMPARTS(Ano, Mes, 1) PERSISTED,
    VendedorID INT NOT NULL,
    FilialID INT NOT NULL,
    MetaFaturamento DECIMAL(18,2) NOT NULL,
    MetaMargemPercentual DECIMAL(9,4) NOT NULL,
    MetaMargem AS CAST(MetaFaturamento * MetaMargemPercentual AS DECIMAL(18,2)) PERSISTED,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_MetaVendedor_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_MetaVendedor_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_MetaVendedor PRIMARY KEY CLUSTERED (MetaID)
);
GO

IF OBJECT_ID(N'dbo.Entrega', N'U') IS NULL
CREATE TABLE dbo.Entrega (
    EntregaID INT IDENTITY(1,1) NOT NULL,
    PedidoID INT NOT NULL,
    NotaFiscalID BIGINT NOT NULL,
    TransportadoraID INT NOT NULL,
    DataExpedicao DATE NULL,
    DataPrevistaEntrega DATE NOT NULL,
    DataEntrega DATE NULL,
    StatusEntrega VARCHAR(22) NOT NULL,
    PrazoEntrega AS DATEDIFF(DAY, DataExpedicao, DataPrevistaEntrega) PERSISTED,
    EntregaCompleta BIT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Entrega_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Entrega_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Entrega PRIMARY KEY CLUSTERED (EntregaID)
);
GO

IF OBJECT_ID(N'dbo.FormaPagamento', N'U') IS NULL
CREATE TABLE dbo.FormaPagamento (
    FormaPagamentoID INT IDENTITY(1,1) NOT NULL,
    Codigo VARCHAR(10) NOT NULL,
    Descricao VARCHAR(60) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_FormaPagamento_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_FormaPagamento_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_FormaPagamento PRIMARY KEY CLUSTERED (FormaPagamentoID)
);
GO

IF OBJECT_ID(N'dbo.Banco', N'U') IS NULL
CREATE TABLE dbo.Banco (
    BancoID INT IDENTITY(1,1) NOT NULL,
    CodigoBanco CHAR(3) NOT NULL,
    NomeBanco VARCHAR(80) NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Banco_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Banco_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Banco PRIMARY KEY CLUSTERED (BancoID)
);
GO

IF OBJECT_ID(N'dbo.Renegociacao', N'U') IS NULL
CREATE TABLE dbo.Renegociacao (
    RenegociacaoID INT IDENTITY(1,1) NOT NULL,
    RenegociacaoCodigo VARCHAR(15) NOT NULL,
    ClienteID INT NOT NULL,
    DataRenegociacao DATE NOT NULL,
    ValorOriginalTotal DECIMAL(18,2) NOT NULL,
    DescontoConcedido DECIMAL(18,2) NOT NULL,
    ValorNegociado DECIMAL(18,2) NOT NULL,
    QtdParcelas TINYINT NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Renegociacao_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_Renegociacao_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_Renegociacao PRIMARY KEY CLUSTERED (RenegociacaoID)
);
GO

IF OBJECT_ID(N'dbo.TituloReceber', N'U') IS NULL
CREATE TABLE dbo.TituloReceber (
    TituloReceberID BIGINT IDENTITY(1,1) NOT NULL,
    NumeroTitulo VARCHAR(20) NOT NULL,
    ClienteID INT NOT NULL,
    VendaID BIGINT NOT NULL,
    NotaFiscalID BIGINT NOT NULL,
    PedidoID INT NOT NULL,
    FilialID INT NOT NULL,
    TipoTitulo VARCHAR(15) NOT NULL,
    DataEmissao DATE NOT NULL,
    ValorOriginal DECIMAL(18,2) NOT NULL,
    CondicaoPagamentoID INT NOT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_TituloReceber_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_TituloReceber_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_TituloReceber PRIMARY KEY CLUSTERED (TituloReceberID)
);
GO

IF OBJECT_ID(N'dbo.TituloReceberParcela', N'U') IS NULL
CREATE TABLE dbo.TituloReceberParcela (
    TituloReceberParcelaID BIGINT IDENTITY(1,1) NOT NULL,
    TituloReceberID BIGINT NOT NULL,
    NumeroParcela TINYINT NOT NULL,
    NumeroTituloParcela VARCHAR(25) NOT NULL,
    DataEmissao DATE NOT NULL,
    DataVencimento DATE NOT NULL,
    DataVencimentoOriginal DATE NOT NULL,
    DataProrrogacao DATE NULL,
    ValorOriginal DECIMAL(18,2) NOT NULL,
    ValorAtualizado DECIMAL(18,2) NOT NULL,
    ValorPago DECIMAL(18,2) NOT NULL CONSTRAINT DF_TituloReceberParcela_ValorPago DEFAULT 0,
    SaldoAberto DECIMAL(18,2) NOT NULL,
    DataPagamento DATE NULL,
    StatusTitulo VARCHAR(20) NOT NULL CONSTRAINT DF_TituloReceberParcela_StatusTitulo DEFAULT 'ABERTO',
    FormaPagamentoID INT NULL,
    BancoID INT NULL,
    RenegociacaoOrigemID INT NULL,
    RenegociacaoDestinoID INT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_TituloReceberParcela_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_TituloReceberParcela_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_TituloReceberParcela PRIMARY KEY CLUSTERED (TituloReceberParcelaID)
);
GO

IF OBJECT_ID(N'dbo.Recebimento', N'U') IS NULL
CREATE TABLE dbo.Recebimento (
    RecebimentoID BIGINT IDENTITY(1,1) NOT NULL,
    TituloReceberParcelaID BIGINT NOT NULL,
    DataRecebimento DATE NOT NULL,
    ValorRecebido DECIMAL(18,2) NOT NULL,
    Juros DECIMAL(18,2) NOT NULL CONSTRAINT DF_Recebimento_Juros DEFAULT 0,
    Multa DECIMAL(18,2) NOT NULL CONSTRAINT DF_Recebimento_Multa DEFAULT 0,
    DescontoFinanceiro DECIMAL(18,2) NOT NULL CONSTRAINT DF_Recebimento_DescontoFinanceiro DEFAULT 0,
    ValorLiquidoRecebido AS CAST(ValorRecebido + Juros + Multa - DescontoFinanceiro AS DECIMAL(18,2)) PERSISTED,
    FormaPagamentoID INT NULL,
    BancoID INT NULL,
    StatusRecebimento VARCHAR(12) NOT NULL CONSTRAINT DF_Recebimento_StatusRecebimento DEFAULT 'EFETIVADO',
    TipoEvento VARCHAR(22) NOT NULL CONSTRAINT DF_Recebimento_TipoEvento DEFAULT 'PAGAMENTO',
    DevolucaoID INT NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_Recebimento_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_Recebimento PRIMARY KEY CLUSTERED (RecebimentoID)
);
GO

IF OBJECT_ID(N'dbo.TituloReceberHistorico', N'U') IS NULL
CREATE TABLE dbo.TituloReceberHistorico (
    TituloReceberHistoricoID BIGINT IDENTITY(1,1) NOT NULL,
    TituloReceberParcelaID BIGINT NOT NULL,
    DataEvento DATE NOT NULL,
    TipoEvento VARCHAR(15) NOT NULL,
    StatusAnterior VARCHAR(20) NULL,
    StatusNovo VARCHAR(20) NULL,
    DataVencimentoAnterior DATE NULL,
    DataVencimentoNovo DATE NULL,
    Observacao VARCHAR(200) NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_TituloReceberHistorico_DataCriacao DEFAULT SYSDATETIME(),
    CONSTRAINT PK_TituloReceberHistorico PRIMARY KEY CLUSTERED (TituloReceberHistoricoID)
);
GO

IF OBJECT_ID(N'dbo.ClienteRiscoRegra', N'U') IS NULL
CREATE TABLE dbo.ClienteRiscoRegra (
    ClienteRiscoRegraID INT IDENTITY(1,1) NOT NULL,
    ClasseRisco VARCHAR(12) NOT NULL,
    Ordem TINYINT NOT NULL,
    DiasVencidoMin INT NOT NULL,
    DiasVencidoMax INT NULL,
    PercVencidoMin DECIMAL(9,4) NOT NULL,
    PercVencidoMax DECIMAL(9,4) NULL,
    Descricao VARCHAR(200) NULL,
    DataCriacao DATETIME2(0) NOT NULL CONSTRAINT DF_ClienteRiscoRegra_DataCriacao DEFAULT SYSDATETIME(),
    DataAtualizacao DATETIME2(0) NULL,
    RegistroAtivo BIT NOT NULL CONSTRAINT DF_ClienteRiscoRegra_RegistroAtivo DEFAULT 1,
    [RowVersion] ROWVERSION,
    CONSTRAINT PK_ClienteRiscoRegra PRIMARY KEY CLUSTERED (ClienteRiscoRegraID)
);
GO

IF OBJECT_ID(N'stg.Gen_Parametro', N'U') IS NULL
CREATE TABLE stg.Gen_Parametro (
    ParametroID INT IDENTITY(1,1) NOT NULL,
    ParametroNome VARCHAR(60) NOT NULL,
    ParametroValor VARCHAR(200) NOT NULL,
    Descricao VARCHAR(200) NULL,
    CONSTRAINT PK_Gen_Parametro PRIMARY KEY CLUSTERED (ParametroID)
);
GO

IF OBJECT_ID(N'audit.ExecucaoLog', N'U') IS NULL
CREATE TABLE audit.ExecucaoLog (
    ExecucaoLogID BIGINT IDENTITY(1,1) NOT NULL,
    Script VARCHAR(100) NOT NULL,
    Etapa VARCHAR(100) NULL,
    InicioEm DATETIME2(0) NOT NULL,
    FimEm DATETIME2(0) NULL,
    Status VARCHAR(12) NOT NULL,
    LinhasAfetadas BIGINT NULL,
    Mensagem VARCHAR(500) NULL,
    CONSTRAINT PK_ExecucaoLog PRIMARY KEY CLUSTERED (ExecucaoLogID)
);
GO

IF OBJECT_ID(N'audit.ValidacaoResultado', N'U') IS NULL
CREATE TABLE audit.ValidacaoResultado (
    ValidacaoResultadoID BIGINT IDENTITY(1,1) NOT NULL,
    ExecutadoEm DATETIME2(0) NOT NULL,
    CodigoRegra VARCHAR(10) NOT NULL,
    Categoria VARCHAR(30) NOT NULL,
    Descricao VARCHAR(200) NOT NULL,
    QtdInconsistencias BIGINT NOT NULL,
    Severidade VARCHAR(10) NOT NULL,
    CONSTRAINT PK_ValidacaoResultado PRIMARY KEY CLUSTERED (ValidacaoResultadoID)
);
GO

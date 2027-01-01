**Português** | [English](README.en.md)

# Projeto Guardian — Guardian Distribuidora de EPI

Projeto pessoal de dados que simula uma empresa fictícia, a **Guardian Distribuidora de EPI**, por meio de um ERP sintético em **Microsoft SQL Server** (banco `GuardianEPI`). O caso funcional principal é **Contas a Receber**: vendas, notas fiscais, títulos, parcelas, recebimentos, prorrogações, perdas, entregas, devoluções e fechamento mensal.

Todos os dados são **100% sintéticos**, gerados por scripts T-SQL com seed fixa (`20260101`) para o período de 2024-01-01 a 2026-10-31. Não há dados reais nem relação com sistemas corporativos — é um projeto de estudo e prática de SQL, modelagem e validação de dados.

## Estado atual

- Banco `GuardianEPI` populado pelos scripts 01–29B, com a cadeia comercial, logística e financeira completa.
- Fechamento gerencial de 31/10/2026 executado pelo script 30, com status `FECHADO_COM_RESSALVAS`.
- Catálogo documentado: **60 tabelas, 645 colunas e 105 FKs lógicas** (ver [dicionário de tabelas](docs/dicionario_tabelas.md) e [relacionamentos](docs/relacionamentos.md)).
- Volumes de referência: 1.200 clientes, 2.100 produtos, 52.407 notas fiscais/vendas, 109.442 parcelas e 107.494 recebimentos.
- Foco atual: conhecer as tabelas originais e treinar SQL (JOINs, CTEs, `ROW_NUMBER`, validações).

### Ressalvas conhecidas

- A recriação completa do banco apenas pelos scripts ainda **não foi validada** em ambiente separado.
- O backup `.bak` não foi confirmado como gerado/restaurado; apenas o script de backup está versionado, em `sql/manutencao/`.
- A limpeza do script 16 não contempla tabelas criadas pelos scripts 27, 29 e 30 — não usar como reset após essas cargas.
- O script 31 (consolidação de DDL) está pausado após erro (Msg 467) e **não** faz parte desta publicação.
- `dw.DimCalendario` cobre até 2026-10-31, mas há vencimentos até 28/02/2027; um JOIN direto com a dimensão eliminaria essas parcelas.

## Estrutura do repositório

```text
.
├── README.md
├── CONTRIBUTING.md             Guia de contribuição
├── CODE_OF_CONDUCT.md          Código de conduta
├── SECURITY.md                 Política de segurança
├── CHANGELOG.md                Histórico de mudanças
├── LICENSE                     Licença MIT
├── .github/                    Templates de issue e pull request
├── docs/                       Documentação do projeto (01–06, dicionário, relacionamentos e protheus/)
├── tests/protheus/             Validações da camada Protheus (HML)
└── sql/
    ├── 01_estrutura/           Criação do banco, schemas, tabelas, constraints, índices e calendário
    ├── 02_cadastros/           Dados mestres, clientes, produtos, fornecedores e metas
    ├── 03_transacoes/          Cotações, pedidos, compras, estoque, expedições, NFs e vendas
    ├── 04_financeiro/          Títulos, parcelas, recebimentos, prorrogações e perdas
    ├── 05_logistica_devolucoes/ Entregas e devoluções
    ├── 06_fechamento/          Fechamento mensal gerencial
    ├── diagnosticos/           Preflights 28A e 29A (SQL e JSON do catálogo)
    ├── manutencao/             Script de backup completo
    └── protheus/               Camada Protheus em HML (scripts homologados, a versionar)
```

## Ordem de execução

A ordem completa, com a função de cada script, está em [docs/02_banco_dados.md](docs/02_banco_dados.md). Em resumo:

1. Estrutura: `01` → `06`, com `correcao-da-7.sql` **antes** do script 07.
2. Cadastros e calendário: `07` → `15` (o calendário é o script 08, em `01_estrutura/`).
3. Manutenção e validação: `16` (revisar as ressalvas acima antes de executar a limpeza).
4. Transações: `17` → `23`.
5. Financeiro: `24` → `27`.
6. Logística e devoluções: `28B` e `29B` (os preflights `28A` e `29A`, em `diagnosticos/`, são diagnósticos opcionais).
7. Fechamento: `30`.

> Não versionar arquivos `.bak`, senhas ou strings de conexão.

## Documentação

- [01 — Visão geral](docs/01_visao_geral.md)
- [02 — Banco de dados SQL Server](docs/02_banco_dados.md)
- [03 — Databricks](docs/03_databricks.md)
- [04 — Modelo dimensional e Power BI](docs/04_modelo_dimensional_powerbi.md)
- [05 — Estado atual, decisões e problemas](docs/05_estado_e_decisoes.md)
- [06 — Estrutura do repositório](docs/06_estrutura_repositorio.md)
- [Dicionário de tabelas](docs/dicionario_tabelas.md)
- [Relacionamentos](docs/relacionamentos.md)
- [Camada Protheus (HML) — arquitetura](docs/protheus/arquitetura.md)

## Evolução: Guardian Lab

Em 31/12/2026 o projeto evoluiu para o **Guardian Lab**: uma distribuidora fictícia de EPI funcionando de ponta a ponta em ERP real (ERPNext), com dois anos de operação sintética, a caminho de ETL, GuardianDW no SQL Server e Power BI em PBIP/TMDL. O `GuardianEPI` deste repositório vira legado documentado — preservado, nada excluído.

Arquitetura, estado atual (concluído × ressalvas × planejado) e regras do laboratório estão em [docs/guardian_lab_evolucao.md](docs/guardian_lab_evolucao.md).

## Roadmap

A fase atual é o **SQL operacional**: em 29/12/2026 foi homologado em HML (`GuardianEPI_RestoreTest`) o piloto da camada com nomenclatura semelhante ao Protheus (`SA1010` e `SB1010`), mantida exclusivamente em HML por decisão do mantenedor, com o banco original preservado. Próxima etapa: expansão das views em lotes em HML e versionamento dos scripts homologados. Detalhes em [docs/protheus/arquitetura.md](docs/protheus/arquitetura.md).

Databricks (arquitetura medalhão: landing → bronze → silver → gold), modelo dimensional, ETL e Power BI/DAX seguem como **intenção de longo prazo**, ainda não construídos; o BI permanece em espera enquanto o foco é SQL operacional.

## Tecnologias

- Microsoft SQL Server / T-SQL
- Modelagem de dados e validação (constraints, índices, FKs, regras de negócio)
- Git e GitHub
- Documentação técnica em Markdown

## Contribuindo

Contribuições são bem-vindas! Veja o [guia de contribuição](CONTRIBUTING.md) e as [issues abertas](../../issues) — as marcadas como `good first issue` são um bom começo.

## Autor

Criado e mantido por **Julio Rodrigues** — Analista de BI e Dados (Power BI, SQL Server, Databricks), Guarulhos/SP. MBA em BI & Analytics 360.

- GitHub: [@JotaRodrigues08](https://github.com/JotaRodrigues08)
- LinkedIn: [Julio Rodrigues](https://www.linkedin.com/in/jrodrigues08-analista-de-dados-intelig%C3%AAncia-de-vendas/)

Projeto pessoal de portfólio, construído 100% com dados sintéticos.

## Licença

Copyright (c) 2026 Julio Rodrigues. Este projeto está sob a [licença MIT](LICENSE).

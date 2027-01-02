**Português** | [English](README.en.md)

# Projeto Guardian — Guardian Distribuidora de EPI

> **Status: projeto encerrado** (janeiro/2027). O Guardian chegou onde foi planejado e hoje é um **laboratório de estudos** do autor. Este repositório é o registro do que foi construído — não está aberto a contribuições e não receberá novas funcionalidades.
>
> **Em uma frase:** um ERP completo de uma distribuidora fictícia de EPI, construído do zero em **Microsoft SQL Server** com dados 100% sintéticos, para praticar SQL, modelagem e validação de dados em escala realista.

O caso funcional principal é **Contas a Receber**: vendas, notas fiscais, títulos, parcelas, recebimentos, prorrogações, perdas, entregas, devoluções e fechamento mensal — a cadeia comercial, logística e financeira inteira, do pedido ao recebimento.

Todos os dados são **100% sintéticos**, gerados por scripts T-SQL com seed fixa (`20260101`) para o período de 2024-01-01 a 2026-10-31. Não há dados reais nem relação com sistemas corporativos: é um projeto pessoal de estudo e portfólio.

## O projeto em números

| | |
|---|---|
| Tabelas documentadas | **60** (645 colunas, 105 FKs lógicas) |
| Clientes / produtos | 1.200 / 2.100 |
| Notas fiscais / vendas | 52.407 |
| Parcelas / recebimentos | 109.442 / 107.494 |
| Período simulado | jan/2024 a out/2026 |

Catálogo completo no [dicionário de tabelas](docs/dicionario_tabelas.md) e nos [relacionamentos](docs/relacionamentos.md).

## O que você encontra aqui

- **Modelagem de dados** de um ERP: cadastros, transações, financeiro, logística e fechamento, com constraints, índices e regras de negócio.
- **Scripts T-SQL numerados e reproduzíveis**, da criação do banco à carga completa, com seed fixa.
- **Validação de dados**: diagnósticos (preflights), reconciliações e fechamento gerencial executado.
- **Documentação técnica** de cada camada, incluindo decisões e problemas conhecidos.

## Como testar

**Pré-requisitos:** Microsoft SQL Server (qualquer edição recente, incluindo a Express gratuita) e uma ferramenta para executar os scripts, como o SSMS ou o Azure Data Studio.

A ordem completa, com a função de cada script, está em [docs/02_banco_dados.md](docs/02_banco_dados.md). Em resumo:

1. Estrutura: `01` → `06`, com `correcao-da-7.sql` **antes** do script 07.
2. Cadastros e calendário: `07` → `15` (o calendário é o script 08, em `01_estrutura/`).
3. Manutenção e validação: `16` (revisar as [ressalvas conhecidas](#ressalvas-conhecidas) antes de executar a limpeza).
4. Transações: `17` → `23`.
5. Financeiro: `24` → `27`.
6. Logística e devoluções: `28B` e `29B` (os preflights `28A` e `29A`, em `diagnosticos/`, são diagnósticos opcionais).
7. Fechamento: `30`.

> Não versionar arquivos `.bak`, senhas ou strings de conexão.

## Como foi construído — as etapas

1. **Modelagem do ERP** — desenho das 60 tabelas da distribuidora fictícia: cadastros (clientes, produtos, fornecedores), cadeia comercial (cotações, pedidos, compras, estoque, expedições, notas fiscais) e o caso funcional principal, **Contas a Receber** (títulos, parcelas, recebimentos, prorrogações e perdas).
2. **Carga sintética determinística** — scripts T-SQL numerados (01 a 30) gerando quase três anos de operação (jan/2024 a out/2026) com seed fixa: mesma seed, mesmos dados, sempre.
3. **Logística e devoluções** — entregas e devoluções integradas à cadeia, com diagnósticos (preflights) antes das cargas.
4. **Fechamento gerencial** — fechamento mensal executado (31/10/2026), com status e ressalvas registrados, como num processo real.
5. **Documentação e governança** — dicionário de tabelas, relacionamentos, decisões e problemas conhecidos documentados; versionamento com Git/GitHub.
6. **Camada com nomenclatura tipo Protheus (HML)** — piloto homologado em ambiente de homologação (`SA1010`, `SB1010`), mantido só em HML, com o banco original preservado.
7. **Evolução para o Guardian Lab** — a distribuidora fictícia ganhou um ERP real (ERPNext) com dois anos de operação sintética. A partir daqui, o `GuardianEPI` deste repositório vira legado documentado e laboratório de estudos de SQL; a evolução continua no Lab (ETL, GuardianDW e Power BI).

## Estado atual

- Banco `GuardianEPI` populado pelos scripts 01–29B, com a cadeia comercial, logística e financeira completa.
- Fechamento gerencial de 31/10/2026 executado pelo script 30, com status `FECHADO_COM_RESSALVAS`.
- Foco atual: conhecer as tabelas originais e treinar SQL (JOINs, CTEs, `ROW_NUMBER`, validações).
- Em 29/12/2026 foi homologado em HML (`GuardianEPI_RestoreTest`) o piloto da camada com nomenclatura semelhante ao Protheus (`SA1010` e `SB1010`), mantida exclusivamente em HML por decisão do mantenedor, com o banco original preservado. Próxima etapa dessa frente: expansão das views em lotes em HML e versionamento dos scripts homologados. Detalhes em [docs/protheus/arquitetura.md](docs/protheus/arquitetura.md).

## Evolução: Guardian Lab

Em 31/12/2026 o projeto evoluiu para o **Guardian Lab**: a mesma distribuidora fictícia funcionando de ponta a ponta em um ERP real (ERPNext), com dois anos de operação sintética, a caminho de ETL, GuardianDW no SQL Server e Power BI em PBIP/TMDL. O `GuardianEPI` deste repositório vira **legado documentado** — preservado, nada excluído — e continua sendo a base de prática de SQL operacional.

Arquitetura, estado atual (concluído × ressalvas × planejado) e regras do laboratório estão em [docs/guardian_lab_evolucao.md](docs/guardian_lab_evolucao.md).

Databricks (arquitetura medalhão: landing → bronze → silver → gold), modelo dimensional e ETL seguem como **intenção de longo prazo**, ainda não construídos neste repositório.

## Estrutura do repositório

```text
.
├── README.md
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
- [Guardian Lab — evolução](docs/guardian_lab_evolucao.md)

## Ressalvas conhecidas

Transparência sobre o que ainda não está fechado:

- A recriação completa do banco apenas pelos scripts ainda **não foi validada** em ambiente separado.
- O backup `.bak` não foi confirmado como gerado/restaurado; apenas o script de backup está versionado, em `sql/manutencao/`.
- A limpeza do script 16 não contempla tabelas criadas pelos scripts 27, 29 e 30 — não usar como reset após essas cargas.
- O script 31 (consolidação de DDL) está pausado após erro (Msg 467) e **não** faz parte desta publicação.
- `dw.DimCalendario` cobre até 2026-10-31, mas há vencimentos até 28/02/2027; um JOIN direto com a dimensão eliminaria essas parcelas.

## Tecnologias

- Microsoft SQL Server / T-SQL
- Modelagem de dados e validação (constraints, índices, FKs, regras de negócio)
- Git e GitHub
- Documentação técnica em Markdown

## Sobre este repositório

Este é um projeto pessoal de portfólio e estudo, **encerrado e sem abertura para contribuições**. O código fica público para leitura e referência: quem quiser estudar a modelagem ou os scripts pode clonar e executar no próprio ambiente, nos termos da licença MIT.

## Autor

Criado e mantido por **Julio Rodrigues** — Analista de BI e Dados (Power BI, SQL Server, Databricks), Guarulhos/SP. MBA em BI & Analytics 360.

- GitHub: [@JotaRodrigues08](https://github.com/JotaRodrigues08)
- LinkedIn: [Julio Rodrigues](https://www.linkedin.com/in/jrodrigues08-analista-de-dados-intelig%C3%AAncia-de-vendas/)

Projeto pessoal de portfólio, construído 100% com dados sintéticos.

## Licença

Copyright (c) 2026 Julio Rodrigues. Este projeto está sob a [licença MIT](LICENSE).

# Camada Protheus (HML) — arquitetura

> Estado registrado em 29/12/2026 a partir do relatório de encerramento do Auron,
> fundamentado nas evidências reportadas pelo Codex, **sem inspeção direta dos
> arquivos locais**. Scripts e relatórios homologados ainda não foram versionados
> neste repositório (ver pendências).

## Objetivo

Laboratório de SQL operacional com nomenclatura semelhante à do Protheus, para
desenvolver competências de SQL sobre uma estrutura operacional realista — **sem
reproduzir integralmente o ERP** e preservando dados, tipos, granularidade,
relacionamentos e regras de negócio do Guardian.

## Ambientes

### GuardianEPI — PRD

- Banco original integralmente preservado.
- Nenhuma alteração estrutural ou de dados.
- Fonte dos scripts 01–30 versionados neste repositório.

### GuardianEPI_RestoreTest — HML

- Laboratório de SQL operacional, criado a partir de backup FULL com teste real
  de recuperação.
- Schema `protheus` criado.
- Piloto implementado e homologado (validações reportadas sem divergências):
  - `SA1010` — 23 campos, 1.200 registros, 8 aliases.
  - `SB1010` — 21 campos, 2.100 registros, 3 aliases.

## Entregas reportadas em 29/12/2026

- Integração do Codex com o SQL Server.
- Inventário de 66 tabelas, 705 campos e 110 FKs.
- Backup FULL e teste real de recuperação.
- Reconciliação de 4.392.940 registros.
- Validação de integridade com `DBCC CHECKDB`.
- Mapeamento das 66 tabelas para nomenclatura semelhante ao Protheus.
- Dicionário de aliases elaborado.
- Piloto em HML implementado e homologado.

## Decisão vigente

Manter a camada Protheus **exclusivamente em HML por tempo indeterminado**
(decisão de Julio, 29/12/2026). Nada é promovido ao PRD sem nova decisão.

## Organização no GitHub

- **Projeto_Guardian** (este repositório): camada operacional — documentação em
  `docs/protheus/`, scripts homologados em `sql/protheus/` e validações em
  `tests/protheus/`.
- **Guardian-BI-Operacional**: dedicado à camada analítica (BI), em espera
  enquanto o foco é SQL operacional.

## Pendências

- Expansão das views em HML, em lotes (próxima sessão).
- Consolidação do dicionário operacional.
- Configuração de identidade somente leitura.
- Revisão documental das cinco constraints divergentes em nomenclatura.
- Versionamento dos scripts efetivamente homologados (solicitados ao Codex/Julio).

## Regras

- Não publicar backups, credenciais, informações sensíveis ou dados desnecessários.
- Alterações no SQL Server somente em HML e com autorização.
- Scripts só entram em `sql/protheus/` após homologação reportada.

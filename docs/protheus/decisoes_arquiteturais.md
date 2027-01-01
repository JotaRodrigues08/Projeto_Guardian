# Decisões arquiteturais — camada Protheus

## 29/12/2026 — Camada Protheus exclusivamente em HML

**Decisão (Julio):** manter a camada Protheus somente no ambiente
`GuardianEPI_RestoreTest` (HML), por tempo indeterminado.

**Contexto:** piloto homologado em HML (`SA1010`, `SB1010`) sobre cópia
restaurada do GuardianEPI, com backup FULL, teste real de recuperação,
reconciliação de 4.392.940 registros e `DBCC CHECKDB`, conforme relatório do
Auron fundamentado nas evidências do Codex.

**Consequências:**

- `GuardianEPI` (PRD) permanece integralmente preservado, sem alteração
  estrutural ou de dados.
- O objetivo é um laboratório de SQL com nomenclatura operacional semelhante
  à do Protheus, sem reproduzir integralmente o ERP.
- Dados, tipos, granularidade, relacionamentos e regras de negócio são
  preservados.
- Expansão das views acontece em lotes, só em HML.

## 29/12/2026 — Organização entre repositórios

**Proposta (Auron), aguardando aprovação de Julio no PR:** centralizar a
camada operacional neste repositório (`docs/protheus/`, `sql/protheus/`,
`tests/protheus/`) e manter o **Guardian-BI-Operacional** dedicado à camada
analítica, em espera enquanto o foco é SQL operacional.

## Regras permanentes

- Não publicar backups, credenciais, informações sensíveis ou dados
  desnecessários.
- Não executar alterações no SQL Server fora do escopo autorizado em HML.
- Scripts só são versionados após homologação reportada.
- Merge somente com autorização de Julio.

# Scripts da camada Protheus (HML)

Scripts homologados da camada Protheus serão versionados aqui, organizados em:

- `views/` — criação das views/tabelas do schema `protheus` em HML.
- `validacao/` — consultas de validação e reconciliação.
- `rollback/` — reversão controlada em HML.

Estado em 29/12/2026: piloto homologado em HML (`SA1010`, `SB1010`), conforme
relatório do Auron/Codex. Os scripts efetivamente produzidos ainda não foram
entregues para versionamento — solicitados ao Codex/Julio. Nenhum script é
recriado de memória: só entra aqui o que foi homologado.

Regras: nada de backups, credenciais ou dados desnecessários; execução
somente em HML e com autorização. Ver
[docs/protheus/arquitetura.md](../../docs/protheus/arquitetura.md).

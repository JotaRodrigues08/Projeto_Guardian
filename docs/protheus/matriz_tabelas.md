# Matriz de tabelas — camada Protheus (HML)

> Mapeamento das 66 tabelas reportado em 29/12/2026 (evidências do Codex via
> Auron, sem inspeção direta). A matriz completa ainda não foi versionada:
> esta página registra o piloto homologado e aguarda o relatório efetivo
> para preencher as demais tabelas — nada aqui é inventado.

## Piloto homologado em HML

| Tabela Protheus | Campos | Registros | Aliases | Estado |
| --- | ---: | ---: | ---: | --- |
| SA1010 | 23 | 1.200 | 8 | Homologada em HML |
| SB1010 | 21 | 2.100 | 3 | Homologada em HML |

## Inventário reportado

- 66 tabelas, 705 campos e 110 FKs inventariados.
- 4.392.940 registros reconciliados.
- Integridade validada com `DBCC CHECKDB`.
- Cinco constraints divergentes em nomenclatura, aguardando revisão documental.

## Pendente de versionamento

- Matriz completa das 66 tabelas (origem Guardian → nome Protheus → estado).
- Scripts de criação das views/tabelas do piloto e dos próximos lotes.
- Relatórios de validação e reconciliação.

Solicitado ao Codex/Julio: scripts e relatórios efetivamente produzidos, para
versionar em `sql/protheus/` e `tests/protheus/` sem publicar backups,
credenciais ou dados desnecessários.

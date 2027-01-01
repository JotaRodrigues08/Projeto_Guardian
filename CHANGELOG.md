# Changelog

Todas as mudanças relevantes deste projeto serão registradas aqui, seguindo o formato do [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/). Ainda não há release versionada; a primeira (`v0.1.0`) está planejada após a validação da recriação do banco apenas pelos scripts.

## [Não lançado]

### Adicionado

- Documentação da camada Protheus em HML (`docs/protheus/`: arquitetura, matriz de tabelas, dicionário de aliases e decisões arquiteturais), com piloto homologado em 29/12/2026 (`SA1010`, `SB1010`) conforme relatório Auron/Codex; scripts homologados ainda a versionar em `sql/protheus/` e validações em `tests/protheus/`.
- Arquivos de governança: `CODE_OF_CONDUCT.md`, `SECURITY.md`, `CHANGELOG.md`, `.gitattributes` e `.editorconfig`.
- Configurações de lint (`.markdownlint.json` e `.sqlfluff`, dialeto T-SQL). O workflow `.github/workflows/lint.yml` (modo relatório, sem bloquear merges) será registrado aqui quando for incluído e executado pela primeira vez.
- Proteção no `.gitignore` contra arquivos de banco/backup do SQL Server e arquivos de editor.

### Corrigido

- `docs/02_banco_dados.md` e `docs/05_estado_e_decisoes.md` agora registram que o script 30 está no repositório, em `sql/06_fechamento/`.
- Árvore de estrutura do README e `docs/06_estrutura_repositorio.md` alinhados à estrutura real do repositório.

## Histórico inicial — 2026-12-12

### Adicionado

- Publicação do Projeto Guardian: README, documentação em `docs/` e scripts SQL 01–30 organizados por etapa em `sql/`, com diagnósticos 28A/29A e script de backup.
- Licença MIT, `CONTRIBUTING.md`, templates de issue e pull request e seção “Contribuindo” no README.
- Repositório tornado público e aberto a contribuidores, com descrição, tópicos e 4 issues iniciais.

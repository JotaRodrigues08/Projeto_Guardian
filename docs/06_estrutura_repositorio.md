# 6. Estrutura do repositório

Estrutura atual do repositório público `JotaRodrigues08/Projeto_Guardian`:

```text
Projeto_Guardian/
├─ README.md
├─ CONTRIBUTING.md            (guia de contribuição)
├─ CODE_OF_CONDUCT.md
├─ SECURITY.md
├─ CHANGELOG.md
├─ LICENSE                    (MIT)
├─ .gitignore / .gitattributes / .editorconfig
├─ .github/
│  ├─ ISSUE_TEMPLATE/         (bug_report.md, feature_request.md)
│  └─ PULL_REQUEST_TEMPLATE.md
├─ docs/                      (01–06 .md, dicionario_tabelas.md, relacionamentos.md)
└─ sql/
   ├─ 01_estrutura/           (01–06, correcao-da-7, 08, 16)
   ├─ 02_cadastros/           (07, 09–15)
   ├─ 03_transacoes/          (17–23)
   ├─ 04_financeiro/          (24–27)
   ├─ 05_logistica_devolucoes/ (28B, 29B)
   ├─ 06_fechamento/          (30)
   ├─ diagnosticos/           (28A, 29A .sql/.json)
   └─ manutencao/             (GuardianEPI_Backup_Full.sql)
```

## Estrutura futura (proposta, ainda não criada)

Estas pastas só serão criadas quando as respectivas etapas começarem — o Git não versiona pastas vazias:

```text
├─ assets/          (logo e imagens do projeto)
├─ treinamento_sql/ (exercícios e consultas de treino)
├─ databricks/      (ingestão e camadas bronze/silver/gold — roadmap)
└─ powerbi/         (modelo dimensional, medidas DAX e relatório — roadmap)
```

## Regras

- Não renumerar scripts existentes; a numeração define a ordem de execução.
- Não versionar: `.bak`, arquivos de banco (`.mdf`, `.ldf`), senhas, strings de conexão ou dados reais. Todos os dados do projeto são sintéticos.

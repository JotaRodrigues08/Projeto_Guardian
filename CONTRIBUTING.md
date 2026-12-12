# Como contribuir — Projeto Guardian

Obrigado pelo interesse em contribuir! O Projeto Guardian é um ERP sintético em SQL Server (banco `GuardianEPI`) criado para estudo e prática de SQL, modelagem e validação de dados, com Contas a Receber como caso funcional principal. Todas as contribuições são bem-vindas: correções de scripts, documentação, consultas de treino, validações e as próximas etapas do roadmap (Databricks, modelo dimensional e Power BI).

## Antes de começar

- Leia o [README](README.md) e a documentação em [`docs/`](docs/), principalmente [01 — Visão geral](docs/01_visao_geral.md), [02 — Banco de dados](docs/02_banco_dados.md) e [05 — Estado atual, decisões e problemas](docs/05_estado_e_decisoes.md).
- Veja as [issues abertas](../../issues) — as marcadas como `good first issue` são um bom ponto de partida.
- Para mudanças grandes (nova camada, novo módulo, mudança de modelagem), abra uma issue antes para discutirmos a abordagem.

## Ambiente

- Microsoft SQL Server (qualquer edição recente; o banco usa collation `Latin1_General_100_CI_AI`, recovery `SIMPLE` e `READ_COMMITTED_SNAPSHOT ON`).
- Execute os scripts na ordem documentada em [docs/02_banco_dados.md](docs/02_banco_dados.md). Atenção: `correcao-da-7.sql` roda **antes** do script 07.
- Os dados são 100% sintéticos e determinísticos (seed `20260101`): mesma seed e mesmos scripts devem gerar os mesmos dados.

## Fluxo de contribuição

1. Faça um fork do repositório.
2. Crie uma branch a partir da `main` com um nome descritivo, por exemplo `fix/calendario-2027` ou `docs/dicionario-tabelas`.
3. Faça suas alterações seguindo as convenções abaixo.
4. Abra um pull request descrevendo o que mudou, por quê e como você testou. Se o PR resolve uma issue, cite-a (ex.: `Closes #12`).

## Convenções dos scripts SQL

- Os scripts são numerados e executados em ordem; **não renumere** scripts existentes. Scripts novos de correção ou complemento usam sufixo de letra (ex.: `28A`, `29B`) ou entram como issue para discussão.
- Mantenha o cabeçalho comentado de cada script atualizado: objetivo, dependências e regras de negócio aplicadas.
- Não altere constraints para "forçar" uma carga passar — corrija a origem dos dados ou registre o problema numa issue (ver decisões em [docs/05](docs/05_estado_e_decisoes.md)).
- Scripts devem ser idempotentes sempre que possível, ou deixar claro no cabeçalho quando não são.
- Cuidado com o script `16_Maintenance_And_Validation.sql`: a limpeza dele não contempla tabelas dos scripts 27, 29 e 30. Não o use como reset após essas cargas.
- Nunca versione arquivos `.bak`, senhas, strings de conexão ou dados reais. Tudo aqui é sintético.

## Documentação

- Documentação em português brasileiro, em Markdown, dentro de `docs/`.
- Se mudar estrutura, volumes ou regras, atualize também o [dicionário de tabelas](docs/dicionario_tabelas.md) e os [relacionamentos](docs/relacionamentos.md) quando aplicável.
- Não invente métricas: resultados citados devem vir de execuções reais dos scripts.

## Reportando problemas

Use o template de bug e inclua: script executado, ordem de execução, versão/edição do SQL Server, mensagem de erro completa e o que você esperava que acontecesse.

## Licença

Ao contribuir, você concorda que sua contribuição será licenciada sob a [licença MIT](LICENSE) do projeto.

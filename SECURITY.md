# Política de Segurança

## Escopo

O Projeto Guardian é um projeto pessoal de estudo. Todos os dados são **100% sintéticos**, gerados por scripts, e não há relação com sistemas ou dados corporativos reais.

Mesmo assim, tratamos segurança a sério:

- **Nunca** versione credenciais, senhas, strings de conexão, arquivos `.env` ou backups de banco (`.bak`). O `.gitignore` já cobre os casos mais comuns.
- Scripts devem ser executados apenas em ambientes de estudo próprios, nunca apontando para bancos de produção.

## Como reportar uma vulnerabilidade

Se você encontrar algo que possa expor credenciais, dados ou permitir execução indevida de código:

1. **Não** abra uma issue pública com detalhes exploráveis nem com segredos.
2. Use o recurso de **relato privado de vulnerabilidade** do GitHub (aba *Security* do repositório), se disponível, ou entre em contato com o mantenedor pelo perfil no GitHub.
3. Descreva o problema, o arquivo afetado e como reproduzir, sem incluir credenciais reais.

## Versões suportadas

Correções são aplicadas apenas na branch `main`, que é a única versão mantida do projeto no momento.

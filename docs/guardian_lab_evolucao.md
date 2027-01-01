# Guardian Lab — a evolução do Projeto Guardian

> Dados sintéticos, processos reais, arquitetura corporativa.
> Laboratório pessoal de estudo, sem emissão fiscal real e sem caráter produtivo.

## Por que evoluir

O Guardian nasceu como um ERP sintético em SQL Server (banco `GuardianEPI`): 66 tabelas, camada analítica com 29 views no schema `bi` e validação em T-SQL. Ele ensina o dado, mas não o processo que gera o dado.

Para entender como um número nasce no BI, é preciso da operação: comprar, estocar, vender, faturar, receber. O **Guardian Lab** adiciona essa camada: uma distribuidora fictícia de EPI funcionando de ponta a ponta em um ERP real.

## Arquitetura

```text
ERPNext (processos) → MariaDB → ETL (Python) → GuardianDW (SQL Server) → Power BI (PBIP/TMDL)
```

O `GuardianEPI` original vira **legado documentado**: backups, histórico e scripts preservados, nada excluído. A camada com nomenclatura tipo Protheus permanece somente em HML.

## Estado em 01/01/2027

### Concluído (reportado e evidenciado)

- ERPNext v16.64.2 local (Ubuntu/WSL2, Docker Compose, MariaDB, Redis), 9 serviços operacionais, backup com integridade verificada.
- Dados mestres sintéticos: 500 produtos de EPI com SKU e atributos, 350 clientes, 50 fornecedores, 12 vendedores, 30 marcas fictícias.
- Histórico de janeiro/2025 a dezembro/2026: 23.000 pedidos de venda, 21.000 faturas, 630 devoluções, 2.700 pedidos de compra, 2.500 recebimentos, 2.500 faturas de compra e 27.751 registros de pagamento.
- Faturamento após devoluções: R$ 9.563.162,90 em 2025, R$ 13.355.417,42 em 2026 e R$ 22.918.580,32 no consolidado. Não equivale a receita líquida fiscal nem a lucro.
- Identidade Guardian aplicada: 11 módulos em português, dashboard com filtros mensal e anual. Roxo `#8B2BE2`, preto `#17131F`, prata `#C0C0C0`, branco `#F5F4F8` — *Mais segurança para grandes conquistas*.

### Ressalvas

- Restauração real do backup e homologação de 24 horas ainda não realizadas.
- Os testes são reportados pela execução, não auditoria independente. Lucro e tributos não foram validados.

### Planejado

1. Tributação e DRE didáticas, identificadas como simulação.
2. Extração do ERP e ETL em Python.
3. GuardianDW no SQL Server, com modelagem dimensional.
4. Power BI em PBIP/TMDL: modelagem, Power Query e DAX, validados em T-SQL — mesmo filtro, mesmo número no SQL e no BI.
5. Testes e CI/CD; evolução futura para Lakehouse/Databricks.

## Regras do laboratório

- Somente dados sintéticos; nenhum dado real, credencial ou backup versionado.
- Concluído, em desenvolvimento e planejado são sempre distinguidos.
- O legado é preservado; evolução não apaga história.

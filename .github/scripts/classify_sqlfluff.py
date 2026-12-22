#!/usr/bin/env python3
"""Classifica o relatório JSON do SQLFluff e emite um resumo em Markdown.

Estados distinguidos (nunca tratar ausência de relatório como zero):
- análise concluída sem ocorrências
- análise concluída com ocorrências (PRS/LXR/TMP/demais regras)
- arquivo esperado ausente do relatório (ignorado ou não analisado)
- relatório ausente ou inválido
- falha de execução da ferramenta (exit code inesperado)

Uso:
  classify_sqlfluff.py --report sqlfluff-report.json --exit-code 1 \
      --sql-dir sql --summary resumo.md

Exit code: 0 = análise concluída (com ou sem ocorrências);
           2 = relatório ausente/inválido, arquivo ignorado ou falha da ferramenta.
"""

import argparse
import json
import os
import sys
from collections import Counter

CATEGORIES = {
    "PRS": "Erros de parsing (PRS)",
    "LXR": "Erros de análise léxica (LXR)",
    "TMP": "Erros de templating (TMP)",
}
OTHER = "Violações das demais regras de lint"


def expected_sql_files(sql_dir):
    found = []
    for dirpath, _dirnames, filenames in os.walk(sql_dir):
        for name in filenames:
            if name.endswith(".sql"):
                found.append(os.path.join(dirpath, name).replace(os.sep, "/"))
    return sorted(found)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--report", required=True)
    parser.add_argument("--exit-code", type=int, required=True,
                        help="exit code do sqlfluff (0=limpo, 1=ocorrências)")
    parser.add_argument("--sql-dir", default="sql")
    parser.add_argument("--summary", required=True)
    args = parser.parse_args()

    lines = ["## SQL (T-SQL) — SQLFluff, execução única com relatório JSON", ""]
    status = 0

    def finish(code):
        with open(args.summary, "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")
        print("\n".join(lines))
        return code

    if args.exit_code not in (0, 1):
        lines.append(f"- **Estado: falha de execução da ferramenta** "
                     f"(sqlfluff retornou exit code {args.exit_code}). "
                     "Resultados não são confiáveis; ver log da execução.")
        return finish(2)

    if not os.path.isfile(args.report) or os.path.getsize(args.report) == 0:
        lines.append("- **Estado: relatório ausente.** Não é possível afirmar "
                     "zero ocorrências; ver log da execução.")
        return finish(2)

    try:
        with open(args.report, encoding="utf-8") as fh:
            report = json.load(fh)
        if not isinstance(report, list):
            raise ValueError("relatório JSON não é uma lista")
        for entry in report:
            if "filepath" not in entry or "violations" not in entry:
                raise ValueError("entrada do relatório sem filepath/violations")
    except (json.JSONDecodeError, ValueError) as exc:
        lines.append(f"- **Estado: relatório inválido** ({exc}). "
                     "Não é possível afirmar zero ocorrências; ver log da execução.")
        return finish(2)

    def normalize(path):
        path = os.path.normpath(path.replace(os.sep, "/"))
        return path[2:] if path.startswith("./") else path

    expected = [normalize(p) for p in expected_sql_files(args.sql_dir)]
    reported = sorted(normalize(e["filepath"]) for e in report)
    missing = [p for p in expected if p not in reported]
    duplicates = sorted(p for p, n in Counter(reported).items() if n > 1)

    counts = Counter()
    per_file = {}
    for entry in report:
        file_counts = Counter()
        for violation in entry["violations"]:
            code = violation.get("code", "?")
            category = CATEGORIES.get(code, OTHER)
            counts[category] += 1
            file_counts[code] += 1
        if file_counts:
            per_file[entry["filepath"]] = file_counts

    total = sum(counts.values())
    lines.append(f"- Arquivos SQL esperados: {len(expected)}; "
                 f"presentes no relatório: {len(reported)}.")
    if missing:
        status = 2
        lines.append(f"- **Estado: {len(missing)} arquivo(s) ignorado(s) ou não "
                     "analisado(s)** (ausentes do relatório):")
        for path in missing:
            lines.append(f"  - `{path}`")
    if duplicates:
        status = 2
        lines.append(f"- **Estado: relatório com {len(duplicates)} arquivo(s) "
                     "duplicado(s)** (cobertura não confiável):")
        for path in duplicates:
            lines.append(f"  - `{path}`")
    if total == 0 and not missing and not duplicates:
        lines.append("- **Estado: análise concluída sem ocorrências.**")
    elif total > 0:
        lines.append(f"- **Estado: análise concluída com {total} ocorrência(s).**")
    for category in list(CATEGORIES.values()) + [OTHER]:
        lines.append(f"  - {category}: {counts.get(category, 0)}")
    if per_file:
        lines.append("- Ocorrências por arquivo (código: quantidade):")
        for path in sorted(per_file):
            detail = ", ".join(f"{c}: {n}" for c, n in sorted(per_file[path].items()))
            lines.append(f"  - `{path}` — {detail}")
    lines.append("- Execução SQL: **não testada** (sem acesso a banco nesta etapa); "
                 "erros de parsing podem refletir limitação do parser T-SQL, "
                 "não necessariamente erro do script.")
    return finish(status)


if __name__ == "__main__":
    sys.exit(main())

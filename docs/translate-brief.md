# Brief: translating a dashboard to German

Project: /home/simonm/projects/duckdb/gesundheit (anofox-visualization SQL dashboards, see README.md).
The data root `data/v1` has just been switched to **German category values**: every English
category value of the parquet files was replaced by its German counterpart from
`pipeline/i18n_de.csv` (columns `en,de`). ICD names (`dis_costs.name`) are German now too
(`pipeline/icd_names.csv`). Your dashboards still contain the old English literals, so they break.

## Your job, per dashboard file `dashboards/<name>.sql`

1. **Every string literal that matches a data value** (in WHERE/CASE/IN lists, `::COLORS` maps
   `'Name:#hex; …'`, `area = 'Hospital treatment'` …) must become the German value from
   `pipeline/i18n_de.csv`. Look up each one; do not guess. Check the real values with
   `.cache/tools/duckdb-v1.5.6/duckdb -c "SELECT DISTINCT <col> FROM 'data/v1/<file>.parquet'"`.
   Category names you build yourself in CASE expressions: translate them too, and **never put
   `,` or `:` in a category name** (they break `::COLORS`).
2. **Translate every user-visible text into good, natural German** (not word-for-word):
   `::TITLE`, `::INFO`, `::LABEL`, `::DELTA_LABEL`, `::TOOLTIP_FORMAT` text, `::STORY`,
   `::MARKDOWN`, `::EMPTY`, `::GROUP`, `::TAB` names, input labels and option labels (`::BUTTONS`
   values shown to the user, `::OPTION_LABEL`), column aliases shown in tables
   (`AS "Area"` → `AS "Bereich"`), `::YTITLE`/`::XTITLE`, the header comments
   `-- @title`, `-- @nav`, `-- @description` (keep `@description` ≤ 160 characters), `-- @tags`.
   Use the established German terms of the field: Gesundheitsausgaben, Ausgabenträger,
   Leistungsarten, Einrichtungen, Krankheitskosten, Gesetzliche Krankenversicherung (GKV),
   Soziale Pflegeversicherung (SPV), Private Krankenversicherung (PKV), Krankenkassen,
   Gesundheitsfonds, Zusatzbeitrag, Schätzerkreis, Bundeszuschuss, Einzelplan 15, Soll/Ist,
   Länder, Bundesländer, je Einwohner, je Versicherten, Anteil am BIP, Mrd. € (not "bn"),
   Mio. €. Use "Mrd. €" in formats: `' Mrd. €'`, short axis form `' Mrd.'`.
   Sie-Form for instructions ("Klicken Sie …"). Keep the house style: titles state the finding.
3. Locale: `SELECT 'en-IE'::LOCALE;` → `SELECT 'de-DE'::LOCALE;` (German number format).
   Numbers that you format yourself into strings with `round(x, 1) || …` show a decimal point:
   wrap them as `replace(round(x, 1)::VARCHAR, '.', ',')` where a decimal number is printed in a
   title/label/caption (integers need nothing). Format templates like `{y:.1f}` are formatted by
   the locale already. Dates: German month names via strftime are English; avoid month names
   or write numeric dates (`%d.%m.%Y`).
4. Links between pages (`'/d/flows?v.fl_year={x}'`) stay as they are (ids unchanged).
   Variable names (`fl_year` …) stay. Values of input variables that the SQL compares against
   (e.g. `fl_unit` = 'bn €', `cp_measure` = 'per inhabitant', `fl_dim` = 'Services') may be
   translated, but then change every comparison consistently.
5. **Keep the logic.** Do not drop panels or change the analysis. Every claim in a title must
   still be computed from the data (several are) — keep it so.
6. **Structure rule (browser!):** every `CREATE OR REPLACE TEMP VIEW/TABLE` must stay *before*
   the first `::TAB` (the DuckDB-Wasm site runs a tab's CREATEs only when the tab opens, but SET
   VARIABLEs at load). Do not move them into tabs.

## Check (must be clean before you finish)

```sh
cd /home/simonm/projects/duckdb/gesundheit
export PATH=$PWD/.cache/tools/duckdb-v1.5.6:$PATH
.cache/tools/v2026.11.27/dashboard --check --strict --data data/v1 dashboards/<name>.sql
```
`clean` (or only `lint/allowed` notes) is required: 0 errors, 0 warnings. Legends that do not fit
(render-warning) → shorten the category names. Then render and look at it:
```sh
/tmp/claude-1000/-home-simonm-projects-duckdb-gesundheit/ae4f6e1f-e732-4a53-b9be-b8fcef631db0/scratchpad/shot.sh dashboards/<name>.sql
# writes scratchpad/<name>_0.png, _1.png … (1400 px slices); Read them and fix what looks wrong
```
Also confirm no panel shows "No data"/empty because a literal was not translated: for each
panel that filters on a category literal, the render must show data.

Do not edit `pipeline/`, `data/`, `scripts/` or other dashboards than yours; do not run
`pipeline/build.sh` (someone else is building new data files meanwhile — if `data/v1` is briefly
missing, wait a few seconds and retry). Do not commit.

Report back: the files done, the check output, and anything you could not translate cleanly.

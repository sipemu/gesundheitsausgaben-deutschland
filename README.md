# Gesundheitsausgaben Deutschland

- **[→ Die Geschichte lesen: „Mehr als Alterung“](https://sipemu.github.io/gesundheitsausgaben-deutschland/geschichte/)**
- **[→ Zu den Dashboards](https://sipemu.github.io/gesundheitsausgaben-deutschland/)**
- **[→ Die Geschichte zu den Hausärzten lesen: „Wer wird mein Hausarzt?“](https://sipemu.github.io/gesundheitsausgaben-deutschland/hausaerzte/)**

GitHub Pages, Datenstand November 2026.

[![Die Geschichte, Kapitel 1: Der Befund](docs/img/geschichte-befund.png)](https://sipemu.github.io/gesundheitsausgaben-deutschland/geschichte/)

Wohin das Geld im deutschen Gesundheitswesen fließt: wer zahlt, welche
Einrichtungen es erhalten, für welche Leistungen und Krankheiten, wie sich die
Ausgaben der gesetzlichen Krankenversicherung **2025 und 2026** entwickeln,
warum die Ausgaben wachsen und wie Bundesländer und andere Staaten
abschneiden. Dazu eine Geschichte in elf Kapiteln: **„Mehr als Alterung: Wie
sich die Gesundheitsausgaben zusammensetzen“**.

Alle Seiten sind reine SQL-Dateien, gerendert mit
[anofox-visualization](https://github.com/DataZooDE/anofox-visualization)
(Version in `dashboards/blueprint.json` festgelegt). Sie laufen im Browser auf
DuckDB-Wasm, ohne Server: Die Site ist statisch, die Daten liegen als Parquet
daneben.

**Stand:** Der Strict-Check ist auf allen 10 Seiten sauber (8 Dashboards, 2 Geschichten), die statische Site
ist in Chrome getestet. Die Site wird lokal gebaut und als Ganzes nach
`gh-pages` geschoben (siehe [Veröffentlichen](#veröffentlichen)); eine CI gibt
es noch nicht.

## Die Geschichte

Elf Kapitel, jeweils eine Bildschirmseite, mit „Next“/„Back“ oder den Nummern
oben rechts. Ein Klick auf ein Diagramm öffnet die Dashboard-Seite, die tiefer
geht.

1. **Der Befund:** 538 Mrd. € im Jahr 2024, 12,3 % des BIP, Platz 3 der OECD
   bei den Ausgaben je Einwohner.
2. **Die naheliegende Erklärung:** das Altersprofil der Kosten je Kopf; Ältere
   kosten ein Vielfaches der Jüngeren.
3. **Was die Alterung rechnerisch erklärt:** Zerlegung des Wachstums
   1992–2024 in Bevölkerung, Alterung und Rest.
4. **Wohin das Mehr geht:** „Mehr Versorgung“ nach Leistungsart und Alter, mit
   Verbraucher- oder Gesundheitspreisen.
5. **Krankheiten und Krankenhaus:** welche Krankheitskapitel wachsen; Fälle und
   Kosten je Fall im Krankenhaus.
6. **Pflege:** Zerlegung der Pflegeausgaben in Alterung, Pflegequote und
   Ausgaben je Pflegebedürftigem.
7. **Pflege, Szenario „Trend 1999–2015 fortgesetzt“:** wie weit die
   Pflegeausgaben über dem früheren Trend liegen (keine Kausalaussage).
8. **Was das für die Gesamtausgaben bedeutet.**
9. **Die GKV 2025 und 2026:** jüngste Quartalszahlen, Defizite, Zusatzbeiträge.
10. **Ausblick bis 2035:** Szenarien, keine Vorhersage, mit der schwächsten
    Annahme offen benannt.
11. **Vorbehalte und Quellen.**

![Die Geschichte, Kapitel 10: Ausblick bis 2035](docs/img/geschichte-ausblick.png)

## Die Geschichte zu den Hausärzten

**„Wer wird mein Hausarzt? Warum Praxen keine neuen Patienten aufnehmen“**
(`hausaerzte/`), elf Kapitel, aufgebaut wie die erste Geschichte. Das
Szenario rechnet `pipeline/build_hausaerzte_story.sql` (Methode:
[docs/methoden.md](docs/methoden.md), Abschnitt 10).

1. **Der Befund:** Versichertenbefragung der KBV (2013: 19 %, 2019: 27 %
   „zu wenig Hausärzte am Wohnort“), Terminservicestellen, freie
   Hausarztzulassungen (Niederlassungsmöglichkeiten nach der Bedarfsplanung,
   bis die Region als überversorgt gilt, 110 %).
2. **Köpfe stabil, Arztzeit sinkt:** je 100 000 Einwohner 67 Köpfe wie 2013,
   aber 6 % weniger Vollzeitäquivalente; 31 % angestellt, 17 % Teilzeit.
3. **Ruhestandswelle und Nachwuchs:** 37 % sind 60 oder älter; Zu- und
   Abgänge aus der Altersstruktur; Facharztanerkennungen Allgemeinmedizin.
4. **Mehr Nachfrage durch Alterung:** Bedarfsindex aus Bevölkerung und
   GKV-Ausgabenprofil (BAS), V1–V5.
5. **Regional: wo Hausärzte fehlen:** Karte der 985 hausärztlichen
   Planungsbereiche nach Versorgungsgrad (unter 75 % = Schwelle zur
   Unterversorgung, festgestellte Unterversorgung im Hinweis) und Anteil der
   Hausärzte über 65 je Kreis; wo beides zusammenkommt.
6. **Geld:** Honorar, Auszahlungsquote (das Budget griff kaum), Praxiskosten.
7. **Deutschland im Vergleich:** OECD, Allgemeinärzte je 1 000 und Anteil an
   allen Ärzten.
8. **Szenario 2035:** Angebot gegen Bedarf in Vollzeitstellen, mit
   Zerlegung der Lücke.
9. **Was helfen könnte:** vier Hebel als Schalter (Ruhestand, Weiterbildung,
   Delegation, Bürokratie), alle Kombinationen gerechnet.
10. **Optionen im Überblick:** Belege, Wirkung im Szenario, Zeithorizont,
    Abwägungen (auch Primärarztsystem, Telemedizin, Entbudgetierung).
11. **Vorbehalte und Quellen.**

## Die Dashboard-Seiten

![Dashboard, Übersicht](docs/img/dashboard-uebersicht.png)

| Seite | Frage | Inhalt |
|---|---|---|
| **Einstieg** | Neu hier? | 6 Diagramme, Titel aus den Daten berechnet, jedes führt zu seiner Seite: wie viel, wer zahlt, wohin es fließt, welche Krankheiten, 2026 bisher, warum es wächst |
| **Übersicht** (Startseite) | Wie viel 2025 und 2026, und wo wächst es? | Kennzahlen (Gesundheitsausgaben 2025 als Prognose, GKV 1. Hj. 2026, GKV-Schätzung 2026, Zusatzbeitrag, Bundeshaushalt, Saldo Gesundheitsfonds); Wachstum nach GKV-Bereich; Brücke des Anstiegs 2025; GKV je Quartal seit 2023; Ausgaben seit 1992; Saldo Kassen und Gesundheitsfonds |
| **Geldflüsse** | Wer zahlt, welche Einrichtungen, welche Leistungen? | jedes Jahr 1992–2024 und jeder Ausgabenträger: Sankey Ausgabenträger → Einrichtung → Leistung; Drilldown-Treemap; Heatmaps „wer zahlt wofür“; Verlauf nach Ausgabenträger, Leistungsart und Einrichtung (Mrd. €, je Einwohner, % des BIP; in Preisen 2017 wahlweise mit Verbraucherpreisen oder mit dem Preisindex der Gesundheitsausgaben je Kategorie); Preisindex je Einrichtung seit 1992 |
| **Krankheiten** | Welche Krankheiten, Altersgruppen, Patienten kosten am meisten? | ICD-10-Drilldown (21 Kapitel → 130 Gruppen), teuerste Diagnosen, Kosten je Kopf nach Alter und Geschlecht, Altersprofil je Kapitel, Einrichtungen je Kapitel, Veränderung 2015–2024 |
| **Kassen und Haushalt** | Wie steht es um die Kassen? | GKV nach Bereichen (Tabelle, Quartale, Wachstums-Heatmap); Einnahmen des Gesundheitsfonds, Zusatzbeiträge aller Kassen, Finanzergebnis nach Kassenart, Schätzerkreis 2025–2027; Pflegeversicherung; private Krankenversicherung; Bundeshaushalt Gesundheit 2024–2027; Hausärzte (GKV-Honorar je Quartal 2013–2024 Q3 gegen Fachärzte, je Arzt und je Fall, Auszahlungsquote, Kostenstruktur einer Praxis für Allgemeinmedizin, Hausärzte je 100 000 Einwohner, Alter und Anstellung, hausarztzentrierte Versorgung nach § 73b). Schalter „Werte“: nominal oder in Preisen 2017 (Verbraucherpreisindex; ab November 2026 und für 2027 mit der Herbstprojektion 2026 der Bundesregierung, mit * markiert) |
| **Treiber und Ausblick** | Warum wachsen die Ausgaben, und welche Szenarien gibt es bis 2035? | *Demografie-Korrektur:* Altersprofil der Kosten (Bayes-Modell mit credentia), Altersstruktur-Index 1992–2045 (Bevölkerungsvarianten V1–V5), Ausgaben je Kopf nominal, altersbereinigt, alters- und preisbereinigt. *Mehr Versorgung:* das Plus 2015 → 2024 nach Leistungsart, Einrichtung, Alter und Krankheit, Schalter Verbraucher- oder Gesundheitspreise. *Ausblick bis 2035:* Treibermodell und 2000 simulierte Pfade für 60 Szenarien, Rückblick-Test, Zerlegung. Dazu Preise, Krankenhäuser, Pflege (mit der Pflegereform 2017: Sprung der Pflegeversicherung 2016 → 2018 zerlegt in Demografie, Überleitung, neue Empfänger, Ausgaben je Empfänger, erweiterte Leistungen), Personal |
| **Vergleich** | Bundesländer und Staaten | Karte und Rangfolge je Land (je Kopf, % des BIP, GKV je Versicherten), Finanzierung je Land; OECD: Anteil am BIP, Ausgaben und Lebenserwartung, Funktionen im EU-Vergleich, Selbstzahleranteil |
| **Daten** | Woher, wie nachnutzen? | jede Quelle mit Zeitraum und Lizenz, Einschränkungen, ein DuckDB-Beispiel |

Jeder Titel, der eine Aussage macht, berechnet sie aus den Daten. So bleibt
er richtig, wenn neue Daten kommen.

## Wie es gemacht ist

```
Rohdaten (Destatis, GBE-Bund, BMG, BAS, GKV-Spitzenverband, KBV, PKV-Verband, bundeshaushalt.de, Länder, OECD, Eurostat)
   │  pipeline/fetch/<quelle>/   Abruf-Skripte und Notizen je Quelle
   ▼
.cache/raw/<quelle>/             Downloads und aufbereitete CSVs
   │  pipeline/build.sh          DuckDB-SQL: säubern, vereinheitlichen, übersetzen
   ▼
data/v1/*.parquet                ein Datenstand (Würfel Ausgabenträger × Leistung × Einrichtung, Zeitreihen, Modelle)
   │  pipeline/demography/       Bayes-Modelle und Simulationen mit credentia
   ▼
dashboards/, geschichte/, hausaerzte/  Seiten als SQL mit Annotationen (::BARCHART, ::TITLE, ::TAB, ::GUIDE_STEP …)
   │  scripts/build-site.sh      anofox-visualization: dashboard --site
   ▼
site/                            statische Site; DuckDB-Wasm rechnet im Browser auf den Parquet-Dateien
```

- **Eine Seite ist eine SQL-Datei.** Jede Abfrage wird zu einem Diagramm. Rolle
  und Darstellung stehen als Annotation an der Spalte, z. B.
  `year ::XAXIS, round(bn, 1) ::BARCHART, '… Mrd. €' ::TITLE`. Schalter
  (`::BUTTONS`, `::DROPDOWN`) setzen Variablen, die die Abfragen lesen.
- **Die Geschichten** (`geschichte/geschichte.sql`, `hausaerzte/hausaerzte.sql`)
  sind Seiten mit `::GUIDE_STEP`-Kapiteln, je ein eigener Blueprint. Sie nutzen
  dieselben Daten und Definitionen wie die Dashboards.
- **Eigene Berechnungen:** Altersprofil und Altersstruktur-Korrektur,
  Treibermodell und Szenarien, Versteilerung, Aufteilung von „Mehr Versorgung“,
  Zerlegung der Pflegeausgaben und die Preisbereinigung. Formeln, Dateien und
  Ergebnisse beschreibt [docs/methoden.md](docs/methoden.md). Die Modelle
  rechnet credentia (Bayes-Modelle, Message Passing; das Repository ist
  privat, `scripts/fetch-credentia.sh` braucht Lesezugriff).
- **Bezugsjahr 2017** für alle bereinigten Sichten (Altersstruktur, Preise,
  Bevölkerung). Es steht in `pipeline/demography/run.sh` (`BASE_YEAR`) und oben
  in `dashboards/flows.sql`, `dashboards/drivers.sql` und
  `geschichte/geschichte.sql`; die Werte müssen gleich bleiben.
- **Zwei Preisbereinigungen:** mit dem Verbraucherpreisindex (Kaufkraft) oder
  mit dem Preisindex der Gesundheitsausgaben von Destatis (Menge an Leistungen).
  Die Gesundheitspreise stiegen langsamer: 1992–2024 +49 % gegenüber +84 %. In
  Gesundheitspreisen ist das Mengenwachstum deshalb größer.
- **Der Ausblick zeigt Szenarien.** Der Achsenabschnitt des Treibermodells
  („mehr Versorgung je Person“, rund 2 % je Jahr 1994–2024) ist ein Rest, kein
  Mechanismus. Er enthält einmalige Sprünge (Pflegereform 2017, Pflegebudget
  2020, Pandemie) und den Teil der Inflation, der nicht durchgereicht wird.
  Deshalb ist er wählbar (0, 1, 2 % je Jahr oder „Trend 1994–2024
  fortgesetzt“). Ein Rückblick-Test (geschätzt bis 2014, simuliert 2015–2024)
  traf nur 4 von 10 Jahren.

```
pipeline/build.sh         .cache/raw -> data/v1 (über data/v1.tmp):
  build_destatis.sql        gar_cube, gar_dims, dis_*, icd_chapters, hospitals, care, staff, macro, cpi, estimates
  build_cpi_monthly.sql     cpi_monthly (Monatsindex, fortgeschrieben mit der Projektion der Bundesregierung)
  build_gkv.sql             gkv_quarterly, gkv_finance, gkv_fonds, gkv_forecast, gkv_keyfigures, gkv_rates, spv_years, pkv_years
  build_care.sql, care_break.sh, build_care_reform.sql   care_*: Pflege-Zerlegung, vorher/nachher, Pflegereform 2016 → 2018
  build_bund.sql            bund_titel
  build_regional.sql        laender_total, laender_payer, laender_gkv
  build_intl.sql            intl_totals, intl_function, intl_financing
  build_gbe.sql             gar_real (preisbereinigte Gesundheitsausgaben, Preisindex)
  build_hausaerzte.sql      ha_*: Honorar, Kostenstruktur, Zahl der Hausärzte, HzV
  build_hausaerzte_story.sql  hag_*: Hausärzte-Geschichte (Arztzeit, Zu- und Abgänge, Bedarf, Szenario 2035 mit Hebeln;
                            zitierte Werte aus pipeline/hausaerzte/*.csv; Karte der Planungsbereiche hag_pb,
                            Alter je Kreis hag_kreis aus pipeline/fetch/kbv/fetch_regional.sh + regional_to_csv.py)
  demography/run.sh         demo_*, sim_*, steep_*: Altersstruktur-Korrektur, Versteilerung, Ausblick (credentia)
  translate.sql             deutsche Kategorienamen (i18n_de.csv)
  meta.sql                  meta.json (Build-Zeit, Abdeckung)
dashboards/*.sql          die 8 Dashboard-Seiten; blueprint.json (Versionen), locked.json (Optionen)
dashboards/theme.json     Erscheinungsbild; dashboards/site.css: Schriften, Kopf, Raster
geschichte/               die Geschichte „Mehr als Alterung“ (11 Kapitel, je eine Bildschirmseite)
hausaerzte/               die Geschichte „Wer wird mein Hausarzt?“ (11 Kapitel, mit Hebeln im Szenario)
scripts/check.sh          dashboard --check --strict auf jeder Seite
scripts/build-site.sh     dashboard --site -> site/ (statisch, unter /gesundheitsausgaben-deutschland/)
scripts/preview.sh        Site und Geschichten bauen und unter http://127.0.0.1:8106/gesundheitsausgaben-deutschland/ zeigen
```

- **Einheiten:** Mio. € in den Dateien (`mio`), Mrd. € auf den Seiten.
- **Der Würfel** (`gar_cube`) enthält jede Ebene jedes Baums. Jede Dimension
  muss auf eine Ebene festgelegt werden (`gar_dims.level`), sonst zählen
  Summen doppelt.
- **GKV-Veränderungsraten** sind je Versicherten, wie das BMG sie
  veröffentlicht; einzelne Quartale sind Differenzen zweier kumulierter
  (vorläufiger) Veröffentlichungen.

## Lokal ausführen

Die Daten sind nicht im Repository; sie werden aus den Quellen abgerufen und
gebaut.

```sh
# Rohdaten: siehe pipeline/fetch/*/NOTES.md (Destatis: pipeline/fetch/destatis/fetch_genesis.py <tabelle> …)
scripts/fetch-tools.sh                 # anofox-visualization (CLI und Web-App) in der festgelegten Version
scripts/fetch-credentia.sh             # credentia für die Modelle (pipeline/demography; privates Repository)
pipeline/build.sh                      # braucht DuckDB (Standard .cache/tools/duckdb-v1.5.6/duckdb, sonst duckdb im PATH)
DUCKDB=.cache/tools/duckdb-v1.5.6/duckdb scripts/check.sh
scripts/preview.sh                     # http://127.0.0.1:8106/gesundheitsausgaben-deutschland/, …/geschichte/, …/hausaerzte/
```

Wer die Sites von Hand baut: zuerst die Dashboards (`scripts/build-site.sh`),
dann die Geschichten (`scripts/build-site.sh --blueprint geschichte --out
site/geschichte --base /gesundheitsausgaben-deutschland/geschichte/`, ebenso mit
`hausaerzte`). Der erste Befehl leert `site/`.

## Veröffentlichen

Die gebaute Site (`site/`, mit den Parquet-Dateien) liegt im Branch `gh-pages`;
GitHub Pages zeigt sie unter `/gesundheitsausgaben-deutschland/`, dem Pfad, für den
`scripts/build-site.sh` baut.

```sh
scripts/build-site.sh && scripts/build-site.sh --blueprint geschichte --out site/geschichte --base /gesundheitsausgaben-deutschland/geschichte/ \
  && scripts/build-site.sh --blueprint hausaerzte --out site/hausaerzte --base /gesundheitsausgaben-deutschland/hausaerzte/
scripts/publish-pages.sh               # site/ als neuer Commit nach gh-pages
```

## Datenquellen

| Quelle | Was | Zeitraum | Lizenz / Nutzung |
|---|---|---|---|
| Destatis GENESIS 23611 | Gesundheitsausgaben, Ausgabenträger × Leistungsart × Einrichtung | 1992–2024 (2025: Projektion aus Pressemitteilung 115/2026, `pipeline/estimates.csv`) | dl-de/by-2-0 |
| Destatis über GBE-Bund, „Gesundheitsausgaben, preisbereinigt“ (erstmals Juli 2026, Pressemitteilung 259/2026; nicht in GENESIS) | Ausgaben in jeweiligen Preisen und preisbereinigt (verkettet, 2020 = 100) nach Ausgabenträger, Leistungsart, Einrichtung → Preisindex | 1992–2024 | © Destatis, Nutzungsbedingungen von GBE-Bund: Weiterverbreitung mit Quellenangabe erlaubt, auch gewerblich; Änderungen kennzeichnen (hier: als Berechnungsgrundlage verwendet, Index umbasiert) |
| Destatis 23631 | Krankheitskosten nach ICD-10, Alter, Geschlecht, Einrichtung | 2015, 2020, 2023, 2024 | dl-de/by-2-0 |
| Destatis 23111, 23121, 22421, 23621, 61111, 12411, 12421, 81000 | Krankenhäuser, Pflege, Personal, Preise (Jahr und Monat), Bevölkerung, BIP | bis 2025 bzw. Oktober 2026 | dl-de/by-2-0 |
| BMWE, Herbstprojektion 2026 (8.10.2026) | Verbraucherpreise 2026 und 2027 (+2,7 %, +3,0 %) | 2026–2027 | Zahlen zitiert |
| BMG KV45 / KJ1 | GKV nach Bereichen, quartalsweise (kumuliert) und endgültig | 2023 Q1 – 2026 1. Hj. | unverändert mit Quellenangabe |
| BAS, Schätzerkreis (14.10.2026) | GKV-Schätzung 2026/2027 | 2025–2027 | Zahlen zitiert, PDFs nicht weitergegeben |
| GKV-Spitzenverband, BMG | Zusatzbeiträge je Kasse, Finanzergebnisse | 2025–2026 | Quellenangabe |
| BMG | Finanzen der Pflegeversicherung | 1995–2025 | unverändert mit Quellenangabe |
| BMG, Geschäftsstatistik der Pflegekassen; SGB XI | Leistungsempfänger der Pflegeversicherung nach Pflegestufe/-grad, Leistungsart und Alter, Überleitungsfälle, Anträge; Leistungsbeträge je Stufe/Grad (§§ 36, 37, 41, 43, 45b, 123 SGB XI) | 1995–2025 (Leistungsart × Stufe/Grad: 2016–2018) | unverändert mit Quellenangabe; Gesetzestext amtlich, gemeinfrei |
| PKV-Verband, Zahlenportal | Leistungen der privaten Krankenversicherung | 2015–2025 | Quellenangabe |
| KBV, Honorarbericht nach § 87c SGB V (Kennzahlen der Abrechnungsgruppen) | GKV-Honorar, Ärzte, Fälle, Auszahlungsquote je Abrechnungsgruppe (Bund) | 2013 Q1 – 2024 Q3 | Verbreitung mit Quellenangabe in der Form der KBV gestattet, Werte unverändert |
| KBV, Bundesarztregister | Hausärzte nach Teilnahmestatus, Alter, Umfang (31.12.) | 2013–2025 | Zitieren mit Quellenangabe (Impressum der KBV) |
| KBV, Versichertenbefragung (Forschungsgruppe Wahlen; Berichtbände über das Internet Archive) und Terminservicestellen (KBV-Gesundheitsdaten) | Hausärzte am Wohnort, Probleme bei der Suche, Wartezeit; vermittelte Termine | 2006–2021; 2016–2025 | einzelne Anteile zitiert mit Quellenangabe, Berichte nicht weitergegeben |
| KBV-Gesundheitsdaten (Bedarfsplanung), BT-Drs. 21/1315 | freie Hausarztzulassungen (Niederlassungsmöglichkeiten bis 110 %) je KV; Versorgungsgrad und festgestellte Unterversorgung je Planungsbereich | 2020–2025 | zitiert mit Quellenangabe, KBV-Dateien und -Geometrie nicht weitergegeben; Bundestagsdrucksache amtliches Werk (§ 5 UrhG) |
| KBV-Gesundheitsdaten (Regionale Verteilung der Ärzte, I.1.1.8) | Hausärzte je Kreis: Anteil über 65, Durchschnittsalter, je 100 000 Einwohner | 2019–2025 | zitiert mit Quellenangabe |
| BBSR, Raumgliederungen (Gebietsstand 31.12.2025) | Einwohner und Kreis je Gemeinde | 2025 | dl-de/by-2-0, „BBSR Bonn 2026“ |
| Bundesärztekammer, Ärztestatistik | Facharztanerkennungen Allgemeinmedizin | 2007–2025 | Zahlen zitiert mit Quellenangabe |
| BAS, GKV-Altersausgabenprofile | Ausgaben für ärztliche Versorgung je Versichertenjahr nach Alter | 2024 | zitiert mit Quellenangabe (Gewichte der Nachfrage) |
| OECD, Physicians by categories | Allgemeinärzte je 1 000 Einwohner und Anteil an allen Ärzten | 2010–2025 | CC BY 4.0 |
| Zi, WIdO, Bertelsmann Stiftung, DHPA, MAGS NRW, KBV (§ 75a-Evaluation, Bürokratie), Koalitionsvertrag 2025, GVSG | Belege zu den Optionen der Hausärzte-Geschichte | 2017–2026 | einzelne Zahlen zitiert (`pipeline/hausaerzte/evidenz.csv`, mit Seite und Abrufdatum) |
| Destatis, Statistischer Bericht Kostenstrukturstatistik im medizinischen Bereich (nicht in GENESIS) | Einnahmen, Aufwendungen, Reinertrag je Praxis nach Fachgebiet | 2015, 2019, 2021–2024 | © Destatis, Verbreitung mit Quellenangabe gestattet |
| bundeshaushalt.de | Einzelplan 15, Sondervermögen Kap. 6093 | 2024–2027 (Entwurf) | amtliche Daten, frei |
| AG GGRdL / Regionaldatenbank | Ausgaben je Land, Ausgabenträger, GKV je Versicherten | 2008–2024 | Wiedergabe mit Quellenangabe |
| BKG, VG2500 | Länder- und Kreisgrenzen für die Karten | – | dl-de/by-2-0 |
| BKG, VG250 (31.12.2025); Geoportal Berlin, ALKIS Bezirke | Gemeinden, zu den hausärztlichen Planungsbereichen zusammengefasst und vereinfacht | 2025 | dl-de/by-2-0 (Geometrie verändert); dl-de/zero-2.0 |
| OECD, Eurostat | internationaler Vergleich | 2000–2025 | CC BY 4.0 bzw. freie Nachnutzung mit Quellenangabe |

Abruf, genaue Befehle, Besonderheiten und Lizenztexte je Quelle stehen in
`pipeline/fetch/<quelle>/NOTES.md`.

**Nicht verwendet:** die DKG-Umfrage zu den Investitionsfördermitteln der
Länder. Die DKG erlaubt keine Veröffentlichung ohne Genehmigung.

## Offen

- [ ] **KV45 Q1–3 2026** (BMG, Anfang Dezember 2026 erwartet): Datei nach `.cache/raw/gkv/kv45/`, gkv-Skripte und `pipeline/build.sh` neu laufen lassen; alle Seiten folgen dem jüngsten Zeitraum.
- [ ] Endgültige Gesundheitsausgaben 2025 von Destatis (Frühjahr 2027) ersetzen die Projektion in `pipeline/estimates.csv`.
- [ ] Abruf durchgängig reproduzierbar machen (ein `pipeline/fetch.sh`); heute laufen die Skripte in `pipeline/fetch/` je Quelle.
- [ ] Destatis: Die anonyme Web-API hinter GENESIS-Online ist nicht dokumentiert; stabil ist ein kostenloses GENESIS-Konto mit Token.
- [ ] DKG um Genehmigung für die Investitionsfördermittel der Länder bitten.
- [ ] CI (Strict-Check und Site-Build auf einem kleinen Demo-Datenstand).
- [ ] Im Renderer: abgeschnittene Beschriftungen oben in Wasserfall-Diagrammen; einige englische Bedienelemente („10 / page“).

-- @title Woher stammen die Daten, und wie nutze ich sie selbst?
-- @nav Daten
-- @order 7
-- @group Gesundheitsausgaben Deutschland
-- @tags Daten, Quellen, Lizenz, DuckDB, Parquet
-- @description Alle Quellen mit Herausgeber, Zeitraum, Lizenz und Einschränkungen, die Dateien dieses Datenstands und wie Sie sie mit DuckDB abfragen.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/meta.json (pipeline/meta.sql).

SELECT 'de-DE'::LOCALE;   -- deutsches Zahlenformat, EUR
SELECT 'Daten: Quellen, Lizenzen und Nutzung'::DASHBOARD_TITLE;

CREATE OR REPLACE TEMP VIEW meta AS FROM read_json(getvariable('anofox_data') || '/meta.json');

SELECT 12::COL;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
SELECT s.topic AS "Thema" ::TABLE, s.source AS "Quelle", s.period AS "Zeitraum", s.licence AS "Lizenz und Nutzung", s.files AS "Dateien",
       'Die Quellen'::TITLE,
       'Jede Zahl auf diesen Seiten stammt aus einer dieser Veröffentlichungen. Zeiträume wie in diesem Datenstand.'::INFO
FROM (VALUES
  (1, 'Gesundheitsausgaben nach Ausgabenträger, Leistungsart und Einrichtung', 'Statistisches Bundesamt (Destatis), Gesundheitsausgabenrechnung, GENESIS-Online 23611-0004', '1992–' || (SELECT gar_last_year FROM meta) || '; Schätzung 2025 (Pressemitteilung 115/2026)', 'Datenlizenz Deutschland – Namensnennung 2.0', 'gar_cube, gar_dims, estimates'),
  (1.5, 'Gesundheitsausgaben preisbereinigt und Preisindex der Gesundheitsausgaben, nach Ausgabenträger, Leistungsart und Einrichtung', 'Destatis, Gesundheitsausgabenrechnung (erstmals Juli 2026, Pressemitteilung 259/26), Tabelle „Gesundheitsausgaben, preisbereinigt“ im Informationssystem der Gesundheitsberichterstattung des Bundes (www.gbe-bund.de; nicht in GENESIS)', '1992–' || (SELECT gar_real_last_year FROM meta) || '; Leistungsart und Einrichtung nur laufende Ausgaben; verkettet, 2020 = 100', '© Destatis; Weiterverbreitung mit Quellenangabe erlaubt, auch gewerblich (Nutzungsbedingungen GBE-Bund); hier als Berechnungsgrundlage verwendet, Index umbasiert', 'gar_real'),
  (2, 'Krankheitskosten nach Diagnose, Alter, Geschlecht und Einrichtung', 'Destatis, Krankheitskostenrechnung, 23631-0001 bis -0005', '2015, 2020, 2023, ' || (SELECT disease_last_year FROM meta), 'dl-de/by-2-0', 'dis_costs, dis_age, dis_age_head, dis_provider, icd_chapters'),
  (3, 'Krankenhäuser, Pflege, Personal, Preise, Bevölkerung, BIP', 'Destatis: 23111, 23121, 22421, 23621, 61111, 12411, 81000', '1991–2025', 'dl-de/by-2-0', 'hospitals, care, staff, cpi, macro'),
  (4, 'Gesetzliche Krankenversicherung (GKV) nach Leistungsbereich, vierteljährlich', 'Bundesministerium für Gesundheit (BMG), KV45 (vorläufig) und KJ1 (endgültig)', '2023 Q1 – ' || (SELECT gkv_last_period FROM meta), 'BMG: unverändert und mit Quellenangabe frei zitierbar', 'gkv_quarterly, gkv_finance, gkv_fonds, ha_hzv (KJ1, § 73b SGB V)'),
  (5, 'GKV-Prognose 2026 und 2027', 'Schätzerkreis, Bundesamt für Soziale Sicherung (BAS), 14.10.2026', '2025–2027', 'BAS: Zahlen mit Quellenangabe zitiert; die Dokumente werden nicht weiterverbreitet', 'gkv_forecast'),
  (6, 'Zusatzbeitragssätze, Finanzreserven', 'GKV-Spitzenverband (Krankenkassenliste), Pressemitteilungen des BMG', '2025–2026', 'mit Quellenangabe', 'gkv_rates, gkv_keyfigures'),
  (7, 'Soziale Pflegeversicherung (SPV)', 'BMG, Finanzentwicklung der sozialen Pflegeversicherung, Leistungsempfänger nach Pflegestufen/-graden, Leistungsarten und Alter, Antragsstatistik; Leistungsbeträge nach SGB XI; GKV-Spitzenverband (Ausblick 2026)', '1995–2025', 'BMG: unverändert und mit Quellenangabe zitierbar', 'spv_years, care_reform*'),
  (8, 'Private Krankenversicherung (PKV)', 'PKV-Verband, PKV-Zahlenportal', '2015–2025', 'mit Quellenangabe', 'pkv_years'),
  (8.1, 'Hausärzte: GKV-Honorar, Ärzte, Behandlungsfälle, Auszahlungsquote je Quartal (Bund, nach Abrechnungsgruppe)', 'Kassenärztliche Bundesvereinigung (KBV), Honorarbericht nach § 87c SGB V, Kennzahlen der Abrechnungsgruppen (Stand September 2026)', (SELECT min(year) || ' 1. Q. – ' || max(year) FROM read_parquet(getvariable('anofox_data') || '/ha_honorar.parquet')) || ' (neuere Quartale noch nicht veröffentlicht)', 'Nachdruck und Verbreitung mit Quellenangabe in der Form der KBV gestattet, Werte unverändert; Jahressummen eigene Berechnung', 'ha_honorar'),
  (8.11, 'Hausärzte: Ärzte, Ärzte nach Teilnahmeumfang und Behandlungsfälle je Quartal nach KV-Region (17 KVs)', 'Kassenärztliche Bundesvereinigung (KBV), Honorarbericht nach § 87c SGB V, Kennzahlen der Abrechnungsgruppen, KV-Spalten (Stand September 2026)', (SELECT min(year) || ' 1. Q. – ' || max(year) FROM read_parquet(getvariable('anofox_data') || '/ha_honorar_kv.parquet')) || ' (neuere Quartale noch nicht veröffentlicht)', 'Nachdruck und Verbreitung mit Quellenangabe in der Form der KBV gestattet, Werte unverändert; Fälle je volle Stelle und Jahresmittel eigene Berechnung', 'ha_honorar_kv'),
  (8.2, 'Hausärzte: Zahl, Alter, Teilnahmestatus und Umfang', 'KBV, Statistische Informationen aus dem Bundesarztregister (Stand 31.12.)', (SELECT min(year) || '–' || max(year) FROM read_parquet(getvariable('anofox_data') || '/ha_aerzte.parquet')), 'KBV: Zitieren mit Quellenangabe erlaubt (Impressum); nur einzelne Zahlen übernommen', 'ha_aerzte'),
  (8.3, 'Kostenstruktur der Arztpraxen (Einnahmen, Aufwendungen, Reinertrag je Praxis)', 'Destatis, Statistischer Bericht Kostenstrukturstatistik im medizinischen Bereich 2022–2024 (nicht in GENESIS)', '2015, 2019, 2021–' || (SELECT max(year) FROM read_parquet(getvariable('anofox_data') || '/ha_kosten.parquet')), '© Destatis; Vervielfältigung und Verbreitung mit Quellenangabe gestattet', 'ha_kosten'),
  (8.4, 'Hausärzte: Versichertenbefragung (Hausärzte am Wohnort, Suche, Wartezeit) und Terminservicestellen', 'KBV, Versichertenbefragung der Forschungsgruppe Wahlen (Berichtbände, über das Internet Archive); KBV-Gesundheitsdaten, Statistik Terminservicestellen', '2006–2021 (Befragung endet 2021); 2016–' || (SELECT max(year) FROM read_parquet(getvariable('anofox_data') || '/hag_survey.parquet')), 'einzelne Anteile und Zahlen zitiert mit Quellenangabe (Impressum der KBV); die Berichte werden nicht weitergegeben', 'hag_survey'),
  (8.5, 'Hausärzte: freie Hausarztzulassungen (Niederlassungsmöglichkeiten bis 110 % Versorgungsgrad) je KV, Mittelbereiche nach Versorgungsgrad', 'Antwort der Bundesregierung, BT-Drs. 21/1315 (KBV-Auswertung); KBV-Gesundheitsdaten, Bedarfsplanung (Zuordnung der Mittelbereiche zu den Ländern: eigene Berechnung)', '2020–' || (SELECT max(year) FROM read_parquet(getvariable('anofox_data') || '/hag_regional.parquet')), 'Drucksache: amtliches Werk (§ 5 UrhG); KBV: zitiert mit Quellenangabe', 'hag_regional, hag_regional_bund'),
  (8.51, 'Hausärzte: Versorgungsgrad und festgestellte (drohende) Unterversorgung je hausärztlichem Planungsbereich (985), freie Zulassungen je Bereich geschätzt', 'KBV-Gesundheitsdaten, Bedarfsplanungsumfrage der KVen (Kartenmodul I.1.2.4); Einwohner: BBSR, Raumgliederungen (Gemeinden); Zuordnung der Gemeinden und Schätzung: eigene Berechnung', '31.12.2025', 'KBV: einzelne Werte zitiert mit Quellenangabe, die KBV-Dateien und -Geometrie werden nicht weitergegeben; BBSR: dl-de/by-2-0 („BBSR Bonn 2026“)', 'hag_pb'),
  (8.52, 'Karte der hausärztlichen Planungsbereiche', 'BKG, Verwaltungsgebiete 1:250 000 (VG250), Gemeinden, Stand 31.12.2025; Berlin: Geoportal Berlin, ALKIS Bezirke; je Planungsbereich zusammengefasst und vereinfacht (600 m, 0,001°)', '31.12.2025', '© BKG (2026) dl-de/by-2-0, Geometrie verändert; Geoportal Berlin dl-de/zero-2.0', 'hag_pb (Spalte wkt)'),
  (8.53, 'Hausärzte je Kreis und KV: Anteil über 65, Durchschnittsalter, je 100 000 Einwohner, Frauen- und Angestelltenanteil', 'KBV-Gesundheitsdaten, Regionale Verteilung der Ärzte (I.1.1.8, Bundesarztregister); Einwohner je Kreis: BBSR', '2019–' || (SELECT max(year) FROM read_parquet(getvariable('anofox_data') || '/hag_kreis.parquet')), 'KBV: zitiert mit Quellenangabe (Impressum); Kreiskarte: © BKG (VG2500) dl-de/by-2-0', 'hag_kreis'),
  (8.6, 'Facharztanerkennungen Allgemeinmedizin', 'Bundesärztekammer, Ärztestatistik, Tabelle 9', (SELECT min(year) || '–' || max(year) FROM read_parquet(getvariable('anofox_data') || '/hag_nachwuchs.parquet') WHERE anerkennungen IS NOT NULL), 'Zahlen zitiert mit Quellenangabe', 'hag_nachwuchs'),
  (8.7, 'Ausgaben für ärztliche Versorgung je Versichertenjahr nach Alter (Gewichte der Nachfrage)', 'Bundesamt für Soziale Sicherung (BAS), GKV-Altersausgabenprofile, Hauptleistungsbereich Ärzte; 5-Jahres-Gruppen eigene Aggregation', (SELECT max(year)::VARCHAR FROM read_parquet(getvariable('anofox_data') || '/hag_agew.parquet')), 'zitiert mit Quellenangabe', 'hag_agew'),
  (8.8, 'Allgemeinärzte je 1 000 Einwohner und Anteil an allen Ärzten', 'OECD Health Statistics, Physicians by categories', '2010–' || (SELECT max(year) FROM read_parquet(getvariable('anofox_data') || '/hag_intl.parquet')), 'CC BY 4.0', 'hag_intl'),
  (8.9, 'Belege zu den Optionen der Hausärzte-Geschichte (Delegation, Bürokratie, Weiterbildung, Landarztquote, HzV, Primärarztsystem, Telemedizin, Entbudgetierung)', 'Zi, WIdO, Bertelsmann Stiftung, DHPA, MAGS NRW, KBV, Koalitionsvertrag 2025, BT-Drs. 20/11853, § 87a SGB V (je Zahl Quelle, Seite und Abrufdatum)', '2017–2026', 'einzelne Zahlen zitiert mit Quellenangabe', 'hag_evidence, hag_options'),
  (13.5, 'Hausärzte-Geschichte: Vollzeitäquivalente, Zu- und Abgänge, Bedarfsindex, Szenario 2035 mit Hebeln', 'eigene Berechnung (pipeline/build_hausaerzte_story.sql; Methode: docs/methoden.md, Abschnitt 10)', '2013–2035', 'abgeleitete Werte; Quellen wie oben', 'hag_fte, hag_flows, hag_backtest, hag_demand, hag_scenario, hag_cohort, hag_levers, hag_params'),
  (9, 'Gesundheitshaushalt des Bundes', 'Bundesministerium der Finanzen, bundeshaushalt.de: Einzelplan 15 und Sondervermögen Infrastruktur (Kap. 6093)', '2024–' || (SELECT budget_last_year FROM meta) || ' (2027 Entwurf)', 'amtliche Daten ohne Urheberrecht; verbindlich sind die Haushaltsdokumente', 'bund_titel'),
  (10, 'Gesundheitsausgaben je Bundesland', 'AG Gesundheitsökonomische Gesamtrechnungen der Länder, Regionaldatenbank Deutschland (881xx)', '2008–' || (SELECT laender_last_year FROM meta), 'Vervielfältigung mit Quellenangabe (© Statistische Ämter des Bundes und der Länder)', 'laender_total, laender_payer, laender_gkv'),
  (10.5, 'Karte der Bundesländer (Vergleich)', 'Bundesamt für Kartographie und Geodäsie (BKG), Verwaltungsgebiete 1:2 500 000 (VG2500), Länder; vereinfacht, in anofox-visualization enthalten', 'Stand 31.12.2025', '© BKG, Datenlizenz Deutschland – Namensnennung 2.0', '– (Kartengrundlage der Software)'),
  (11, 'Internationaler Vergleich', 'OECD Health Statistics (SHA); Eurostat hlth_sha11_hc, hlth_sha11_hf', '2000–' || (SELECT intl_last_year FROM meta), 'OECD: CC BY 4.0; Eurostat: freie Weiterverwendung mit Quellenangabe', 'intl_totals, intl_function, intl_financing'),
  (12, 'Bevölkerung nach Alter, Vorausberechnung', 'Destatis: Bevölkerungsfortschreibung 12411-0005, 16. koordinierte Bevölkerungsvorausberechnung 12421-0002 (Varianten V1–V5)', '1970–2025; 2026–2045', 'dl-de/by-2-0', 'demo_index'),
  (13, 'Demografie-Korrektur und Szenarien bis 2035', 'eigene Berechnung mit credentia 0.15 (Altersprofil und Treibermodell: credentia fit; Simulation: credentia predict; Trend: credentia forecast)', '1992–2024; Simulation bis 2035', 'abgeleitete Werte; Quellen wie oben', 'demo_*, sim_*, steep_profile, care_quote, care_decomp; Methoden: docs/methoden.md im Repository')
) s(n, topic, source, period, licence, files)
ORDER BY s.n;

SELECT 6::COL;
SELECT '- **Zweierlei „Gesundheitsausgaben“.** Die *Gesundheitsausgaben* von Destatis (Geldflüsse, Übersicht) enthalten Investitionen, die *laufenden Gesundheitsausgaben* von OECD und Eurostat (Vergleich) nicht; die Krankheitskosten entsprechen den laufenden Ausgaben von Destatis.
- **2025 und 2026.** Die vollständige Rechnung endet 2024 (Schätzung 2025 von Destatis). Für 2025 und 2026 nutzen die Dashboards die Gesetzliche Krankenversicherung (KV45, vorläufig, kumulierte Quartale), die Prognose des Schätzerkreises und den Bundeshaushalt. Die **KV45-Ergebnisse für das 1. bis 3. Quartal 2026** lagen am 27.11.2026 noch nicht vor (erwartet Anfang Dezember).
- **Wachstumsraten** der GKV-Leistungsbereiche gelten je Versicherten, wie das BMG sie veröffentlicht; bei der Behandlungspflege zeigen sie die Mengenentwicklung.
- **Einzelne Quartale** sind Differenzen zweier kumulierter Veröffentlichungen verschiedenen Datums und enthalten daher Revisionen.
- **Nicht enthalten:** die Investitionsförderung der Länder für Krankenhäuser (DKG-Umfrage: keine Lizenz zur Weiterverbreitung), vierteljährliche Ergebnisse der Pflegeversicherung (nicht veröffentlicht), Kostenarten der Krankenhäuser (nicht in GENESIS).
- **Bezeichnungen** sind unsere Kurzformen; viele Tabellen behalten die amtliche Originalbezeichnung (Spalten `*_de`).'::MARKDOWN,
       'caution: Vor dem Vergleichen lesen'::MARKDOWN_TONE;

SELECT 6::COL;
SELECT 'Die Dashboards lesen einfache Parquet-Dateien. Richten Sie DuckDB auf dieselben Dateien:

```sql
SET VARIABLE root = ''<Datenordner>'';  -- der Ordner data/ dieser Seite
-- wofür die Gesetzliche Krankenversicherung 2024 zahlt (Mrd. €)
SELECT s.name, round(sum(c.mio) / 1000, 1) AS mrd_eur
FROM read_parquet(getvariable(''root'') || ''/gar_cube.parquet'') c
JOIN read_parquet(getvariable(''root'') || ''/gar_dims.parquet'') s
  ON s.dim = ''service'' AND s.code = c.service AND s.level = 2
WHERE c.year = 2024 AND c.payer = ''VSIKRANKGES01'' AND c.provider = ''TOTAL''
GROUP BY ALL ORDER BY mrd_eur DESC;
```

Der Würfel enthält jede Ebene jeder Hierarchie (Ausgabenträger, Leistungsart, Einrichtung): Legen Sie jede Dimension auf eine Ebene fest (`''TOTAL''` oder die Codes einer `level` in `gar_dims`), sonst werden Summen doppelt gezählt.'::MARKDOWN,
       'example: Selbst abfragen'::MARKDOWN_TONE;

SELECT 6::COL;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
SELECT f.name AS "Feld" ::TABLE, f.value AS "Wert", 'Dieser Datenstand'::TITLE
FROM (SELECT 'Erstellt (UTC)' AS name, built_at AS value, 1 AS o FROM meta
      UNION ALL SELECT 'Gesundheitsausgaben, letztes Jahr', gar_last_year::VARCHAR, 2 FROM meta
      UNION ALL SELECT 'Krankheitskosten, letztes Jahr', disease_last_year::VARCHAR, 3 FROM meta
      UNION ALL SELECT 'GKV, letzter Zeitraum', gkv_last_period, 4 FROM meta
      UNION ALL SELECT 'Länder, letztes Jahr', laender_last_year::VARCHAR, 5 FROM meta
      UNION ALL SELECT 'Bundeshaushalt, letztes Jahr', budget_last_year::VARCHAR || ' (Entwurf)', 6 FROM meta
      UNION ALL SELECT 'Dateien', len(files)::VARCHAR || ': ' || array_to_string(files, ', '), 7 FROM meta) f
ORDER BY f.o;

SELECT 6::COL;
SELECT '- **Jedes Diagramm und jede Tabelle:** Fahren Sie mit der Maus darüber und klicken Sie auf **⤓**: Diagramme werden als PNG, Tabellen als CSV heruntergeladen.
- **Ein Link genau auf diese Ansicht:** Jede Auswahl (Jahr, Ausgabenträger, Leistungsbereich) steht in der Adresszeile (`?v.…`); **Share** in der Werkzeugleiste kopiert sie.
- **Zitieren:** *Gesundheitsausgaben Deutschland, Daten: Destatis (dl-de/by-2-0), BMG, BAS, GKV-Spitzenverband, KBV, Bundesärztekammer, PKV-Verband, bundeshaushalt.de, AG GGRdL, BBSR Bonn 2026 (dl-de/by-2-0), OECD (CC BY 4.0), Eurostat; Karten: © BKG (dl-de/by-2-0), Geoportal Berlin (dl-de/zero-2.0); Stand ' || strftime(strptime(built_at, '%Y-%m-%d %H:%M'), '%d.%m.%Y') || '.* Behalten Sie die Quellenangabe jeder Quelle bei, die Sie weiterverwenden.'::MARKDOWN,
       'info: Weiterverwenden, teilen und zitieren'::MARKDOWN_TONE
FROM meta;

SELECT 12::COL;
SELECT 'Daten erstellt am **' || strftime(strptime(built_at, '%Y-%m-%d %H:%M'), '%d.%m.%Y %H:%M') || ' UTC** · letzter GKV-Zeitraum ' || gkv_last_period || ' · Quellen siehe oben'::MARKDOWN, 'plain'::MARKDOWN_STYLE
FROM meta;

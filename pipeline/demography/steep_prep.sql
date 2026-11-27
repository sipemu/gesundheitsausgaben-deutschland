-- Demografie, Schritt 6a: die Daten für das Altersprofil mit altersspezifischem Trend.
-- In:  <work>/profile.csv     year, age, cost_per_head, log_c (prepare.sql)
-- Out: <work>/profile_t.csv   year, age, t, log_c: t = Jahr - 2024 (Jahre), für credentia fit
--      <work>/steep_pred.csv  year (leer: kein Jahreseffekt), age, t (0 und 1), log_c (leer):
--                             je Altersgruppe die Zeilen, deren Differenz je Draw die Steigung ist

COPY (
SELECT year, age, year - 2024 AS t, log_c FROM read_csv(getvariable('work') || '/profile.csv')
ORDER BY year, age
) TO (getvariable('work') || '/profile_t.csv') (HEADER);

COPY (
SELECT NULL::VARCHAR AS year, a.age, t.t, NULL::DOUBLE AS log_c
FROM (SELECT DISTINCT age FROM read_csv(getvariable('work') || '/profile.csv')) a, (VALUES (0), (1)) t(t)
ORDER BY a.age, t.t
) TO (getvariable('work') || '/steep_pred.csv') (HEADER);

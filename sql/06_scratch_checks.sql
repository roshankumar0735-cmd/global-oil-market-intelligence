use oil_market_intelligence;

-- validate import side

SELECT c.Country_Name, f.Import_Value_USD
FROM Fact_Trade f
JOIN Dim_Country c ON c.Country_ISO = f.Country_ISO
WHERE f.Year = 2023 AND f.Import_Value_USD IS NOT NULL
ORDER BY f.Import_Value_USD DESC
LIMIT 10;

-- Validate 2015 and 2019 in MySQL

-- Query A: cards for both years
SELECT Year,
  ROUND(SUM(Export_Value_USD) / 1e9, 2) AS Exports_bn,
  ROUND(SUM(Import_Value_USD) / 1e9, 2) AS Imports_bn,
  COUNT(DISTINCT CASE WHEN Export_Value_USD IS NOT NULL THEN Country_ISO END) AS Exporters,
  COUNT(DISTINCT CASE WHEN Import_Value_USD IS NOT NULL THEN Country_ISO END) AS Importers
FROM Fact_Trade
WHERE Year IN (2015, 2019)
GROUP BY Year
ORDER BY Year;

-- Query B: 2015 top 10 exporters
SELECT c.Country_Name, ROUND(f.Export_Value_USD / 1e9, 1) AS Exports_bn
FROM Fact_Trade f
JOIN Dim_Country c ON c.Country_ISO = f.Country_ISO
WHERE f.Year = 2015 AND f.Export_Value_USD IS NOT NULL
ORDER BY f.Export_Value_USD DESC
LIMIT 10;

-- Query C: 2019 top 10 importers
SELECT c.Country_Name, ROUND(f.Import_Value_USD / 1e9, 1) AS Imports_bn
FROM Fact_Trade f
JOIN Dim_Country c ON c.Country_ISO = f.Country_ISO
WHERE f.Year = 2019 AND f.Import_Value_USD IS NOT NULL
ORDER BY f.Import_Value_USD DESC
LIMIT 10;

-- globle trends overtime

SELECT Year,
  ROUND(SUM(Export_Value_USD) / 1e9, 2) AS Exports_bn,
  ROUND(SUM(Import_Value_USD) / 1e9, 2) AS Imports_bn
FROM Fact_Trade
GROUP BY Year
ORDER BY Year;

-- Business question: how many countries have a value in each year? This shows whether the chart above compares like with like.
SELECT Year,
  COUNT(DISTINCT CASE WHEN Export_Value_USD IS NOT NULL THEN Country_ISO END) AS Exporters,
  COUNT(DISTINCT CASE WHEN Import_Value_USD IS NOT NULL THEN Country_ISO END) AS Importers
FROM Fact_Trade
GROUP BY Year
ORDER BY Year;

-- to see how much the changing country set matters. Compare 2015 with 2023 using only countries that have an export value in both years:

SELECT
  COUNT(*) AS Countries_In_Both,
  ROUND(SUM(a.Export_Value_USD) / 1e9, 2) AS Exports_2015_bn,
  ROUND(SUM(b.Export_Value_USD) / 1e9, 2) AS Exports_2023_bn
FROM Fact_Trade a
JOIN Fact_Trade b
  ON a.Country_ISO = b.Country_ISO
WHERE a.Year = 2015 AND b.Year = 2023
  AND a.Export_Value_USD IS NOT NULL
  AND b.Export_Value_USD IS NOT NULL;
  
  -- Business question: how did crude production move over time, and how did it sit alongside Brent and WTI prices?
  SELECT Year,
  COUNT(*) AS Row_Count,
  ROUND(SUM(Crude_Oil_Production_Mb_d), 0) AS Total_kbd,
  ROUND(SUM(CASE WHEN Country_ISO IS NULL THEN Crude_Oil_Production_Mb_d END), 0) AS Historical_kbd
FROM Fact_Production
WHERE Year IN (1989, 1990, 1991, 1992, 1993, 2023)
GROUP BY Year
ORDER BY Year;


SELECT Year, Country, Country_ISO, Crude_Oil_Production_Mb_d
FROM Fact_Production
WHERE Year IN (1991, 1992)
  AND (Country_ISO IS NULL OR Country_ISO IN ('RUS', 'KAZ', 'AZE', 'TKM', 'UZB'))
ORDER BY Year, Country;


SELECT YEAR(Date) AS Yr,
  ROUND(AVG(Brent_Price_USD_Per_Barrel), 2) AS Brent_avg,
  ROUND(AVG(WTI_Price_USD_Per_Barrel), 2) AS WTI_avg
FROM Fact_Oil_Prices
WHERE YEAR(Date) BETWEEN 1990 AND 2025
GROUP BY YEAR(Date)
ORDER BY Yr;

SELECT ROUND(SUM(Crude_Oil_Production_Mb_d) / 1000, 2) AS World_Mb_d_2025
FROM Fact_Production
WHERE Year = 2025;

-- Business question: for one selected country, how did its oil exports, imports, production and economy move from 1990 to 2025?

SELECT Country_ISO, Year,
  ROUND(Export_Value_USD / 1e9, 2) AS Exports_bn,
  ROUND(Import_Value_USD / 1e9, 2) AS Imports_bn
FROM Fact_Trade
WHERE (Country_ISO = 'SAU' AND Year IN (1990, 2008, 2023))
   OR (Country_ISO = 'IND' AND Year IN (2015, 2023))
ORDER BY Country_ISO, Year;

-- A tiny dark dot sits at about $0bn near 1995 on the Saudi Arabia chart. That would be a single small Saudi import value

SELECT Country_ISO, Year, Export_Value_USD, Import_Value_USD
FROM Fact_Trade
WHERE (Country_ISO = 'IND' AND Year BETWEEN 2012 AND 2019)
   OR (Country_ISO = 'SAU' AND Year BETWEEN 1990 AND 1996)
ORDER BY Country_ISO, Year;

-- crude oil production by year( thousand barrels per day)

SELECT Country_ISO, Year, COUNT(*) AS n
FROM Fact_Production
WHERE Country_ISO IS NOT NULL
GROUP BY Country_ISO, Year
HAVING COUNT(*) > 1;

SELECT Country_ISO, Year, ROUND(Crude_Oil_Production_Mb_d, 0) AS kbd
FROM Fact_Production
WHERE (Country_ISO = 'SAU' AND Year IN (1990, 2023))
   OR (Country_ISO = 'IND' AND Year IN (1990, 2023))
ORDER BY Country_ISO, Year;

SELECT ROUND(SUM(Crude_Oil_Production_Mb_d), 0) AS kbd_1973_1989
FROM Fact_Production
WHERE Country_ISO = 'SAU' AND Year < 1990;

-- check on brent/wti for blank and 2026

SELECT MIN(Date) AS first_date, MAX(Date) AS last_date, COUNT(*) AS n,
  ROUND(AVG(Brent_Price_USD_Per_Barrel), 2) AS brent_avg,
  ROUND(AVG(WTI_Price_USD_Per_Barrel), 2) AS wti_avg
FROM Fact_Oil_Prices
WHERE Date > '2025-12-31';

-- gdp per capita by year checks 
SELECT Country_ISO, Year, ROUND(GDP_Per_Capita_USD, 0) AS gdp_pc
FROM Fact_Economic_Indicators
WHERE (Country_ISO = 'SAU' AND Year IN (1990, 2023, 2024))
   OR (Country_ISO = 'IND' AND Year IN (1990, 2023, 2024))
ORDER BY Country_ISO, Year;

-- check populations country wise

SELECT Country_ISO, Year, Population
FROM Fact_Economic_Indicators
WHERE (Country_ISO = 'SAU' AND Year IN (1990, 2023, 2024))
   OR (Country_ISO = 'IND' AND Year IN (1990, 2023, 2024))
ORDER BY Country_ISO, Year;

-- check opec country membership

SELECT Country, Country_ISO, Start_Year, End_Year, Is_Current_Member
FROM Dim_OPEC_Members
ORDER BY Country, Start_Year;


SELECT p.Year,
  ROUND(SUM(CASE WHEN m.Country_ISO IS NOT NULL THEN p.Crude_Oil_Production_Mb_d END) / 1000, 2) AS OPEC_mbd,
  ROUND(SUM(p.Crude_Oil_Production_Mb_d) / 1000, 2) AS World_mbd
FROM Fact_Production p
LEFT JOIN Dim_OPEC_Members m
  ON m.Country_ISO = p.Country_ISO
 AND p.Year BETWEEN m.Start_Year AND m.End_Year
WHERE p.Year BETWEEN 1990 AND 2025
GROUP BY p.Year
ORDER BY p.Year;

-- Count check first
SELECT COUNT(DISTINCT Country_ISO) AS n FROM Dim_OPEC_Members WHERE End_Year = 2025;

-- then year by year values

SELECT p.Year,
  ROUND(100 * SUM(CASE WHEN p.Country_ISO IN
        (SELECT Country_ISO FROM Dim_OPEC_Members WHERE End_Year = 2025)
        THEN p.Crude_Oil_Production_Mb_d END)
      / SUM(p.Crude_Oil_Production_Mb_d), 1) AS Fixed12_share_pct
FROM Fact_Production p
WHERE p.Year BETWEEN 1990 AND 2025
GROUP BY p.Year
ORDER BY p.Year;

-- Purpose: reproduce the Power BI "export value as % of GDP" top 10 for 2023 in SQL.
-- It joins trade and GDP on their shared grain (Country_ISO, Year), keeps only countries
-- where both values exist, and tests both the join and the "both must exist" rule.
SELECT c.Country_Name,
       ROUND(100 * t.Export_Value_USD / e.GDP_USD, 1) AS export_pct_of_gdp
FROM Fact_Trade t
JOIN Fact_Economic_Indicators e
  ON e.Country_ISO = t.Country_ISO AND e.Year = t.Year
JOIN Dim_Country c
  ON c.Country_ISO = t.Country_ISO
WHERE t.Year = 2023;

-- Purpose: for each of the 26 events, show the weekday and the Brent price on that exact
-- date. A NULL price means no trading that day (weekend or holiday), so the Power BI
-- measure must use the last trading day before the event. Expected: 7 weekend rows,
-- plus any holiday rows with NULL.
SELECT e.Event_ID, e.Date, DAYNAME(e.Date) AS weekday, e.Event,
       p.Brent_Price_USD_Per_Barrel AS brent_on_date
FROM Dim_Geopolitical_Events e
LEFT JOIN Fact_Oil_Prices p ON p.Date = e.Date
ORDER BY e.Date;

-- Purpose: reproduce the two Power BI price columns in SQL for all 26 events:
-- (1) Brent on the last priced day on or before the event date, and
-- (2) Brent on the last priced day on or before event date + 30 days.
-- Weekend/holiday events resolve to the earlier trading day. Expected: 26 rows.
SELECT e.Event_ID, e.Date AS event_date,
       b.Date AS before_date, b.Brent_Price_USD_Per_Barrel AS brent_before,
       a.Date AS after_date,  a.Brent_Price_USD_Per_Barrel AS brent_after_30d
FROM Dim_Geopolitical_Events e
JOIN Fact_Oil_Prices b
  ON b.Date = (SELECT MAX(Date) FROM Fact_Oil_Prices
               WHERE Date <= e.Date AND Brent_Price_USD_Per_Barrel IS NOT NULL)
JOIN Fact_Oil_Prices a
  ON a.Date = (SELECT MAX(Date) FROM Fact_Oil_Prices
               WHERE Date <= DATE_ADD(e.Date, INTERVAL 30 DAY)
                 AND Brent_Price_USD_Per_Barrel IS NOT NULL)
ORDER BY e.Event_ID;

-- Purpose: confirm world crude production for 2008 and 2020 (expected from Power BI: 74.55 and 75.82 million b/d).
SELECT Year, ROUND(SUM(Crude_Oil_Production_Mb_d) / 1000, 2) AS world_production_million_bd
FROM Fact_Production
WHERE Year IN (2008, 2020)
GROUP BY Year;

-- Purpose: confirm 2023 average Brent and WTI prices (expected from Power BI: 82.49 and 77.55 USD per barrel).
SELECT YEAR(Date) AS yr,
       ROUND(AVG(Brent_Price_USD_Per_Barrel), 2) AS avg_brent,
       ROUND(AVG(WTI_Price_USD_Per_Barrel), 2) AS avg_wti
FROM Fact_Oil_Prices
WHERE YEAR(Date) = 2023
GROUP BY YEAR(Date);

-- Purpose: confirm Saudi Arabia export value for 2024 in USD bn (Power BI tooltip showed 179.49).
SELECT Year, ROUND(Export_Value_USD / 1e9, 2) AS exports_bn
FROM Fact_Trade
WHERE Country_ISO = 'SAU' AND Year = 2024;

-- Purpose: check Guyana's export value, GDP and the resulting % of GDP for 2022-2024 (Power BI shows >120% for 2022, 73.7% for 2024).
SELECT t.Year,
       ROUND(t.Export_Value_USD / 1e9, 2) AS exports_bn,
       ROUND(e.GDP_USD / 1e9, 2) AS gdp_bn,
       ROUND(100 * t.Export_Value_USD / e.GDP_USD, 1) AS export_pct_of_gdp,
       t.Export_Weight_Flag
FROM Fact_Trade t
JOIN Fact_Economic_Indicators e
  ON e.Country_ISO = t.Country_ISO AND e.Year = t.Year
WHERE t.Country_ISO = 'GUY' AND t.Year BETWEEN 2020 AND 2024
ORDER BY t.Year;

-- Purpose: Phase 12 re-validation of trade totals and reporting-country counts for 2015, 2019 and 2023.
SELECT Year,
       ROUND(SUM(Export_Value_USD) / 1e9, 2) AS exports_bn,
       ROUND(SUM(Import_Value_USD) / 1e9, 2) AS imports_bn,
       COUNT(DISTINCT CASE WHEN Export_Value_USD IS NOT NULL THEN Country_ISO END) AS exporters,
       COUNT(DISTINCT CASE WHEN Import_Value_USD IS NOT NULL THEN Country_ISO END) AS importers
FROM Fact_Trade
WHERE Year IN (2015, 2019, 2023)
GROUP BY Year
ORDER BY Year;

-- Purpose: Phase 12 re-validation of global trade totals and reporting-country counts for the years shown on the Global Trade Over Time page.
SELECT Year,
       ROUND(SUM(Export_Value_USD) / 1e9, 2) AS exports_bn,
       ROUND(SUM(Import_Value_USD) / 1e9, 2) AS imports_bn,
       COUNT(DISTINCT CASE WHEN Export_Value_USD IS NOT NULL THEN Country_ISO END) AS exporters,
       COUNT(DISTINCT CASE WHEN Import_Value_USD IS NOT NULL THEN Country_ISO END) AS importers
FROM Fact_Trade
WHERE Year IN (1990, 2007, 2008, 2015, 2020, 2023, 2025)
GROUP BY Year
ORDER BY Year;

-- Purpose: Phase 12 re-validation of world crude production (million b/d) for the years checked on the Production and Prices page.
SELECT Year, ROUND(SUM(Crude_Oil_Production_Mb_d) / 1000, 2) AS world_production_million_bd
FROM Fact_Production
WHERE Year IN (1990, 1992, 2008, 2020, 2023, 2025)
GROUP BY Year
ORDER BY Year;

-- Purpose: Phase 12 re-validation of annual average Brent and WTI prices for the years checked on the Production and Prices page.
SELECT YEAR(Date) AS yr,
       ROUND(AVG(Brent_Price_USD_Per_Barrel), 2) AS avg_brent,
       ROUND(AVG(WTI_Price_USD_Per_Barrel), 2) AS avg_wti
FROM Fact_Oil_Prices
WHERE YEAR(Date) IN (1990, 2008, 2020, 2023, 2025)
GROUP BY YEAR(Date)
ORDER BY yr;

-- Purpose: Phase 12 re-validation of Saudi Arabia and India trade values (USD bn) for the years checked on Country Analysis.
SELECT Country_ISO, Year,
       ROUND(Export_Value_USD / 1e9, 2) AS exports_bn,
       ROUND(Import_Value_USD / 1e9, 2) AS imports_bn
FROM Fact_Trade
WHERE (Country_ISO = 'SAU' AND Year IN (2008, 2023, 2024))
   OR (Country_ISO = 'IND' AND Year IN (2015, 2023))
ORDER BY Country_ISO, Year;

-- Purpose: Phase 12 re-validation of Saudi Arabia and India crude production (thousand b/d) for the years checked on Country Analysis.
SELECT Country_ISO, Year, Crude_Oil_Production_Mb_d AS production_thousand_bd
FROM Fact_Production
WHERE Country_ISO IN ('SAU', 'IND') AND Year IN (1990, 2023)
ORDER BY Country_ISO, Year;

-- Purpose: Phase 12 re-validation of Saudi Arabia and India GDP per capita and population for the years checked on Country Analysis.
SELECT Country_ISO, Year, GDP_Per_Capita_USD, Population
FROM Fact_Economic_Indicators
WHERE Country_ISO IN ('SAU', 'IND') AND Year IN (1990, 2023, 2024)
ORDER BY Country_ISO, Year;

-- Purpose: Phase 12 re-validation of world production, OPEC-member production and OPEC share (membership by year) for the years checked on the OPEC page.
SELECT p.Year,
       ROUND(SUM(p.Crude_Oil_Production_Mb_d) / 1000, 2) AS world_million_bd,
       ROUND(SUM(CASE WHEN m.Country_ISO IS NOT NULL THEN p.Crude_Oil_Production_Mb_d END) / 1000, 2) AS opec_million_bd,
       ROUND(100 * SUM(CASE WHEN m.Country_ISO IS NOT NULL THEN p.Crude_Oil_Production_Mb_d END)
             / SUM(p.Crude_Oil_Production_Mb_d), 1) AS opec_share_pct
FROM Fact_Production p
LEFT JOIN Dim_OPEC_Members m
  ON m.Country_ISO = p.Country_ISO AND p.Year BETWEEN m.Start_Year AND m.End_Year
WHERE p.Year IN (1990, 2008, 2016, 2018, 2019, 2023, 2025)
GROUP BY p.Year
ORDER BY p.Year;

-- Purpose: Phase 12 re-validation of the fixed 12-member share (countries with End_Year = 2025, applied to every year) for the years checked on the OPEC page.
SELECT Year,
       ROUND(100 * SUM(CASE WHEN Country_ISO IN (SELECT Country_ISO FROM Dim_OPEC_Members WHERE End_Year = 2025)
                            THEN Crude_Oil_Production_Mb_d END)
             / SUM(Crude_Oil_Production_Mb_d), 1) AS fixed12_share_pct
FROM Fact_Production
WHERE Year IN (1990, 2008, 2016, 2023, 2024, 2025)
GROUP BY Year
ORDER BY Year;

-- Purpose: Phase 12 re-validation of the Top 10 countries by oil export value as % of GDP for 2022, 2023 and 2024 (Economic Context page).
WITH ratio AS (
    SELECT t.Year,
           d.Country_Name,
           ROUND(100 * t.Export_Value_USD / e.GDP_USD, 1) AS pct,
           ROW_NUMBER() OVER (PARTITION BY t.Year ORDER BY t.Export_Value_USD / e.GDP_USD DESC) AS rnk
    FROM Fact_Trade t
    JOIN Fact_Economic_Indicators e ON e.Country_ISO = t.Country_ISO AND e.Year = t.Year
    JOIN Dim_Country d ON d.Country_ISO = t.Country_ISO
    WHERE t.Year IN (2022, 2023, 2024)
      AND t.Export_Value_USD IS NOT NULL
      AND e.GDP_USD > 0
)
SELECT Year, rnk, Country_Name, pct
FROM ratio
WHERE rnk <= 10
ORDER BY Year, rnk;

-- Purpose: Phase 12 re-validation of Brent on or before each event date, 30 days later, and the change (the three Brent columns on the Geopolitical Events table).
WITH ev AS (
    SELECT e.Event_ID, e.Date, e.Event,
           (SELECT p.Brent_Price_USD_Per_Barrel
            FROM Fact_Oil_Prices p
            WHERE p.Date = (SELECT MAX(Date) FROM Fact_Oil_Prices
                            WHERE Date <= e.Date AND Brent_Price_USD_Per_Barrel IS NOT NULL)) AS brent_on_or_before,
           (SELECT p.Brent_Price_USD_Per_Barrel
            FROM Fact_Oil_Prices p
            WHERE p.Date = (SELECT MAX(Date) FROM Fact_Oil_Prices
                            WHERE Date <= DATE_ADD(e.Date, INTERVAL 30 DAY) AND Brent_Price_USD_Per_Barrel IS NOT NULL)) AS brent_30_days_later
    FROM Dim_Geopolitical_Events e
)
SELECT Event_ID, Date, Event, brent_on_or_before, brent_30_days_later,
       ROUND(brent_30_days_later - brent_on_or_before, 2) AS change_usd
FROM ev
ORDER BY Date;

-- Purpose: Phase 12 re-validation of daily Brent prices on three dates checked on the Geopolitical Events line chart.
SELECT Date, Brent_Price_USD_Per_Barrel
FROM Fact_Oil_Prices
WHERE Date IN ('2020-03-11', '2008-09-15', '2022-02-24')
ORDER BY Date;
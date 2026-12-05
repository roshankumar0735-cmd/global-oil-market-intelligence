-- 03_validation_queries.sql
-- Read-only validation checks for oil_market_intelligence. Safe to run at any time.
-- Run after any rebuild or reload. Every check states its expected result.

USE oil_market_intelligence;

-- ===== A. Row counts (expected: 233 / 4434 / 6646 / 14075 / 9520 / 19 / 26 / 36) =====
SELECT 'Dim_Country' AS table_name, COUNT(*) AS row_count FROM Dim_Country
UNION ALL SELECT 'Fact_Trade', COUNT(*) FROM Fact_Trade
UNION ALL SELECT 'Fact_Production', COUNT(*) FROM Fact_Production
UNION ALL SELECT 'Fact_Economic_Indicators', COUNT(*) FROM Fact_Economic_Indicators
UNION ALL SELECT 'Fact_Oil_Prices', COUNT(*) FROM Fact_Oil_Prices
UNION ALL SELECT 'Dim_OPEC_Members', COUNT(*) FROM Dim_OPEC_Members
UNION ALL SELECT 'Dim_Geopolitical_Events', COUNT(*) FROM Dim_Geopolitical_Events
UNION ALL SELECT 'Dim_Year', COUNT(*) FROM Dim_Year;


-- ===== B. Grain / duplicate keys (expected: duplicate_groups = 0 on every row) =====
SELECT 'Fact_Trade (Country_ISO, Year)' AS check_name, COUNT(*) AS duplicate_groups
FROM (SELECT 1 FROM Fact_Trade GROUP BY Country_ISO, Year HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Fact_Economic_Indicators (Country_ISO, Year)', COUNT(*)
FROM (SELECT 1 FROM Fact_Economic_Indicators GROUP BY Country_ISO, Year HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Fact_Production (Country, Year)', COUNT(*)
FROM (SELECT 1 FROM Fact_Production GROUP BY Country, Year HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Fact_Production ISO-coded rows (Country_ISO, Year)', COUNT(*)
FROM (SELECT 1 FROM Fact_Production WHERE Country_ISO IS NOT NULL
      GROUP BY Country_ISO, Year HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Fact_Oil_Prices (Date)', COUNT(*)
FROM (SELECT 1 FROM Fact_Oil_Prices GROUP BY Date HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Dim_OPEC_Members (Country, Start_Year)', COUNT(*)
FROM (SELECT 1 FROM Dim_OPEC_Members GROUP BY Country, Start_Year HAVING COUNT(*) > 1) x
UNION ALL
SELECT 'Dim_Geopolitical_Events (Event_ID)', COUNT(*)
FROM (SELECT 1 FROM Dim_Geopolitical_Events GROUP BY Event_ID HAVING COUNT(*) > 1) x;


-- ===== C. Orphans: ISO codes with no match in Dim_Country (expected: orphans = 0 on every row) =====
-- Rows with a NULL ISO are skipped on purpose: Fact_Production has 6 historical entities
-- with no ISO by design (Option B), and they must not be counted as errors.
SELECT 'Fact_Trade' AS check_name, COUNT(*) AS orphans
FROM Fact_Trade f LEFT JOIN Dim_Country d ON f.Country_ISO = d.Country_ISO
WHERE d.Country_ISO IS NULL
UNION ALL
SELECT 'Fact_Economic_Indicators', COUNT(*)
FROM Fact_Economic_Indicators f LEFT JOIN Dim_Country d ON f.Country_ISO = d.Country_ISO
WHERE d.Country_ISO IS NULL
UNION ALL
SELECT 'Fact_Production (ISO-coded rows)', COUNT(*)
FROM Fact_Production p LEFT JOIN Dim_Country d ON p.Country_ISO = d.Country_ISO
WHERE p.Country_ISO IS NOT NULL AND d.Country_ISO IS NULL
UNION ALL
SELECT 'Dim_OPEC_Members', COUNT(*)
FROM Dim_OPEC_Members o LEFT JOIN Dim_Country d ON o.Country_ISO = d.Country_ISO
WHERE o.Country_ISO IS NOT NULL AND d.Country_ISO IS NULL
UNION ALL
SELECT 'Dim_Geopolitical_Events', COUNT(*)
FROM Dim_Geopolitical_Events e LEFT JOIN Dim_Country d ON e.Country_ISO = d.Country_ISO
WHERE e.Country_ISO IS NOT NULL AND d.Country_ISO IS NULL;


-- ===== D. Coverage =====
-- D1: year range per fact table
-- expected: Fact_Trade 1990-2025 / Fact_Production 1973-2025 / Fact_Economic_Indicators 1960-2024
-- (pre-1990 rows are kept on purpose; the 1990-2025 window is applied in Power BI)
SELECT 'Fact_Trade' AS table_name, MIN(Year) AS min_year, MAX(Year) AS max_year FROM Fact_Trade
UNION ALL SELECT 'Fact_Production', MIN(Year), MAX(Year) FROM Fact_Production
UNION ALL SELECT 'Fact_Economic_Indicators', MIN(Year), MAX(Year) FROM Fact_Economic_Indicators;

-- D2: price date range (expected: 1990-01-02 to 2026-06-29; rows after 2025 are filtered in Power BI)
SELECT MIN(Date) AS first_date, MAX(Date) AS last_date FROM Fact_Oil_Prices;


-- ===== E. Data-quality regression checks =====

-- E1: no negative values (expected: 0 and 0)
-- WTI has one real negative price (2020-04-20), so prices are not included here
SELECT 'Fact_Trade' AS table_name,
       SUM(Export_Value_USD < 0 OR Import_Value_USD < 0
           OR Export_Net_Weight_KG < 0 OR Import_Net_Weight_KG < 0) AS negative_rows
FROM Fact_Trade
UNION ALL
SELECT 'Fact_Production', SUM(Crude_Oil_Production_Mb_d < 0) FROM Fact_Production;

-- E2: no zero weight next to a positive value (expected: 0, 0)
SELECT SUM(Export_Net_Weight_KG = 0 AND Export_Value_USD > 0) AS Export_Zero_Weight_With_Value,
       SUM(Import_Net_Weight_KG = 0 AND Import_Value_USD > 0) AS Import_Zero_Weight_With_Value
FROM Fact_Trade;

-- E3: no hidden \r in Dim_Country.Entity_Type (expected: Current Country 15 / 217 rows; Territory 9 / 16 rows)
SELECT Entity_Type, LENGTH(Entity_Type) AS Len, COUNT(*) AS Rows_Count
FROM Dim_Country GROUP BY Entity_Type, LENGTH(Entity_Type);

-- E4: no empty-text Region / Income_Group (expected: 0, 0); missing values must be NULL
SELECT SUM(Region = '') AS Blank_Region, SUM(Income_Group = '') AS Blank_Income_Group
FROM Dim_Country;

-- E5: weight flag counts and label lengths
-- expected: Export Plausible 2273 / Implausible 385 / Not reported 1776
--           Import Plausible 2967 / Implausible 689 / Not reported 778; lengths 9 / 11 / 12
SELECT 'Export' AS Flow, Export_Weight_Flag AS Flag, LENGTH(Export_Weight_Flag) AS Len, COUNT(*) AS Row_Count
FROM Fact_Trade GROUP BY Export_Weight_Flag, LENGTH(Export_Weight_Flag)
UNION ALL
SELECT 'Import', Import_Weight_Flag, LENGTH(Import_Weight_Flag), COUNT(*)
FROM Fact_Trade GROUP BY Import_Weight_Flag, LENGTH(Import_Weight_Flag);

-- E6: flag agrees with weight: "Not reported" exactly when weight is NULL (expected: 0, 0, 0, 0)
SELECT SUM(Export_Weight_Flag = 'Not reported' AND Export_Net_Weight_KG IS NOT NULL) AS Export_Flagged_But_Has_Weight,
       SUM(Export_Weight_Flag <> 'Not reported' AND Export_Net_Weight_KG IS NULL)    AS Export_Has_Flag_But_No_Weight,
       SUM(Import_Weight_Flag = 'Not reported' AND Import_Net_Weight_KG IS NOT NULL) AS Import_Flagged_But_Has_Weight,
       SUM(Import_Weight_Flag <> 'Not reported' AND Import_Net_Weight_KG IS NULL)    AS Import_Has_Flag_But_No_Weight
FROM Fact_Trade;

-- E7: OPEC current-member flag loaded correctly (expected: 12 current / 7 former)
SELECT SUM(Is_Current_Member = 1) AS Current_Members, SUM(Is_Current_Member = 0) AS Former_Members
FROM Dim_OPEC_Members;
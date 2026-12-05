-- 05_data_quality_fixes_log.sql
-- HISTORICAL LOG of one-time fixes applied to the live database. NOT part of a rebuild.
-- Each fix is already built into build_fact_trade.py, 01_create_tables.sql or 02_load_data.sql.
-- Do NOT run this file top to bottom: it contains TRUNCATE / UPDATE / ALTER statements.

USE oil_market_intelligence;

-- Check 1: zero weight with positive value

SELECT
  SUM(CASE WHEN Export_Net_Weight_KG = 0 AND Export_Value_USD > 0 THEN 1 ELSE 0 END) AS Export_Zero_Weight_With_Value,
  SUM(CASE WHEN Export_Net_Weight_KG IS NOT NULL THEN 1 ELSE 0 END) AS Export_Weight_Rows,
  SUM(CASE WHEN Import_Net_Weight_KG = 0 AND Import_Value_USD > 0 THEN 1 ELSE 0 END) AS Import_Zero_Weight_With_Value,
  SUM(CASE WHEN Import_Net_Weight_KG IS NOT NULL THEN 1 ELSE 0 END) AS Import_Weight_Rows
FROM Fact_Trade;

-- Check 2: stray \r in Entity_Type

SELECT Entity_Type, LENGTH(Entity_Type) AS Len, COUNT(*) AS Rows_Count
FROM Dim_Country
GROUP BY Entity_Type, LENGTH(Entity_Type);

-- Step 1: fix and verify Entity_Type

UPDATE Dim_Country
SET Entity_Type = REPLACE(Entity_Type, '\r', '')
WHERE Country_ISO <> '';

SELECT Entity_Type, LENGTH(Entity_Type) AS Len, COUNT(*) AS Rows_Count
FROM Dim_Country
GROUP BY Entity_Type, LENGTH(Entity_Type);

-- Step 2: diagnostic for the zero weights

SELECT
  CASE
    WHEN Export_Value_USD < 1000 THEN '1) under $1K'
    WHEN Export_Value_USD < 1000000 THEN '2) $1K to $1M'
    ELSE '3) $1M or more'
  END AS Value_Bucket,
  COUNT(*) AS Zero_Weight_Export_Rows
FROM Fact_Trade
WHERE Export_Net_Weight_KG = 0 AND Export_Value_USD > 0
GROUP BY Value_Bucket
ORDER BY Value_Bucket;

-- Next action: run the UPDATE on its own

UPDATE Dim_Country
SET Entity_Type = REPLACE(Entity_Type, '\r', '')
WHERE Country_ISO <> '';

SELECT Entity_Type, LENGTH(Entity_Type) AS Len, COUNT(*) AS Rows_Count
FROM Dim_Country
GROUP BY Entity_Type, LENGTH(Entity_Type);


-- look at the actual rows. This query only reads data, so it changes nothing:

SELECT Country_ISO, Year, Export_Value_USD, Export_Net_Weight_KG
FROM Fact_Trade
WHERE Export_Net_Weight_KG = 0 AND Export_Value_USD > 0
ORDER BY Export_Value_USD DESC
LIMIT 10;


-- Step 2: reload the table in MySQL Workbench

USE oil_market_intelligence;

TRUNCATE TABLE Fact_Trade;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Trade.csv'
INTO TABLE Fact_Trade
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, Country_ISO, Year, @iw, @ew, @iv, @ev)
SET Import_Net_Weight_KG = NULLIF(@iw,''),
    Export_Net_Weight_KG = NULLIF(@ew,''),
    Import_Value_USD     = NULLIF(@iv,''),
    Export_Value_USD     = NULLIF(@ev,'');
    
    -- Re-run Check 1:
    
    SELECT
  COUNT(*) AS Total_Rows,
  SUM(CASE WHEN Export_Net_Weight_KG = 0 AND Export_Value_USD > 0 THEN 1 ELSE 0 END) AS Export_Zero_Weight_With_Value,
  SUM(CASE WHEN Export_Net_Weight_KG IS NOT NULL THEN 1 ELSE 0 END) AS Export_Weight_Rows,
  SUM(CASE WHEN Import_Net_Weight_KG = 0 AND Import_Value_USD > 0 THEN 1 ELSE 0 END) AS Import_Zero_Weight_With_Value,
  SUM(CASE WHEN Import_Net_Weight_KG IS NOT NULL THEN 1 ELSE 0 END) AS Import_Weight_Rows
FROM Fact_Trade;



USE oil_market_intelligence;

TRUNCATE TABLE Fact_Trade;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Trade.csv'
INTO TABLE Fact_Trade
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, Country_ISO, Year, @iw, @ew, @iv, @ev)
SET Import_Net_Weight_KG = NULLIF(@iw,''),
    Export_Net_Weight_KG = NULLIF(@ew,''),
    Import_Value_USD     = NULLIF(@iv,''),
    Export_Value_USD     = NULLIF(@ev,'');

SHOW WARNINGS;

-- spot-check that the fix landed correctly, and confirm the row count

SELECT COUNT(*) AS Total_Rows FROM Fact_Trade;

SELECT Country_ISO, Year, Export_Value_USD, Export_Net_Weight_KG
FROM Fact_Trade
WHERE (Country_ISO = 'IRN' AND Year = 2013)
   OR (Country_ISO = 'ARE' AND Year IN (2022, 2023))
ORDER BY Country_ISO, Year;


SELECT SUM(Export_Value_USD) AS Total_Exports_2023
FROM Fact_Trade
WHERE Year = 2023;


SELECT
  SUM(CASE WHEN Export_Value_USD IS NOT NULL THEN 1 ELSE 0 END) AS Countries_With_Exports,
  SUM(CASE WHEN Import_Value_USD IS NOT NULL THEN 1 ELSE 0 END) AS Countries_With_Imports
FROM Fact_Trade
WHERE Year = 2023;

SELECT SUM(Import_Value_USD) AS Total_Imports_2023
FROM Fact_Trade
WHERE Year = 2023;

-- check who is missing, using your production data

SELECT p.Country, p.Crude_Oil_Production_Mb_d, t.Export_Value_USD, t.Import_Value_USD
FROM Fact_Production p
LEFT JOIN Fact_Trade t
  ON p.Country_ISO = t.Country_ISO AND t.Year = p.Year
WHERE p.Year = 2023
  AND p.Country_ISO IS NOT NULL
  AND t.Export_Value_USD IS NULL
ORDER BY p.Crude_Oil_Production_Mb_d DESC
LIMIT 10;



-- a Top 10 exporters bar chart, checked against SQL

SELECT c.Country_Name, t.Export_Value_USD
FROM Fact_Trade t
JOIN Dim_Country c ON c.Country_ISO = t.Country_ISO
WHERE t.Year = 2023
ORDER BY t.Export_Value_USD DESC
LIMIT 10;


-- A test that uses your data: compare each top exporter’s export value with its production, to get an implied value per barrel produced.

SELECT c.Country_Name,
       ROUND(t.Export_Value_USD / 1e9, 1) AS Export_Value_Bn,
       ROUND(p.Crude_Oil_Production_Mb_d, 0) AS Production_Mb_d,
       ROUND(t.Export_Value_USD / (p.Crude_Oil_Production_Mb_d * 1000 * 365), 1) AS Export_USD_Per_Barrel_Produced
FROM Fact_Trade t
JOIN Dim_Country c ON c.Country_ISO = t.Country_ISO
JOIN Fact_Production p ON p.Country_ISO = t.Country_ISO AND p.Year = t.Year
WHERE t.Year = 2023
ORDER BY t.Export_Value_USD DESC
LIMIT 10;


-- Next action: run the UAE over time, with the Brent average from your data

SELECT t.Year,
       ROUND(t.Export_Value_USD / 1e9, 1) AS Export_Bn,
       ROUND(p.Crude_Oil_Production_Mb_d, 0) AS Prod_Mb_d,
       ROUND(t.Export_Value_USD / (p.Crude_Oil_Production_Mb_d * 1000 * 365), 1) AS Export_USD_Per_Barrel_Produced,
       ROUND(b.Avg_Brent, 1) AS Avg_Brent
FROM Fact_Trade t
JOIN Fact_Production p ON p.Country_ISO = t.Country_ISO AND p.Year = t.Year
JOIN (SELECT YEAR(Date) AS Yr, AVG(Brent_Price_USD_Per_Barrel) AS Avg_Brent
      FROM Fact_Oil_Prices GROUP BY YEAR(Date)) b ON b.Yr = t.Year
WHERE t.Country_ISO = 'ARE' AND t.Year BETWEEN 2005 AND 2023
ORDER BY t.Year;


-- Next action: one more test that uses your own data, UAE weight

SELECT Year,
       ROUND(Export_Value_USD / 1e9, 1) AS Export_Bn,
       ROUND(Export_Net_Weight_KG / 1e9, 1) AS Weight_Million_Tonnes,
       ROUND(Export_Value_USD / (Export_Net_Weight_KG / 1000), 0) AS USD_Per_Tonne
FROM Fact_Trade
WHERE Country_ISO = 'ARE' AND Year BETWEEN 2005 AND 2023
ORDER BY Year;

-- Next action: count how widespread implausible weights are

SELECT 'Export' AS Flow,
  CASE WHEN Export_Value_USD / (Export_Net_Weight_KG / 1000) < 50 THEN '1) under $50/t'
       WHEN Export_Value_USD / (Export_Net_Weight_KG / 1000) <= 2000 THEN '2) $50-2000/t (plausible)'
       ELSE '3) over $2000/t' END AS Bucket,
  COUNT(*) AS Row_Count
FROM Fact_Trade
WHERE Export_Net_Weight_KG > 0 AND Export_Value_USD > 0
GROUP BY Bucket
UNION ALL
SELECT 'Import',
  CASE WHEN Import_Value_USD / (Import_Net_Weight_KG / 1000) < 50 THEN '1) under $50/t'
       WHEN Import_Value_USD / (Import_Net_Weight_KG / 1000) <= 2000 THEN '2) $50-2000/t (plausible)'
       ELSE '3) over $2000/t' END,
  COUNT(*)
FROM Fact_Trade
WHERE Import_Net_Weight_KG > 0 AND Import_Value_USD > 0
GROUP BY 2
ORDER BY Flow, Bucket;

-- add the columns

USE oil_market_intelligence;
ALTER TABLE Fact_Trade
  ADD COLUMN Export_Weight_Flag VARCHAR(20),
  ADD COLUMN Import_Weight_Flag VARCHAR(20);
  
  -- select all and run as one script:
  
  USE oil_market_intelligence;

TRUNCATE TABLE Fact_Trade;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Trade.csv'
INTO TABLE Fact_Trade
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, Country_ISO, Year, @iw, @ew, @iv, @ev, Export_Weight_Flag, Import_Weight_Flag)
SET Import_Net_Weight_KG = NULLIF(@iw,''),
    Export_Net_Weight_KG = NULLIF(@ew,''),
    Import_Value_USD     = NULLIF(@iv,''),
    Export_Value_USD     = NULLIF(@ev,'');
    
    
    SELECT COUNT(*) AS Total_Rows,
       SUM(CASE WHEN Export_Weight_Flag IS NULL THEN 1 ELSE 0 END) AS Rows_Without_Flag
FROM Fact_Trade;
TRUNCATE TABLE Fact_Trade;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Trade.csv'
INTO TABLE Fact_Trade
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, Country_ISO, Year, @iw, @ew, @iv, @ev, Export_Weight_Flag, Import_Weight_Flag)
SET Import_Net_Weight_KG = NULLIF(@iw,''),
    Export_Net_Weight_KG = NULLIF(@ew,''),
    Import_Value_USD     = NULLIF(@iv,''),
    Export_Value_USD     = NULLIF(@ev,'');
    
    -- run the verification query
    
    SELECT 'Export' AS Flow, Export_Weight_Flag AS Flag, LENGTH(Export_Weight_Flag) AS Len, COUNT(*) AS Row_Count
FROM Fact_Trade GROUP BY Export_Weight_Flag, LENGTH(Export_Weight_Flag)
UNION ALL
SELECT 'Import', Import_Weight_Flag, LENGTH(Import_Weight_Flag), COUNT(*)
FROM Fact_Trade GROUP BY Import_Weight_Flag, LENGTH(Import_Weight_Flag);


USE oil_market_intelligence;

SELECT 'Dim_Country' AS table_name, COUNT(*) AS row_count FROM Dim_Country
UNION ALL SELECT 'Fact_Trade', COUNT(*) FROM Fact_Trade
UNION ALL SELECT 'Fact_Production', COUNT(*) FROM Fact_Production
UNION ALL SELECT 'Fact_Economic_Indicators', COUNT(*) FROM Fact_Economic_Indicators
UNION ALL SELECT 'Fact_Oil_Prices', COUNT(*) FROM Fact_Oil_Prices
UNION ALL SELECT 'Dim_OPEC_Members', COUNT(*) FROM Dim_OPEC_Members
UNION ALL SELECT 'Dim_Geopolitical_Events', COUNT(*) FROM Dim_Geopolitical_Events
UNION ALL SELECT 'Dim_Year', COUNT(*) FROM Dim_Year;

SELECT SUM(Region = '') AS Blank_Region, SUM(Income_Group = '') AS Blank_Income_Group,
       SUM(Region IS NULL) AS Null_Region, SUM(Income_Group IS NULL) AS Null_Income_Group
FROM Dim_Country;


-- the blank text.
SELECT Country_ISO, Country_Name, Region, Income_Group, Entity_Type
FROM Dim_Country
WHERE Region = '' OR Income_Group = '';

-- convert blanks to NULL:
UPDATE Dim_Country
SET Region = NULLIF(Region, ''),
    Income_Group = NULLIF(Income_Group, '')
WHERE Country_ISO <> '';


-- check export volume

SELECT ROUND(SUM(CASE WHEN Export_Weight_Flag = 'Plausible'
                      THEN Export_Net_Weight_KG END) / 1e9, 1) AS Volume_Mt
FROM Fact_Trade
WHERE Year = 2023;

-- export unit value( usd per tonne)
SELECT ROUND(SUM(CASE WHEN Export_Weight_Flag = 'Plausible' THEN Export_Value_USD END)
        / (SUM(CASE WHEN Export_Weight_Flag = 'Plausible' THEN Export_Net_Weight_KG END) / 1000), 0) AS USD_Per_Tonne
FROM Fact_Trade WHERE Year = 2023;

-- expoet weight coverage %
SELECT ROUND(100 * SUM(CASE WHEN Export_Weight_Flag = 'Plausible' THEN Export_Value_USD END)
        / SUM(Export_Value_USD), 1) AS Coverage_Pct
FROM Fact_Trade WHERE Year = 2023;

-- countries reporting export and import 

SELECT
  COUNT(DISTINCT CASE WHEN Export_Value_USD IS NOT NULL THEN Country_ISO END) AS Exporters,
  COUNT(DISTINCT CASE WHEN Import_Value_USD IS NOT NULL THEN Country_ISO END) AS Importers
FROM Fact_Trade WHERE Year = 2023;

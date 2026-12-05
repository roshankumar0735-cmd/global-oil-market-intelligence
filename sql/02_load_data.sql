USE oil_market_intelligence;

-- Dimension: reset and load first (Fact tables reference it by foreign key)
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE Dim_Country;
SET FOREIGN_KEY_CHECKS = 1;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Dim_Country.csv'
INTO TABLE Dim_Country
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country_ISO, Country_Name, @Region, @Income_Group, Entity_Type)
SET Region = NULLIF(@Region, ''),
    Income_Group = NULLIF(@Income_Group, '');

SELECT COUNT(*) AS Dim_Country_Rows FROM Dim_Country;   -- expected: 233

-- Fact_Trade (flags created in build_fact_trade.py)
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

-- Fact_Production
TRUNCATE TABLE Fact_Production;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Production.csv'
INTO TABLE Fact_Production
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, @Country_ISO, Entity_Type, Year, @Crude_Oil_Production_Mb_d)
SET Country_ISO = NULLIF(@Country_ISO, ''),
    Crude_Oil_Production_Mb_d = NULLIF(@Crude_Oil_Production_Mb_d, '');

-- Fact_Economic_Indicators
TRUNCATE TABLE Fact_Economic_Indicators;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Economic_Indicators.csv'
INTO TABLE Fact_Economic_Indicators
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country_ISO, Year, @GDP_USD, @GDP_Per_Capita_USD, @Population)
SET GDP_USD = NULLIF(@GDP_USD, ''),
    GDP_Per_Capita_USD = NULLIF(@GDP_Per_Capita_USD, ''),
    Population = NULLIF(@Population, '');

-- Fact_Oil_Prices
TRUNCATE TABLE Fact_Oil_Prices;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Fact_Oil_Prices.csv'
INTO TABLE Fact_Oil_Prices
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Date, @Brent_Price_USD_Per_Barrel, @WTI_Price_USD_Per_Barrel)
SET Brent_Price_USD_Per_Barrel = NULLIF(@Brent_Price_USD_Per_Barrel, ''),
    WTI_Price_USD_Per_Barrel = NULLIF(@WTI_Price_USD_Per_Barrel, '');
    
    -- Dim_OPEC_Members
TRUNCATE TABLE Dim_OPEC_Members;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Dim_OPEC_Members.csv'
INTO TABLE Dim_OPEC_Members
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Country, @Country_ISO, Start_Year, End_Year, Region, @Is_Current_Member)
SET Country_ISO = NULLIF(@Country_ISO, ''),
    Is_Current_Member = CASE WHEN @Is_Current_Member = 'True' THEN 1 ELSE 0 END;

-- Dim_Geopolitical_Events
TRUNCATE TABLE Dim_Geopolitical_Events;
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/Dim_Geopolitical_Events.csv'
INTO TABLE Dim_Geopolitical_Events
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 ROWS
(Event_ID, Date, Event, Category, Region, Impact_Direction, Impact_Strength, Short_Description, Primary_Source, @Country, @Country_ISO, Impact_Score)
SET Country = NULLIF(@Country, ''),
    Country_ISO = NULLIF(@Country_ISO, '');

-- Final check (expected: 233 / 4434 / 6646 / 14075 / 9520 / 19 / 26 / 36)
SELECT 'Dim_Country' AS table_name, COUNT(*) AS row_count FROM Dim_Country
UNION ALL SELECT 'Fact_Trade', COUNT(*) FROM Fact_Trade
UNION ALL SELECT 'Fact_Production', COUNT(*) FROM Fact_Production
UNION ALL SELECT 'Fact_Economic_Indicators', COUNT(*) FROM Fact_Economic_Indicators
UNION ALL SELECT 'Fact_Oil_Prices', COUNT(*) FROM Fact_Oil_Prices
UNION ALL SELECT 'Dim_OPEC_Members', COUNT(*) FROM Dim_OPEC_Members
UNION ALL SELECT 'Dim_Geopolitical_Events', COUNT(*) FROM Dim_Geopolitical_Events
UNION ALL SELECT 'Dim_Year', COUNT(*) FROM Dim_Year;


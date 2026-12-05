   CREATE DATABASE oil_market_intelligence;
   USE oil_market_intelligence;
   
   -- Dimension table: one row per country/territory
CREATE TABLE Dim_Country (
    Country_ISO     CHAR(3) PRIMARY KEY,
    Country_Name    VARCHAR(100) NOT NULL,
    Region          VARCHAR(50),
    Income_Group    VARCHAR(50),
    Entity_Type     VARCHAR(30) NOT NULL
);

-- Fact table: oil trade, Country-Year grain
CREATE TABLE Fact_Trade (
    Country              VARCHAR(100),
    Country_ISO          CHAR(3),
    Year                 SMALLINT NOT NULL,
    Import_Net_Weight_KG DECIMAL(20,2),
    Export_Net_Weight_KG DECIMAL(20,2),
    Import_Value_USD     DECIMAL(20,2),
    Export_Value_USD     DECIMAL(20,2),
    Export_Weight_Flag VARCHAR(20),
    Import_Weight_Flag VARCHAR(20),
    PRIMARY KEY (Country_ISO, Year),
    FOREIGN KEY (Country_ISO) REFERENCES Dim_Country(Country_ISO)
);

-- Fact table: oil production, Country-Year grain (some rows won't have a
-- Country_ISO - historical/dissolved entities - so no FK constraint here)
CREATE TABLE Fact_Production (
    Country                     VARCHAR(100) NOT NULL,
    Country_ISO                 CHAR(3),
    Entity_Type                 VARCHAR(30),
    Year                        SMALLINT NOT NULL,
    Crude_Oil_Production_Mb_d   DECIMAL(15,4),
    PRIMARY KEY (Country, Year)
);

-- Fact table: GDP, GDP per capita, Population, Country-Year grain
CREATE TABLE Fact_Economic_Indicators (
    Country_ISO           CHAR(3) NOT NULL,
    Year                  SMALLINT NOT NULL,
    GDP_USD               DECIMAL(20,2),
    GDP_Per_Capita_USD    DECIMAL(15,2),
    Population            BIGINT,
    PRIMARY KEY (Country_ISO, Year),
    FOREIGN KEY (Country_ISO) REFERENCES Dim_Country(Country_ISO)
);

-- Fact table: Brent/WTI prices, Date grain (no Country_ISO - global prices)
CREATE TABLE Fact_Oil_Prices (
    Date                          DATE PRIMARY KEY,
    Brent_Price_USD_Per_Barrel   DECIMAL(10,2),
    WTI_Price_USD_Per_Barrel     DECIMAL(10,2)
);

CREATE TABLE Dim_Year (Year SMALLINT PRIMARY KEY);

INSERT INTO Dim_Year (Year)
WITH RECURSIVE year_seq AS (
    SELECT 1990 AS Year
    UNION ALL
    SELECT Year + 1 FROM year_seq WHERE Year < 2025
)
SELECT Year FROM year_seq;



CREATE TABLE Dim_OPEC_Members (
    Country             VARCHAR(100) NOT NULL,
    Country_ISO         CHAR(3),
    Start_Year          SMALLINT NOT NULL,
    End_Year             SMALLINT NOT NULL,
    Region              VARCHAR(50),
    Is_Current_Member   BOOLEAN,
    PRIMARY KEY (Country, Start_Year)
);

CREATE TABLE Dim_Geopolitical_Events (
    Event_ID            INT PRIMARY KEY,
    Date                DATE NOT NULL,
    Event                VARCHAR(200),
    Category            VARCHAR(50),
    Region               VARCHAR(50),
    Impact_Direction    VARCHAR(20),
    Impact_Strength     VARCHAR(20),
    Short_Description    VARCHAR(500),
    Primary_Source      VARCHAR(100),
    Country              VARCHAR(100),
    Country_ISO          CHAR(3),
    Impact_Score         TINYINT
);


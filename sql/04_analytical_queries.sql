use oil_market_intelligence;

/*Query 1: Basic SELECT + WHERE + ORDER BY
Business Question: Which countries exported the most crude oil (by value) in 2024?
*/

SELECT Country, Country_ISO, Export_Value_USD
FROM Fact_Trade
WHERE Year = 2024
ORDER BY Export_Value_USD DESC
LIMIT 10;

/*Query 2: Aggregate function (SUM) + GROUP BY
Business Question: What was the total global crude oil export value, per year, across all countries?
totals and averages cover only the countries that reported. Without it, a reader will take “global total” at face value
*/

SELECT Year, SUM(Export_Value_USD) AS Total_Global_Export_Value
FROM Fact_Trade
GROUP BY Year
ORDER BY Year;

/*Query 3: INNER JOIN — bring in the country name properly
Business Question: Same as Query 1, but display the dimension table’s standardized country name,
 not the fact table’s own text copy — demonstrating the actual star-schema relationship we built.*/

SELECT 
    d.Country_Name,
    d.Region,
    f.Export_Value_USD
FROM Fact_Trade f
INNER JOIN Dim_Country d ON f.Country_ISO = d.Country_ISO
WHERE f.Year = 2024
ORDER BY f.Export_Value_USD DESC
LIMIT 10;


/*Query 4: Multi-table JOIN — Trade + Production + Dim_Country together
Business Question: For 2023, show each country’s crude oil production, export value, and export weight side by side —
 a core “intelligence” view for your dashboard.*/
 
 SELECT 
    d.Country_Name,
    d.Region,
    p.Crude_Oil_Production_Mb_d,
    t.Export_Value_USD,
    t.Export_Net_Weight_KG,
    t.Export_Weight_Flag,
    t.Import_Weight_Flag
FROM Dim_Country d
LEFT JOIN Fact_Production p 
    ON d.Country_ISO = p.Country_ISO AND p.Year = 2023
LEFT JOIN Fact_Trade t 
    ON d.Country_ISO = t.Country_ISO AND t.Year = 2023
WHERE p.Crude_Oil_Production_Mb_d IS NOT NULL 
   OR t.Export_Value_USD IS NOT NULL
ORDER BY t.Export_Value_USD DESC
LIMIT 15;


/*Query 5: GROUP BY with multiple dimensions — Region-level rollup
Business Question: What’s the total crude oil export value by Region, for the most recent year (2025)?*/

SELECT 
    d.Region,
    COUNT(DISTINCT t.Country_ISO) AS Countries_Reporting,
    SUM(t.Export_Value_USD) AS Total_Export_Value,
    AVG(t.Export_Value_USD) AS Avg_Export_Value_Per_Country
FROM Fact_Trade t
JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
WHERE t.Year = 2025
GROUP BY d.Region
ORDER BY Total_Export_Value DESC;

/*Query 6: Subquery — countries that export MORE than the global average
Business Question: Which countries’ 2023 export value exceeded the global average that year?
 (A classic “above the mean” business question.)
 totals and averages cover only the countries that reported. Without it, a reader will take “global total” at face value
 */
 
 SELECT 
    d.Country_Name,
    t.Export_Value_USD
FROM Fact_Trade t
JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
WHERE t.Year = 2023
  AND t.Export_Value_USD > (
        SELECT AVG(Export_Value_USD) 
        FROM Fact_Trade 
        WHERE Year = 2023
  )
ORDER BY t.Export_Value_USD DESC;

/*Query 7: CTE (Common Table Expression) — WITH ... AS
Business Question: Rank countries by their 2023 export value, but using a cleaner, 
more readable structure than a subquery.
totals and averages cover only the countries that reported. Without it, a reader will take “global total” at face value*/

WITH YearlyExports AS (
    SELECT 
        d.Country_Name,
        d.Region,
        t.Export_Value_USD
    FROM Fact_Trade t
    JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
    WHERE t.Year = 2023
)
SELECT *
FROM YearlyExports
WHERE Export_Value_USD > (SELECT AVG(Export_Value_USD) FROM YearlyExports)
ORDER BY Export_Value_USD DESC;

/*Query 8: Window function — RANK() within each Region
Business Question: Within each Region, which country was the #1 crude oil exporter in 2023?
 (Ranking within groups, not overall.)*/
 
 SELECT 
    d.Region,
    d.Country_Name,
    t.Export_Value_USD,
    RANK() OVER (PARTITION BY d.Region ORDER BY t.Export_Value_USD DESC) AS Rank_In_Region
FROM Fact_Trade t
JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
WHERE t.Year = 2023
ORDER BY d.Region, Rank_In_Region;

/*Query 9: Window function — LAG() for year-over-year comparison
Business Question: How did Saudi Arabia’s export value change from one year to the next?*/

SELECT 
    Year,
    Export_Value_USD,
    LAG(Export_Value_USD) OVER (ORDER BY Year) AS Previous_Year_Value,
    Export_Value_USD - LAG(Export_Value_USD) OVER (ORDER BY Year) AS YoY_Change
FROM Fact_Trade
WHERE Country_ISO = 'SAU'
ORDER BY Year;


/*Fixing the Year-Spine Gap for Accurate YoY Calculations
Step 1: Build Dim_Year — a complete reference table of every year*/

 -- Dim_Year is created in 01_create_tables.sql

/*Step 2: Rebuild the LAG query using the year-spine*/

WITH SaudiAllYears AS (
    SELECT 
        y.Year,
        t.Export_Value_USD
    FROM Dim_Year y
    LEFT JOIN Fact_Trade t 
        ON t.Year = y.Year AND t.Country_ISO = 'SAU'
)
SELECT 
    Year,
    Export_Value_USD,
    LAG(Export_Value_USD) OVER (ORDER BY Year) AS Previous_Year_Value,
    Export_Value_USD - LAG(Export_Value_USD) OVER (ORDER BY Year) AS YoY_Change
FROM SaudiAllYears
ORDER BY Year;

/*Query 10: Import-side trade — top importers, 2023
Business Question: Which countries imported the most crude oil (by value) in 2023?*/

SELECT d.Country_Name, d.Region, t.Import_Value_USD, t.Import_Net_Weight_KG, t.Export_Weight_Flag, t.Import_Weight_Flag
FROM Fact_Trade t
JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
WHERE t.Year = 2023 AND t.Import_Value_USD IS NOT NULL
ORDER BY t.Import_Value_USD DESC
LIMIT 10;

/*Query 11: Net trade balance — Export minus Import, where both exist
Business Question: Which countries had the largest net trade surplus (exported much more than they imported) in 2023?*/

SELECT 
    d.Country_Name,
    t.Export_Value_USD,
    t.Import_Value_USD,
    t.Export_Value_USD - t.Import_Value_USD AS Net_Trade_Balance_USD
FROM Fact_Trade t
JOIN Dim_Country d ON t.Country_ISO = d.Country_ISO
WHERE t.Year = 2023 
  AND t.Export_Value_USD IS NOT NULL 
  AND t.Import_Value_USD IS NOT NULL
ORDER BY Net_Trade_Balance_USD DESC
LIMIT 10;


/*Query 12: Fact_Economic_Indicators — GDP per capita vs. oil production, 2023
Business Question: Among major oil producers (over 1,000 Mb/d), what’s their GDP per capita?*/

SELECT 
    d.Country_Name,
    p.Crude_Oil_Production_Mb_d,
    e.GDP_Per_Capita_USD,
    e.Population
FROM Fact_Production p
JOIN Dim_Country d ON p.Country_ISO = d.Country_ISO
JOIN Fact_Economic_Indicators e ON p.Country_ISO = e.Country_ISO AND p.Year = e.Year
WHERE p.Year = 2023 AND p.Crude_Oil_Production_Mb_d > 1000
ORDER BY p.Crude_Oil_Production_Mb_d DESC;

/*Query 13: Fact_Oil_Prices — average annual Brent price, joined conceptually to trade trends
Business Question: What was the average Brent price each year, and how does that compare to global export value trends (Query 2)?*/

SELECT 
    YEAR(Date) AS Year,
    ROUND(AVG(Brent_Price_USD_Per_Barrel), 2) AS Avg_Brent_Price,
    ROUND(AVG(WTI_Price_USD_Per_Barrel), 2) AS Avg_WTI_Price
FROM Fact_Oil_Prices
WHERE YEAR(Date) <= 2025
GROUP BY YEAR(Date)
ORDER BY Year;


/*Query 14: Dim_OPEC_Membership — current OPEC members and their 2023 production*/

SELECT 
    d.Country_Name,
    o.Is_Current_Member,
    p.Crude_Oil_Production_Mb_d
FROM Dim_OPEC_Members o
JOIN Dim_Country d ON o.Country_ISO = d.Country_ISO
LEFT JOIN Fact_Production p ON o.Country_ISO = p.Country_ISO AND p.Year = 2023
WHERE o.Is_Current_Member = 1
ORDER BY p.Crude_Oil_Production_Mb_d DESC;

/*Query 15: geopolitical_events_processed — events near a known price spike*/

SELECT 
    g.Event,
    g.Date,
    g.Impact_Direction,
    p.Brent_Price_USD_Per_Barrel
FROM Dim_Geopolitical_Events g
LEFT JOIN Fact_Oil_Prices p ON g.Date = p.Date
ORDER BY g.Date;

/*Query 15b — several events show NULL Brent price*/

SELECT 
    g.Event,
    g.Date,
    DAYOFWEEK(g.Date) AS Day_Num,  -- 1=Sunday, 2=Monday, ... 7=Saturday
    p.Brent_Price_USD_Per_Barrel
FROM Dim_Geopolitical_Events g
LEFT JOIN Fact_Oil_Prices p ON g.Date = p.Date
WHERE p.Brent_Price_USD_Per_Barrel IS NULL
ORDER BY g.Date;
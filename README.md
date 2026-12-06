# Global Oil Market Intelligence Dashboard

A Data Analyst portfolio project that analyses the global oil market for **1990-2025**: country-level crude oil exports and imports, crude oil production, Brent and WTI prices, OPEC membership, GDP, population and major geopolitical events.

Pipeline: **Python / Pandas -> MySQL -> Power BI**

## Dashboard preview

![Executive Overview](images/01_executive_overview.png)
*Executive Overview: totals, countries reporting and Top 10 countries (Year 2023, Exports).*

![Global Trade Over Time](images/02_global_trade_over_time.png)
*Global Trade Over Time: reporting-country totals and number of reporting countries, 1990-2025.*

![Production and Prices](images/03_production_and_prices.png)
*Production and Prices: world crude production and average Brent and WTI prices.*

![Country Analysis](images/04_country_analysis.png)
*Country Analysis: trade, production, GDP per capita and population for one country.*

![OPEC](images/05_opec.png)
*OPEC: world production by OPEC status and OPEC share of world production.*

![Economic Context](images/06_economic_context.png)
*Economic Context: Top 10 countries by oil export value as % of GDP.*

![Geopolitical Events](images/07_geopolitical_events.png)
*Geopolitical Events: daily Brent price and Brent around each event date.*

## Business questions

- How much crude oil did each country export and import in each year, and who are the largest exporters and importers?
- How have reporting-country trade totals changed from 1990 to 2025, and how many countries report in each year?
- How have world crude production, Brent and WTI prices moved over time?
- What share of world crude production comes from OPEC members, year by year?
- How large are oil exports relative to GDP for reporting countries?
- What were Brent prices around the time of major geopolitical events? (descriptive only, no causal claim)

## Dashboard pages

| Page | What it shows |
|---|---|
| Executive Overview | Total exports and imports, countries reporting, Top 10 countries by trade value (Year and Flow selectors) |
| Global Trade Over Time | Reporting-country totals by year; number of reporting countries by year |
| Production and Prices | World crude production; average Brent and WTI price by year |
| Country Analysis | One country: trade value, crude production, GDP per capita, population |
| OPEC | World production by OPEC status; OPEC share of world production |
| Economic Context | Top 10 countries by oil export value as % of GDP |
| Geopolitical Events | Events table with Brent around each event date; daily Brent price |

## Data model

Star schema in MySQL (`oil_market_intelligence`), single join key **`Country_ISO`** (ISO 3166-1 alpha-3). Country names are never used for joins.

| Table | Grain | Rows |
|---|---|---|
| `Dim_Country` | Country_ISO | 233 |
| `Dim_Year` | Year (1990-2025) | 36 |
| `Fact_Trade` | Country_ISO, Year | 4,434 |
| `Fact_Production` | Country, Year | 6,646 |
| `Fact_Economic_Indicators` | Country_ISO, Year | 14,075 |
| `Fact_Oil_Prices` | Date | 9,520 |
| `Dim_OPEC_Members` | Country, Start_Year | 19 |
| `Dim_Geopolitical_Events` | Event_ID | 26 |

The Power BI model adds a date table (`Dim_Date`) and a disconnected `Trade Flow` table for the Exports/Imports selector. All relationships are one-to-many, single direction, from dimension to fact.

## Data sources

| Source | Content | Used for |
|---|---|---|
| UN Comtrade | Crude petroleum (HS 2709), reporter exports and imports, partner "World" | `Fact_Trade` |
| U.S. Energy Information Administration (EIA) | International crude oil production | `Fact_Production` |
| FRED (series DCOILBRENTEU, DCOILWTICO; source EIA) | Daily Brent and WTI spot prices | `Fact_Oil_Prices` |
| World Bank | GDP, GDP per capita, population, country metadata | `Fact_Economic_Indicators`, `Dim_Country` |
| Hand-built by the author | OPEC membership periods; 26 geopolitical events | `Dim_OPEC_Members`, `Dim_Geopolitical_Events` |

Raw data is **not** included in this repository. See "Data and licensing" below.

## Data quality decisions

- Missing values are stored as NULL, never as 0.
- Aggregate entities (regions, income groups, trade groupings) are excluded from country analysis.
- Territories and dissolved entities are handled explicitly (for example Former U.S.S.R. stays in production history without an ISO code).
- Trade weights that look inconsistent with value (outside USD 50-2,000 per tonne, an analyst-chosen range) are flagged "Implausible". Weights are kept as data-quality evidence and are not shown on any dashboard page; value in USD is the only trade amount shown.
- The 1990-2025 window is applied in views, filters and measures; no rows are deleted.

## Limitations

- **Global totals are sums of reporting countries, not true world totals.** The set of reporting countries changes by year (exporters: 16 in 1990, 108 in 2015, 73 in 2025), so changes in totals mix trade changes with changes in who reports.
- A blank value can mean "not reported" or "no flow"; the two cannot be told apart. Exports are never inferred from imports.
- Several large producers have no 2023 export value in the data.
- Values are nominal USD (current prices), not adjusted for inflation. Trade value is assumed nominal.
- Export value as % of GDP compares a gross trade value with value added, so it can exceed 100% (Guyana 2022 = 133.9%). The ranking describes the data and does not explain it.
- UAE export values rise sharply from 2019 while production does not rise by the same amount; the cause is not established. Values are shown as reported.
- Geopolitical events were selected by hand; direction and strength labels are analyst judgments. Brent prices are shown around event dates, not as the effect of an event.
- OPEC membership is built by hand (End_Year = last calendar year as a member) and was checked against secondary public sources, not opec.org itself. "Current 12 members" means the 12 members at the end of 2025; the UAE announced its exit effective 1 May 2026, which is after the data period.
- GDP data ends in 2024, so GDP-based visuals have no 2025 values.

## Validation

All 7 pages were re-validated after a clean start (Power BI closed, reopened and refreshed from MySQL). For each page, independent SQL queries were run in MySQL Workbench and compared with the Power BI values (cards, tooltips, Top 10 lists, all 26 event rows). No mismatch was found. These are spot checks of selected years, countries and rows, not every cell of every visual.


## Documentation

| Document | Description |
|---|---|
| [Data Sources](DATA_SOURCES.md) | Data sources and references |
| [Data Dictionary](DATA_DICTIONARY.md) | Tables, columns and definitions |
| [ETL Documentation](ETL_DOCUMENTATION.md) | Data extraction, transformation and loading |
| [Project Architecture](PROJECT_ARCHITECTURE.md) | Project structure and architecture |



## Project structure

```
Global_Oil_Market_Intelligence/
  dashboard/        Power BI theme (gomi_theme.json)
  data/
    raw/            source files (not in this repository)
    cleaned/        first-pass cleaned files (not in this repository)
    processed/      final tables loaded into MySQL
  images/           dashboard screenshots
  notebooks/        exploration, cleaning and modelling notebooks
  scripts/          ETL scripts (common.py, build_*.py, run_pipeline.py)
  sql/              create tables, load data, validation, analytical queries
```

## How to reproduce

1. Install Python 3 and MySQL 8.0 with MySQL Workbench.
2. Create a virtual environment and install the libraries: `pip install -r requirements.txt`
3. Download the raw files from the sources above into `data/raw/` (same folder names as in the project structure).
4. Run the pipeline from the project root: `python scripts/run_pipeline.py`. It rebuilds the country dimension and four fact tables and prints validation checks. The OPEC and events tables, the year table and the MySQL load are separate steps (see ETL_DOCUMENTATION.md).
5. Create the database and tables with `sql/01_create_tables.sql`, copy the processed CSV files to the MySQL uploads folder, and load them with `sql/02_load_data.sql`. Run the checks in `sql/03_validation_queries.sql`.
6. Create a read-only MySQL user for Power BI (use your own password; never commit it):

```sql
-- Purpose: create a read-only user for Power BI (replace the password and host as needed).
CREATE USER 'powerbi_user'@'localhost' IDENTIFIED BY 'YOUR_PASSWORD_HERE';
GRANT SELECT, SHOW VIEW ON oil_market_intelligence.* TO 'powerbi_user'@'localhost';
```

7. In Power BI Desktop: Get data -> MySQL database, server `127.0.0.1:3306`, database `oil_market_intelligence`, Database authentication with the read-only user, Import mode. Load the 8 tables and create the relationships described under "Data model".

Do not run `01_create_tables.sql` or `02_load_data.sql` on a database that already holds data: the first fails because the tables exist, the second empties them.

## Security

No credentials are stored in this repository. Power BI connects with a read-only MySQL user (`SELECT`, `SHOW VIEW`) whose password is set locally.

## Data and licensing

Raw data files and the Power BI file are not included in this repository. The processed tables in `data/processed/` are included and contain values derived from the sources below, including UN Comtrade trade values. Each source has its own terms of use; please read them before reusing or redistributing the data.

- **World Bank**: licensed under CC BY 4.0 unless a dataset says otherwise. Attribution: The World Bank, World Bank Open Data. <!-- CHECK: replace with the exact indicator names from the metadata files, in the form "The World Bank: Dataset name: Data source" -->

- **U.S. Energy Information Administration**: U.S. Government work in the public domain; credit requested.

- **FRED**: Brent (DCOILBRENTEU) and WTI (DCOILWTICO) series from the U.S. Energy Information Administration, retrieved from FRED, Federal Reserve Bank of St. Louis. <!-- CHECK: confirm the series Notes on FRED do not carry a copyright notice -->

- **UN Comtrade**: United Nations Statistics Division. Data are subject to the UN Comtrade terms of use.


## Skills demonstrated

Python (Pandas, NumPy), data cleaning and validation, ETL scripting, SQL (joins, CTEs, window functions, range joins, correlated subqueries), dimensional modelling (star schema), Power BI (Power Query, DAX, filter context, slicers), data quality documentation and analytical writing that avoids causal claims.

## Author

**Roshan Kumar**, aspiring Data Analyst, Delhi, India

- LinkedIn: https://www.linkedin.com/in/roshansahh
- GitHub: https://github.com/roshankumar0735-cmd


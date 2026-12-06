# Data Dictionary

This document describes every table in the Global Oil Market Intelligence project: what a row means (the grain), the key, each column, and the rules used to handle the data. Tables are in the MySQL database `oil_market_intelligence` and, as CSV files, in `data/processed/`.

## Conventions

| Topic | Rule |
|---|---|
| Join key | `Country_ISO` (ISO 3166-1 alpha-3, for example SAU). Country names are never used for joins. |
| Missing values | Stored as NULL (blank in the CSV), never as 0. A blank can mean "not reported" or "no flow". |
| Units | Written in the column name where possible (`_USD`, `_KG`, `_Per_Barrel`). |
| Money | Trade values and GDP are in current US dollars (nominal, not adjusted for inflation). |
| Names | `Dim_` = dimension table (describes things); `Fact_` = fact table (measurements). |
| Period | Analysis period 1990-2025. Older rows are kept; the period is applied in filters and measures. |
| `Mb/d` in `Crude_Oil_Production_Mb_d` | In this project the values are **thousand barrels per day** (a rate). Never add them across years. |

## Overview

| Table | Grain (one row per) | Primary key | Rows | Period |
|---|---|---|---|---|
| `Dim_Country` | country or territory | `Country_ISO` | 233 | not applicable |
| `Dim_Year` | year | `Year` | 36 | 1990-2025 |
| `Fact_Trade` | country and year | `Country_ISO`, `Year` | 4,434 | 1990-2025 |
| `Fact_Production` | country (or historical entity) and year | `Country`, `Year` | 6,646 | 1973-2025 |
| `Fact_Economic_Indicators` | country and year | `Country_ISO`, `Year` | 14,075 | 1960-2024 |
| `Fact_Oil_Prices` | date | `Date` | 9,520 | 1990-01-02 to 2026-06-29 |
| `Dim_OPEC_Members` | country and membership period | `Country`, `Start_Year` | 19 | 1990-2025 |
| `Dim_Geopolitical_Events` | event | `Event_ID` | 26 | 1990-08-02 to 2025-06-13 |
- Some columns are not used by the dashboard. They are kept so the tables stay complete and traceable to the source files; the "Used in dashboard" column marks them.

## Dim_Country

One row per country or territory. Names come from the World Bank country list.

| Column | Type | Description |
|---|---|---|
| `Country_ISO` | CHAR(3), primary key | ISO 3166-1 alpha-3 code |
| `Country_Name` | VARCHAR(100), required | Display name (World Bank spelling, for example "Russian Federation", "Korea, Rep.") |
| `Region` | VARCHAR(50), nullable | World Bank region; NULL where the source has none |
| `Income_Group` | VARCHAR(50), nullable | World Bank income group; NULL where the source has none (for example ETH and VEN) |
| `Entity_Type` | VARCHAR(30), required | "Current Country" (217 rows) or "Territory" (16 rows) |

Notes: aggregates (regions, income groups) are excluded. The 16 territories were added by hand so that trade or production rows for them can be joined; their region values come from general knowledge, not from a source.

## Dim_Year

| Column | Type | Description |
|---|---|---|
| `Year` | SMALLINT, primary key | Every year from 1990 to 2025, created in SQL with a recursive query. Used as a year spine so that gaps in the facts are visible. |

## Fact_Trade

Crude petroleum (HS 2709) exports and imports reported by each country, with partner "World". One row per country and year, with both flows side by side.

| Column | Type | Description |
|---|---|---|
| `Country` | VARCHAR(100) | Reporter name as used in the trade data (hidden in Power BI; use `Dim_Country.Country_Name`) |
| `Country_ISO` | CHAR(3), key, foreign key to `Dim_Country` | Reporting country |
| `Year` | SMALLINT, key | Calendar year |
| `Import_Net_Weight_KG` | DECIMAL(20,2) | Import net weight in kilograms; NULL if not reported |
| `Export_Net_Weight_KG` | DECIMAL(20,2) | Export net weight in kilograms; NULL if not reported |
| `Import_Value_USD` | DECIMAL(20,2) | Import value in US dollars; NULL if the country reports no import value |
| `Export_Value_USD` | DECIMAL(20,2) | Export value in US dollars; NULL if the country reports no export value |
| `Export_Weight_Flag` | VARCHAR(20) | "Plausible", "Implausible" or "Not reported" (see rule below) |
| `Import_Weight_Flag` | VARCHAR(20) | Same values for imports |

Weight flag rule: value divided by weight (USD per tonne). "Not reported" if the weight is missing; "Plausible" if the result is between USD 50 and USD 2,000 per tonne; otherwise "Implausible". The range is an analyst judgment. "Plausible" means internally consistent, not independently verified. Weight measures use only "Plausible" rows.
The weight columns and flags are not shown on any dashboard page. They are kept as data-quality evidence: they confirmed the unit (kilograms), exposed the zero-weight problem, and support the footnote on the United Arab Emirates.

Handling notes:
- Aggregate reporters (S19, SCG, ZA1) were excluded.
- A weight stored as 0 next to a positive value was converted to NULL.
- Both flows exist in 2,651 rows; 328 rows are export-only and 1,455 are import-only.
- Totals over this table are sums of reporting countries, not world totals.

## Fact_Production

Crude oil production including lease condensate, from EIA.

| Column | Type | Description |
|---|---|---|
| `Country` | VARCHAR(100), key | Country or historical entity name as in the EIA file |
| `Country_ISO` | CHAR(3), nullable | ISO code; NULL for six dissolved entities |
| `Entity_Type` | VARCHAR(30) | "Historical/Dissolved" marks the six dissolved entities |
| `Year` | SMALLINT, key | Calendar year |
| `Crude_Oil_Production_Mb_d` | DECIMAL(15,4) | Thousand barrels per day |

Notes: no foreign key to `Dim_Country`, on purpose, so that the entities without an ISO code can stay. The six entities are Former U.S.S.R., Former Yugoslavia, Former Serbia and Montenegro, Netherlands Antilles, U.S. Pacific Islands and Wake Island. The EIA "World" row was dropped. Rows can hold values close to 0.

## Fact_Economic_Indicators

GDP, GDP per capita and population from the World Bank.

| Column | Type | Description |
|---|---|---|
| `Country_ISO` | CHAR(3), key, foreign key to `Dim_Country` | Country |
| `Year` | SMALLINT, key | Calendar year (1960-2024; no 2025) |
| `GDP_USD` | DECIMAL(20,2) | GDP in current US dollars |
| `GDP_Per_Capita_USD` | DECIMAL(15,2) | GDP per capita in current US dollars |
| `Population` | BIGINT | Total population |

Notes: aggregates were removed (217 countries remain). Values are not adjusted for inflation.

## Fact_Oil_Prices

Daily spot prices from FRED (source: EIA).

| Column | Type | Description |
|---|---|---|
| `Date` | DATE, primary key | Calendar date |
| `Brent_Price_USD_Per_Barrel` | DECIMAL(10,2) | Brent crude, dollars per barrel (nominal); NULL on days with no price |
| `WTI_Price_USD_Per_Barrel` | DECIMAL(10,2) | WTI crude, dollars per barrel (nominal); NULL on days with no price |

Notes: weekends and some holidays have no price and are not filled. WTI was negative on 2020-04-20 (-36.98); this is a real value. Rows after 2025-12-31 exist (to 2026-06-29) and are excluded in the dashboard measures.

## Dim_OPEC_Members

One row per OPEC membership period. A country that left and rejoined has two rows.

| Column | Description | Used in dashboard |
|---|---|---|
| `Country` | Country name | No (the ISO code is used) |
| `Country_ISO` | ISO code (present on all 19 rows) | Yes: relationship to `Dim_Country`, `OPEC Status` |
| `Start_Year` | First calendar year as a member | Yes: `OPEC Status` |
| `End_Year` | Last calendar year as a member (inclusive); 2025 for countries that were members at the end of the data period | Yes: `OPEC Status` and the fixed 12-member line |
| `Region` | Region as given in the source file | No |
| `Is_Current_Member` | TRUE (12 rows) when `End_Year` is 2025, FALSE (7 rows) otherwise; stored as 1 or 0 | No (the measures use `End_Year` directly) |

Notes: a country is classified per year with `Start_Year <= Year <= End_Year`. "Current" means a member at the end of 2025; the UAE announced its exit effective 1 May 2026, after the data period. Membership was compared with secondary public sources.

## Dim_Geopolitical_Events

26 events selected by hand.

| Column | Description | Used in dashboard |
|---|---|---|
| `Event_ID` | Event number 1-26 (primary key) | Yes: Brent measures per event |
| `Date` | Event date | Yes: events table, link to `Dim_Date` |
| `Event` | Event name | Yes: events table |
| `Category` | Event type (for example Military Conflict, Sanctions, OPEC Decision) | Yes: events table |
| `Region` | Region of the event (United States was recoded to North America) | Yes: events table |
| `Impact_Direction` | "Bullish" (19 events) or "Bearish" (7 events); an analyst-assigned label | Yes: shown as "Direction (analyst-assigned)" |
| `Impact_Strength` | "Strong" or "Moderate"; an analyst-assigned label | Yes: shown as "Strength (analyst-assigned)" |
| `Impact_Score` | Strong = 2, Moderate = 1 | No |
| `Short_Description` | Text description | No (not shown in the events table) |
| `Primary_Source` | Source of the event information | No (not shown in the events table) |
| `Country`, `Country_ISO` | Filled for two events only (United States); NULL otherwise | No (modelled relationship only) |

Notes: despite the column names, direction and strength are not measured effects. Because almost all events have no country code, events are linked to prices by date only. The three Brent columns of the dashboard table (on or before the event, 30 days later, change) are measures, not columns.
## Power BI objects

### Tables created in Power BI

| Table | Description |
|---|---|
| `Dim_Date` | Calendar table from 1990-01-01 to 2025-12-31 with `Date`, `Year`, `Month Number`, `Month`; marked as the date table |
| `Trade Flow` | Disconnected table with the values "Exports" and "Imports", used by the flow selector on Executive Overview |

### Calculated column

| Column | Description |
|---|---|
| `Fact_Production[OPEC Status]` | "OPEC member" or "Not OPEC member" for each production row, based on `Dim_OPEC_Members` and the row's year; entities without an ISO code count as not OPEC |

### Relationships

All relationships are many-to-one, single direction, from a dimension to a fact.

| From (one side) | To (many side) | Column |
|---|---|---|
| `Dim_Country` | `Fact_Trade`, `Fact_Production`, `Fact_Economic_Indicators`, `Dim_OPEC_Members`, `Dim_Geopolitical_Events` | `Country_ISO` |
| `Dim_Year` | `Fact_Trade`, `Fact_Production`, `Fact_Economic_Indicators`, `Dim_Date` | `Year` |
| `Dim_Date` | `Fact_Oil_Prices`, `Dim_Geopolitical_Events` | `Date` |

`Trade Flow` has no relationships.

### Measures

| Measure | What it returns | Unit |
|---|---|---|
| `Total Exports`, `Total Imports` | Sum of export or import value over reporting countries | USD |
| `Total Exports (bn)`, `Total Imports (bn)` | The same, divided by 1e9 (used where tooltips must be readable) | USD billion |
| `Selected Trade Value` | Exports or imports, depending on the Trade Flow selection | USD |
| `Countries Reporting Exports`, `Countries Reporting Imports` | Number of countries with a value for that flow | count |
| `Export Volume (Mt)` | Export weight of "Plausible" rows | million tonnes |
| `Export Unit Value (USD per tonne)` | Export value divided by weight, "Plausible" rows only | USD per tonne |
| `Export Weight Coverage %` | Share of export value that has a "Plausible" weight | percent |
| `World Crude Production (million b/d)` | Sum of production for the selected year | million barrels per day |
| `Crude Production (thousand b/d)` | Production for the selected year (country level) | thousand barrels per day |
| `Avg Brent (USD per barrel)`, `Avg WTI (USD per barrel)` | Average price in the selected period, limited to 2025-12-31 | USD per barrel |
| `Brent Daily (USD per barrel)` | Brent price for the selected day (used by the daily chart) | USD per barrel |
| `GDP per Capita (USD)`, `Population` | Value for one country and one year | USD, people |
| `OPEC Share of World Production` | OPEC production divided by world production, membership by year | percent |
| `Current 12 Members Share of World Production` | Production share of the 12 countries with End_Year 2025, applied to every year | percent |
| `Export Value as % of GDP` | Export value divided by GDP for one country and year | percent |
| `Events Count` | Number of events in the current selection | count |
| `Brent on or before Event (USD)` | Brent price on the last priced day on or before the event date | USD per barrel |
| `Brent 30 Days Later (USD)` | Brent price on the last priced day on or before event date plus 30 days | USD per barrel |
| `Brent Change, Event to +30 Days (USD)` | The difference between the two measures above | USD per barrel |

Per-year measures return blank unless exactly one year is selected, because some fact tables hold years outside `Dim_Year` (1973-1989 for production, 1960-1989 for economic data).
The three export-weight measures (`Export Volume (Mt)`, `Export Unit Value (USD per tonne)` and `Export Weight Coverage %`) are defined in the model but are not used on any page.

## Other files in `data/processed/`

The folder also holds earlier copies of some tables (`brent_oil_prices_clean.csv`, `wti_oil_prices_clean.csv`, `gdp_clean.csv`, `gdp_per_capita_clean.csv`, `population_clean.csv`, `oil_production_country_year.csv`, `oil_trade_country_year.csv`, `opec_members_processed.csv`, `geopolitical_events_processed.csv`). They are not used by the final model.
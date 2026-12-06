# Project Architecture

This document explains how the Global Oil Market Intelligence project is built: the layers, the data model, the dashboard, and the reasons behind the main design choices. For column-level detail see `DATA_DICTIONARY.md`; for the step-by-step data processing see `ETL_DOCUMENTATION.md`; for sources see `DATA_SOURCES.md`.

## Purpose and scope

The project analyses the global crude oil market for **1990-2025**. It answers questions about trade (country exports and imports), production, prices, OPEC and geopolitical events, using public data sources. The dashboard is built to be accurate and explainable: every number can be traced to a source table, and the limits of the data are stated on the pages.

## Layers

```mermaid
flowchart LR
    A["Raw sources<br/>UN Comtrade, EIA, FRED,<br/>World Bank, manual files"] --> B["Python and Pandas<br/>audit, clean, transform"]
    B --> C["Processed CSV files<br/>data/processed/"]
    C --> D["MySQL database<br/>oil_market_intelligence"]
    D --> E["Power BI model<br/>star schema, measures"]
    E --> F["Dashboard<br/>7 report pages"]
```

Plain text version: raw sources -> Python and Pandas (audit, clean, transform) -> processed CSV files -> MySQL database -> Power BI model (star schema and measures) -> dashboard with 7 pages.

| Layer | Tool | Responsibility |
|---|---|---|
| Source | Files downloaded from UN Comtrade, EIA, FRED, World Bank, plus two hand-built files | Immutable raw data in `data/raw/` (not in this repository) |
| Transform | Python 3, Pandas, NumPy, Jupyter, VS Code | Reading, auditing, cleaning, reshaping, flagging; writes `data/processed/` |
| Storage | MySQL 8.0 and MySQL Workbench | Typed tables with primary and foreign keys; validation queries; analytical queries |
| Model | Power BI Desktop (Import mode) | Star schema, relationships, calculated table and column, measures |
| Presentation | Power BI report | 7 pages with one theme, one layout grid and notes that state the limits |
| Version control | Git and GitHub | Code, SQL, notebooks, documentation, screenshots, processed tables |

## Data model

The model is a **star schema**: dimension tables describe things (countries, years, dates, OPEC periods, events) and fact tables hold measurements (trade, production, indicators, prices). Dimensions filter facts in one direction.

### Tables

| Table | Type | Grain |
|---|---|---|
| `Dim_Country` | Dimension | One row per country or territory |
| `Dim_Year` | Dimension | One row per year, 1990-2025 |
| `Dim_Date` | Dimension (created in Power BI) | One row per calendar day, 1990-2025 |
| `Dim_OPEC_Members` | Dimension | One row per country and membership period |
| `Dim_Geopolitical_Events` | Dimension | One row per event |
| `Fact_Trade` | Fact | Country and year |
| `Fact_Production` | Fact | Country (or historical entity) and year |
| `Fact_Economic_Indicators` | Fact | Country and year |
| `Fact_Oil_Prices` | Fact | Date |
| `Trade Flow` | Disconnected helper (created in Power BI) | Two rows: Exports, Imports |

### Relationships

All relationships are many-to-one and single direction, from the dimension to the fact (11 in total).

| One side | Many side | Key |
|---|---|---|
| `Dim_Country` | `Fact_Trade`, `Fact_Production`, `Fact_Economic_Indicators`, `Dim_OPEC_Members`, `Dim_Geopolitical_Events` | `Country_ISO` |
| `Dim_Year` | `Fact_Trade`, `Fact_Production`, `Fact_Economic_Indicators`, `Dim_Date` | `Year` |
| `Dim_Date` | `Fact_Oil_Prices`, `Dim_Geopolitical_Events` | `Date` |

Facts do not join to each other. They meet through the shared dimensions (country and year). In SQL, two facts with the same grain (country and year) can be joined on both keys, which is how export value as a percentage of GDP is checked.

### Keys and grain rules

- `Country_ISO` is the only join key between country tables. Names differ between sources (for example "USA" in the trade data and "United States" in the country table), so names are display labels only.
- The grain of each table is checked before it is used: the primary key must be unique, and a join is only made on matching grain.
- `Fact_Production` has no foreign key to `Dim_Country`, on purpose: six dissolved entities (such as Former U.S.S.R.) have no ISO code and stay in the production history.
- `Dim_Year` is a year spine. It lets queries and visuals see missing years instead of comparing years that are not adjacent.

## Design decisions

| Decision | Reason |
|---|---|
| Star schema with dimension-to-fact, single-direction relationships | Predictable filtering; no many-to-many relationships, no row multiplication |
| One production indicator (crude oil including lease condensate) | Keeps the series comparable |
| Brent and WTI both kept | They are different benchmarks |
| Missing is NULL, never 0 | A zero would be read as "no trade"; a blank can mean "not reported" |
| No inferring exports from imports | Not supported by the data; the dashboard shows only what each country reported |
| Totals are sums of reporting countries | The set of reporting countries changes by year (exporters: 16 in 1990, 108 in 2015, 73 in 2025); a like-for-like check was done for 2015 and 2023 |
| Full history kept in tables, 1990-2025 applied in filters and measures | Old data stays available for context and validation |
| Weights kept with a plausibility flag | The correct value is unknown; weights are used for data-quality evidence and are not shown on any page |
| UAE values kept as reported and footnoted | The cause of the 2019 jump is not established |
| Read-only MySQL user for Power BI | Least privilege; credentials never committed |

## Power BI model details

- **Import mode:** the 8 MySQL tables are loaded into the model. Power BI connects to the local server `127.0.0.1:3306`, database `oil_market_intelligence`, with a user that can only read.
- **`Dim_Date`:** a calculated calendar table (1990-01-01 to 2025-12-31), marked as the date table. Price rows after 2025-12-31 have no match, so price measures are capped at 2025-12-31.
- **`Trade Flow`:** a disconnected table. A slicer on it feeds a `SWITCH` measure, so one Top 10 chart can show exports or imports.
- **OPEC status as a calculated column:** `Dim_OPEC_Members` filters in one direction only and membership depends on the year, so each production row is classified by comparing its year with the member's `Start_Year` and `End_Year`. A second line uses the 12 countries with `End_Year` 2025 for every year, which separates membership changes from production changes.
- **Per-year measures return blank unless exactly one year is selected:** some fact tables contain years outside `Dim_Year`. Without this guard a "(Blank)" group would add up a rate (barrels per day) across many years.
- **Axes:** charts where a series can have missing years (country level) use a Categorical axis so gaps stay visible; world totals, coverage counts and annual prices use a Continuous axis.
- **Daily Brent chart:** uses the date column of the price table with a plain average measure and a filter up to 2025-12-31. With `Dim_Date` as the axis the line was drawn out of order; the cause was not established, so the documented setup is the one that was tested.
- **Events:** linked to prices by date only. Brent around an event is the price on the last priced day on or before the event date and on or before 30 days later. These columns are descriptive and are not evidence that an event caused a price move.

## Dashboard pages

| Page | Question it answers |
|---|---|
| Executive Overview | How much did reporting countries export and import in a year, and who are the top ten? |
| Global Trade Over Time | How do reporting-country totals and the number of reporting countries change from 1990 to 2025? |
| Production and Prices | How have world crude production and annual Brent and WTI prices moved? |
| Country Analysis | For one country, how do trade, production, GDP per capita and population compare over time? |
| OPEC | What share of world production comes from OPEC members, year by year? |
| Economic Context | Which reporting countries have the largest oil export value relative to GDP? |
| Geopolitical Events | What were Brent prices around the date of each selected event? |

All pages share one theme (`dashboard/gomi_theme.json`), one layout grid (title top left, selectors top right, visuals in a grid, a note at the bottom) and a note that states the limits of the data on the page.

## Quality assurance

| Stage | What is checked |
|---|---|
| Python | Row counts, duplicate keys, negative values, countries and year range after each build |
| MySQL | Row counts, duplicate keys, orphan keys and value ranges in a read-only validation script |
| Dashboard | After a clean start (Power BI closed, reopened, refreshed), values on every page were compared with independent SQL queries; no mismatch was found. These are spot checks of selected years, countries and rows, not every cell |

## Security

No credentials are stored in this repository. The Power BI connection uses a read-only MySQL user whose password is set locally. The README shows only a placeholder.

## Not included and not done

- The raw data files and the Power BI file are not in the repository.
- The OPEC and events tables, the year table and the MySQL load are manual steps, not part of `scripts/run_pipeline.py`.
- OPEC membership dates were compared with secondary public sources, not with opec.org itself.
- No weight measure is used on any page.
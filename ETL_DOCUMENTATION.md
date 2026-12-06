# ETL Documentation

This document explains how the raw data becomes the tables used by the dashboard: **Extract, Audit, Clean, Transform, Validate, Load**. It describes the scripts, the order in which to run them, the rules applied, and the problems found and fixed along the way.

## Principles

- **Raw data is never changed.** `data/raw/` is read-only source data. Every change happens in a script or notebook and is written to a new file.
- **Audit before cleaning.** Each dataset was inspected (rows, columns, types, missing values, duplicates, key columns, grain, units) before any cleaning decision.
- **One join key.** `Country_ISO` is the only key used to join country data. Country names are display labels only.
- **Missing is NULL, never 0.** No value is invented, and exports are never inferred from imports.
- **Full history is kept.** The 1990-2025 window is applied in filters and measures, not by deleting rows.
- **Validate at every stage.** Python checks after building, SQL checks after loading, and a final comparison between the dashboard and independent SQL queries.

## Pipeline overview

```
data/raw/  ->  Python (Pandas) scripts  ->  data/processed/*.csv  ->  MySQL (oil_market_intelligence)  ->  Power BI
 extract         audit, clean, transform          validate (Python)       load, validate (SQL)               report
```

| Stage | Where | What happens |
|---|---|---|
| Extract | `scripts/common.py`, `build_*.py` | Read raw CSV files with the right encoding and header handling |
| Audit | notebooks | Inspect structure, keys, duplicates, units |
| Clean and transform | `scripts/build_*.py` | Remove aggregates, reshape, standardise, flag, write processed CSV files |
| Validate (Python) | `scripts/run_pipeline.py` | Print row counts, duplicate and negative-value checks |
| Load | `sql/01_create_tables.sql`, `sql/02_load_data.sql` | Create tables and load the processed CSV files |
| Validate (SQL) | `sql/03_validation_queries.sql` | Counts, duplicate keys, orphan keys, ranges |
| Report | Power BI | Import the 8 tables, build the model and measures |

## Scripts

| File | Purpose |
|---|---|
| `scripts/common.py` | Shared helpers and the dictionaries used to map names and codes (ISO mapping groups, trade name fixes) |
| `scripts/build_dim_country.py` | Builds `Dim_Country` from World Bank metadata plus 16 hand-added territories |
| `scripts/build_fact_trade.py` | Builds `Fact_Trade` from the UN Comtrade files (function `build_fact_trade()`) |
| `scripts/build_fact_production.py` | Builds `Fact_Production` from the EIA file |
| `scripts/build_fact_economic.py` | Builds `Fact_Economic_Indicators` from the World Bank files |
| `scripts/build_fact_prices.py` | Builds `Fact_Oil_Prices` from the FRED files |
| `scripts/run_pipeline.py` | Runs the five builds above (about 0.7 seconds) and prints validation checks |
| `scripts/load_dim_opec_geo.py` | Script for the OPEC and events tables |

The OPEC and events tables were prepared in the notebook `notebooks/gdp_per_capita_population_opecc_geope.ipynb`. `run_pipeline.py` does not rebuild them, does not create `Dim_Year`, and does not load MySQL.

## 1. Extract

| Source | How it is read |
|---|---|
| All CSV files | Encoding `utf-8-sig`, with `latin-1` as fallback (one file was not UTF-8) |
| UN Comtrade (17 files) | `index_col=False`: each row has 48 fields but the header has 47 columns, so without it the columns shift |
| EIA | `skiprows=1` (a title row comes before the header); country names carry leading spaces and are stripped |
| World Bank indicators | `skiprows=4` (four metadata lines before the header) |
| FRED | Plain CSV (`observation_date` and the series code) |

## 2. Audit

For each dataset the audit recorded file type, rows, columns, data types, date range, missing values, duplicates, unique countries, years and products, units, sample rows, candidate keys and the grain. Findings that changed the design:

- Trade files hold both exports and imports (flow code X or M), one row per reporter, year and flow, with partner "World". The earlier export-only file also contained import rows by mistake and was replaced.
- The original cleaned trade file had 886 duplicate country-year pairs, caused by the mixed rows.
- Aggregates are mixed with countries in several files (regions, income groups, trade groupings). Name-based detection wrongly flagged real countries, so a blank World Bank `Region` is used as the rule for "aggregate".
- Production includes dissolved entities with no ISO code.

## 3. Clean and transform, by table

### Fact_Trade
1. Load the 17 files: 7,143 rows, unique on reporter, year and flow.
2. Exclude aggregate reporters (S19, SCG, ZA1): 7,085 rows.
3. Keep and rename columns; pivot to one row per country and year with value and weight for each flow (sum when aggregating).
4. Standardise names for territorial changes (Germany, Belgium, Sudan).
5. Convert a weight of 0 next to a positive value to NULL (321 export and 450 import cells).
6. Add the weight plausibility flags: USD per tonne between 50 and 2,000 is "Plausible", a missing weight is "Not reported", anything else is "Implausible". The flags are not shown on the dashboard; they are kept as data-quality evidence.
7. Result: 4,434 rows, 9 columns, no duplicate keys, no negative values, 197 countries, 1990-2025.

### Fact_Production
Skip the title row, mark country rows and carry the country name forward, melt the year columns to rows, convert to numbers (invalid becomes missing), keep the crude oil including lease condensate indicator, drop the "World" row, map names to ISO codes through the World Bank names plus manual dictionaries. Six dissolved entities keep no ISO code and are marked "Historical/Dissolved". Result: 6,646 rows, 1973-2025, no negative values.

### Fact_Economic_Indicators
Melt GDP, GDP per capita and population to long format, keep only codes with a non-blank Region, and merge on country code and year. Result: 14,075 rows, 217 countries, 1960-2024. (An earlier version had 17,195 rows because aggregates were included again.)

### Fact_Oil_Prices
Merge Brent and WTI on date. Days without a price stay empty. Result: 9,520 rows, 1990-01-02 to 2026-06-29.

### Dim_Country
World Bank metadata rows with a non-blank Region (217), plus 16 territories added by hand. Blank region and income group become NULL. Result: 233 rows.

### Dim_OPEC_Members and Dim_Geopolitical_Events
Prepared in a notebook. `Is_Current_Member` is TRUE when `End_Year` is 2025. In the events table the region "United States" was recoded to "North America", the country columns allow NULL, and `Impact_Score` was derived (Strong = 2, Moderate = 1). `Is_Current_Member` and `Impact_Score` are not used by any dashboard measure or visual; they are kept so the tables stay complete.

### Dim_Year
Created in SQL (`sql/01_create_tables.sql`) with a recursive query: 1990-2025, 36 rows. It lets year-over-year queries see gaps instead of comparing non-adjacent years.

## 4. Validate (Python)

`run_pipeline.py` prints, for the rebuilt tables, row counts, duplicate-key checks, negative-value checks, the number of countries and the year range. Expected for `Fact_Trade`: (4434, 9), 0 duplicates, 0 negatives, 197 countries, 1990-2025.

## 5. Load into MySQL

1. Create the tables: `sql/01_create_tables.sql`.
2. Copy the processed CSV files to MySQL's allowed upload folder (on Windows, `C:\ProgramData\MySQL\MySQL Server 8.0\Uploads\`), for example:

```
python -c "import shutil; shutil.copy(r'data\processed\Fact_Trade.csv', r'C:\ProgramData\MySQL\MySQL Server 8.0\Uploads\Fact_Trade.csv')"
```

3. Load the data: `sql/02_load_data.sql`. Rules used in the load:
   - Load `Dim_Country` first (the other tables point to it).
   - Use `LINES TERMINATED BY '\r\n'` for the Windows CSV files.
   - Read numeric and nullable columns into a variable and convert with `NULLIF(@var, '')`, so blanks become NULL.
   - `TRUNCATE` each table before its load; for `Dim_Country` switch foreign key checks off and on around the truncate.
   - The OPEC flag is converted from the text "True" with a CASE expression.
4. Expected row counts: `Dim_Country` 233, `Fact_Trade` 4,434, `Fact_Production` 6,646, `Fact_Economic_Indicators` 14,075, `Fact_Oil_Prices` 9,520, `Dim_OPEC_Members` 19, `Dim_Geopolitical_Events` 26, `Dim_Year` 36.

**Warning:** do not run `01_create_tables.sql` or `02_load_data.sql` on a database that already holds data. The first fails because the tables exist; the second empties them.

### Post-load corrections
A few fixes were applied in SQL and logged in `sql/05_data_quality_correction.sql`, which is a history of one-time fixes and must not be run from top to bottom:
- blank text in `Region` and `Income_Group` converted to NULL;
- a hidden carriage return in `Entity_Type` removed.

## 6. Validate (SQL)

`sql/03_validation_queries.sql` is a read-only suite: A row counts, B duplicate keys, C orphan keys, D value ranges, E further checks. All checks passed. `sql/04_analytical_queries.sql` holds 15 analytical queries, and `sql/06_scratch_checks.sql` holds the queries used to compare the dashboard with the database.

After the dashboard was built, every page was re-validated after a clean start: independent SQL queries were compared with the Power BI values, with no mismatch found. These were spot checks of selected years, countries and rows.

## 7. Order of execution

1. Put the raw files in `data/raw/` (not in this repository).
2. `python scripts/run_pipeline.py`
3. Prepare the OPEC and events tables (notebook or script).
4. `sql/01_create_tables.sql`, then copy the CSV files, then `sql/02_load_data.sql`.
5. `sql/03_validation_queries.sql`
6. Connect Power BI to MySQL with a read-only user.

## 8. Problems found and how they were fixed

| Problem | Cause | Fix |
|---|---|---|
| Trade columns shifted | 48 fields per row, 47 header columns | `index_col=False` |
| `UnicodeDecodeError` | A file not saved as UTF-8 | `utf-8-sig`, then `latin-1` |
| Duplicate country-year pairs in the old trade file | Import rows mixed in | Re-download combined files and rebuild `Fact_Trade` |
| Real countries flagged as aggregates | Name keyword matching | Blank World Bank `Region` means aggregate |
| EIA read as one column | Title row and leading spaces | `skiprows=1` and strip names |
| World Bank `ParserError` | Four metadata lines | `skiprows=4` |
| 17,195 economic rows | Aggregates included again | Keep only non-blank Region: 14,075 rows |
| Weights of 0 beside large values | A missing weight stored as 0 | Convert to NULL |
| MySQL error 1366 | Blank text, `\r` and "True" in numeric or boolean columns | `NULLIF(@var, '')`, `'\r\n'`, CASE |
| MySQL error 1062 (duplicate entry) | Only the load ran, not the truncate | Run `TRUNCATE`, check the table is empty, then load |
| MySQL errors 1050, 1146, 1175 | Table already exists, old table names, safe-update mode | Check the database state; add a `WHERE` that matches rows |
| Year-over-year `LAG()` compared non-adjacent years | Missing rows | `Dim_Year` year spine with a LEFT JOIN |

## 9. Design decisions

| Decision | Reason |
|---|---|
| `Country_ISO` as the single join key | Names differ between sources ("USA" or "United States") |
| Historical entities stay in `Fact_Production` without a foreign key | Dropping them would remove 17-20% of world production around 1990 |
| Weights kept with a plausibility flag instead of being corrected | The correct value is unknown; about 13% of export weights and 18% of import weights are flagged "Implausible" |
| One production indicator (crude including lease condensate) | Keeps the series comparable |
| Brent and WTI both kept | They are different benchmarks |
| UAE values kept as reported and footnoted | The cause of the 2019 jump was not established |

## 10. Known gaps

- `run_pipeline.py` was not re-run and checked after the last change to the weight flags.
- OPEC and events tables are not part of `run_pipeline.py`, and `Dim_Year` and the MySQL load are manual steps.
- The raw data is not in the repository, so the pipeline cannot be run without downloading the sources again.
- Two dates with no Brent price on a weekday (2014-11-27 and 2020-04-10) were not investigated.
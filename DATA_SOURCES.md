# Data Sources

This document describes where each dataset in the Global Oil Market Intelligence project comes from, what was used from it, and how it was handled. Raw files are **not** stored in this repository; the processed tables in `data/processed/` are.

Analysis period: **1990-2025**. Older rows are kept in the database for context and applied through filters, never deleted.

## Summary

| # | Source | Raw location (local only) | Used for | Period in raw file | Unit |
|---|---|---|---|---|---|
| 1 | UN Comtrade | `data/raw/un_comtrade/` | `Fact_Trade` | 1990-2025 | USD (trade value), kg (net weight) |
| 2 | U.S. Energy Information Administration (EIA) | `data/raw/eia/oil_production.csv` | `Fact_Production` | 1973-2025 | thousand barrels per day |
| 3 | FRED (series from EIA) | `data/raw/fred/` | `Fact_Oil_Prices` | 1990-01-02 to 2026-06-29 | USD per barrel, daily |
| 4 | World Bank | `data/raw/world bank/` | `Fact_Economic_Indicators`, `Dim_Country` | 1960-2024 | current USD, people |
| 5 | Hand-built by the author | `data/raw/manual/` | `Dim_OPEC_Members`, `Dim_Geopolitical_Events` | 1990-2025 | not applicable |

## 1. UN Comtrade: crude oil trade

- **Publisher:** United Nations Statistics Division, UN Comtrade database.
- **Product:** HS 2709, crude petroleum oils.
- **Raw files:** 17 files named `oil_trade_<period>.csv`, covering 1990-1994, 1995-1998, 1999-2002, 2003-2006, 2007-2010, 2011-2014, 2015-2016, 2017-2018, 2019-2020, 2021-2022, 2023-2024 and 2025. Each file holds both import and export records.
- **Structure of a raw record:** one row per reporting country, year and trade flow, with partner "World".
  - Reporter: the country that reports the trade to the UN.
  - Partner: the trading partner; only "World" (the total) is used, so no partner-level analysis is possible.
  - Trade flow: `flowCode` X = export, M = import.
  - Columns used: `reporterISO`, `reporterDesc`, `refYear`, `flowCode`, `primaryValue`, `netWgt`.
- **Grain after processing:** one row per country and year (`Country_ISO`, `Year`) in `Fact_Trade`, with both flows side by side.
- **Handling:**
  - Raw rows are unique on reporter, year and flow (7,143 rows).
  - Aggregate reporters (S19, SCG, ZA1) were excluded (7,085 rows).
  - Rows were pivoted to import and export columns for value and weight.
  - Names of countries with territorial changes (Germany, Belgium, Sudan) were standardised.
  - A missing weight stored as 0 next to a positive value was converted to NULL (321 export and 450 import cells).
  - Net weight is kept for quality checks only; no dashboard page shows weight, and value in USD is the only trade amount shown. Rows where value and weight are inconsistent (outside USD 50-2,000 per tonne, an analyst-chosen range) are flagged "Implausible".
  - Six reporters not found in the World Bank country list (AIA, COK, MSR, MTQ, MYT, WLF) are kept but cannot be joined to GDP or population.
- **Known limitations:**
  - Data are reported by each country; a blank can mean "not reported" or "no flow". Exports are never inferred from imports.
  - The reporting countries change by year, so totals are sums of reporting countries, not world totals.
  - Several large producers have no export value in some years (for example no 2023 export value for the six largest producers).
  - `primaryValue` is assumed to be nominal USD; this was not explicitly verified.
  - Net weight (`netWgt`) was verified as kilograms by a density check.
  - Export values for the United Arab Emirates rise sharply from 2019 while production does not rise by the same amount; the cause is not established.

## 2. EIA: crude oil production

- **Publisher:** U.S. Energy Information Administration, international data.
- **Raw file:** `data/raw/eia/oil_production.csv`, wide format (one column per year, 1973-2025).
- **Indicator used:** crude oil including lease condensate, in thousand barrels per day (`Mb/d` in the file).
- **Structure of the raw file:** a title row, then a header row; each country appears as a block (a country row, a "Production" label row, then indicator rows). The file is read by skipping the title row and carrying the country name forward.
- **Grain after processing:** one row per country and year in `Fact_Production` (country name and year; ISO code added where one exists).
- **Handling:**
  - Years were melted from wide to long and converted to numbers (invalid values become missing).
  - The "World" row was dropped (it would double count).
  - ISO codes were mapped through World Bank country names plus manual dictionaries.
  - Six dissolved entities with no ISO code (Former U.S.S.R., Former Yugoslavia, Former Serbia and Montenegro, Netherlands Antilles, U.S. Pacific Islands, Wake Island) are kept in the production history and marked as historical entities.
- **Known limitations:**
  - Production is a rate (thousand barrels per day) and must never be added across years.
  - Historical entities were about 17-20% of world production in 1989-1991, so world totals before 1992 depend on how they are counted.
  - Whether the latest-year figures are preliminary was not checked.

## 3. FRED: Brent and WTI prices

- **Publisher:** Federal Reserve Bank of St. Louis (FRED). The underlying data source is the U.S. Energy Information Administration.
- **Series:**
  - `DCOILBRENTEU`: Crude Oil Prices: Brent - Europe
  - `DCOILWTICO`: West Texas Intermediate (WTI) crude oil price
- **Raw files:** `data/raw/fred/brent_oil_prices.csv` and `data/raw/fred/wti_oil_prices.csv`, columns `observation_date` and the series code.
- **Frequency and unit:** daily, dollars per barrel, not seasonally adjusted (nominal, not adjusted for inflation).
- **Coverage:** 9,520 rows each, 1990-01-02 to 2026-06-29, with identical dates.
- **Grain after processing:** one row per date in `Fact_Oil_Prices`, with both prices side by side.
- **Handling:** the two series were merged on date. Days without a price (weekends and some holidays) stay empty and are not filled. The negative WTI price on 2020-04-20 (-36.98) is real and is kept.
- **Known limitations:**
  - Dashboard measures stop at 2025-12-31, so the 2026 rows are in the table but not shown.
  - The causes of two dates with no Brent price on a weekday (2014-11-27 and 2020-04-10) were not checked.
  - FRED shows copyright information in each series' notes; those notes should be read before redistributing the series.

## 4. World Bank: GDP, GDP per capita, population, country metadata

- **Publisher:** The World Bank, World Bank Open Data.
- **Indicators:**
  - GDP (current US$), code `NY.GDP.MKTP.CD`
  - GDP per capita (current US$), code `NY.GDP.PCAP.CD`
  - Population, total, code `SP.POP.TOTL`
  - Country metadata (region, income group)
- **Raw files:** `gdp.csv`, `gdp_per_capita.csv`, `population.csv`, `country_metadata.csv` and indicator metadata files in `data/raw/world bank/`. Indicator files have 4 metadata lines before the header and years 1960-2025 (data to 2024).
- **Grain after processing:** one row per country and year in `Fact_Economic_Indicators`; one row per country in `Dim_Country`.
- **Handling:**
  - Aggregates (regions, income groups) have a blank Region in the metadata and were removed; 217 countries remain, plus 16 territories added by hand to `Dim_Country` (233 rows).
  - The three indicators were melted to long format and merged on country code and year.
  - Blank region and income group values are stored as NULL. Ethiopia (ETH) and Venezuela (VEN) have no income group in the raw metadata.
- **Known limitations:**
  - GDP data ends in 2024, so GDP-based visuals have no 2025 values.
  - GDP and GDP per capita are in current US dollars, not adjusted for inflation.
  - Region values of the 16 hand-added territories come from general knowledge, not from a source.
- **Licence:** World Bank datasets are published under CC BY 4.0 unless a dataset states otherwise; attribution is required.

## 5. Hand-built files

### OPEC membership (`opec_members.csv`)
- **Built by:** the author.
- **Structure:** one row per country and membership period (19 rows); a country that left and rejoined has two rows (Ecuador, Gabon, Indonesia).
- **Rule:** `End_Year` is the last calendar year as a member (inclusive). The 12 countries with `End_Year` 2025 were members at the end of the data period.
- **Check done:** the 19 rows were compared with secondary public sources (Britannica, news agencies and a Ballotpedia list that cites the OPEC Member Countries page). opec.org itself was not opened.
- **Limitation:** the UAE announced its exit from OPEC effective 1 May 2026, after the data period, so "current 12 members" in this project means the 12 members at the end of 2025.

### Geopolitical events (`geopolitical_events.csv`)
- **Built by:** the author. 26 events from 1990-08-02 to 2025-06-13 (Event 26, the Twelve-Day War, cites the Congressional Research Service).
- **Fields:** event name, date, category, region, direction and strength labels, a short description and a primary source.
- **Limitations:** events were selected by hand; direction (Bullish or Bearish) and strength labels are analyst judgments, not measured effects. Only two events carry a country code, so events are linked to prices by date only. Brent prices are shown around event dates and are not evidence that an event caused a price move.

## Data lineage

| Raw source | Script or notebook | Processed table | MySQL table |
|---|---|---|---|
| UN Comtrade | `scripts/build_fact_trade.py` | `Fact_Trade.csv` | `Fact_Trade` |
| EIA | `scripts/build_fact_production.py` | `Fact_Production.csv` | `Fact_Production` |
| World Bank | `scripts/build_fact_economic.py` | `Fact_Economic_Indicators.csv` | `Fact_Economic_Indicators` |
| World Bank | `scripts/build_dim_country.py` | `Dim_Country.csv` | `Dim_Country` |
| FRED | `scripts/build_fact_prices.py` | `Fact_Oil_Prices.csv` | `Fact_Oil_Prices` |
| Hand-built OPEC and events files | notebook `gdp_per_capita_population_opecc_geope.ipynb` | `Dim_OPEC_Members.csv`, `Dim_Geopolitical_Events.csv` | `Dim_OPEC_Members`, `Dim_Geopolitical_Events` |
| (created in SQL) | `sql/01_create_tables.sql` | not applicable | `Dim_Year` (1990-2025) |

`scripts/run_pipeline.py` rebuilds `Dim_Country` and the four fact tables and prints validation checks. The `data/processed/` folder also holds earlier copies of some tables (for example `gdp_clean.csv`, `oil_trade_country_year.csv`) that are not used by the final model.

## Terms of use

Each source has its own terms of use. Please read the current terms before reusing or redistributing any data.

| Source | What was found when this project was documented |
|---|---|
| World Bank | CC BY 4.0 by default; attribution required |
| EIA | U.S. Government work in the public domain; credit requested |
| FRED | Source and FRED must be cited; check each series' notes for copyright |
| UN Comtrade | Subject to UN Comtrade terms of use; the documents found were older and said redistribution requires permission, so the current terms should be checked |

The processed trade table in this repository contains values derived from UN Comtrade.
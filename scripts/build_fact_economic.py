"""
build_fact_economic.py
Builds Fact_Economic_Indicators.csv by merging GDP, GDP per capita,
and Population - all three share the same grain (Country_ISO, Year).
Logic validated interactively in Phase 2-3.
"""

import pandas as pd
from common import RAW, PROCESSED, read_file


def get_real_country_codes():
    """World Bank aggregates (regions, income groups) have a blank Region;
    real countries always have one populated. Validated method from Phase 2."""
    meta, note = read_file(RAW / "world bank" / "country_metadata.csv")
    if meta is None:
        raise RuntimeError(f"Failed to read country_metadata.csv: {note}")
    return set(meta.loc[meta["Region"].notna(), "Country Code"])


def melt_world_bank_file(filename, value_name, real_country_codes):
    raw, note = read_file(RAW / "world bank" / filename, skiprows=4)
    if raw is None:
        raise RuntimeError(f"Failed to read {filename}: {note}")

    year_cols = [c for c in raw.columns if c.strip().isdigit()]
    long_df = raw.melt(
        id_vars=["Country Name", "Country Code"],
        value_vars=year_cols,
        var_name="Year",
        value_name=value_name,
    ).rename(columns={"Country Name": "Country", "Country Code": "Country_ISO"})

    long_df["Year"] = long_df["Year"].astype(int)
    long_df = long_df.dropna(subset=[value_name])

    # Exclude World Bank aggregates (Region-based check, validated Phase 2)
    long_df = long_df[long_df["Country_ISO"].isin(real_country_codes)]

    return long_df[["Country_ISO", "Year", value_name]]


def build_fact_economic():
    real_country_codes = get_real_country_codes()

    gdp = melt_world_bank_file("gdp.csv", "GDP_USD", real_country_codes)
    gdppc = melt_world_bank_file("gdp_per_capita.csv", "GDP_Per_Capita_USD", real_country_codes)
    pop = melt_world_bank_file("population.csv", "Population", real_country_codes)

    fact_economic = gdp.merge(gdppc, on=["Country_ISO", "Year"], how="outer") \
                        .merge(pop, on=["Country_ISO", "Year"], how="outer")
    return fact_economic


def validate(fact_economic):
    print("Shape:", fact_economic.shape)
    print("Duplicate (Country_ISO, Year):", fact_economic.duplicated(subset=["Country_ISO", "Year"]).sum())
    print("Year range:", fact_economic["Year"].min(), "-", fact_economic["Year"].max())
    print(fact_economic.isna().sum())
    print("Distinct countries:", fact_economic["Country_ISO"].nunique())


if __name__ == "__main__":
    fact_economic = build_fact_economic()
    validate(fact_economic)

    output_path = PROCESSED / "Fact_Economic_Indicators.csv"
    fact_economic.sort_values(["Country_ISO", "Year"]).to_csv(output_path, index=False)
    print(f"\nSaved to: {output_path}")
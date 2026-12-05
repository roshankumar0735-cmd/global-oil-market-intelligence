"""
build_fact_production.py
Builds Fact_Production.csv from the raw EIA oil_production.csv file.
Logic validated interactively in Phase 1-2 (notebooks/01_dataset_audit.ipynb).

Steps:
1. Parse EIA's wide-format file (title row, indentation-encoded hierarchy)
2. Forward-fill country names into the indicator rows beneath them
3. Melt years-as-columns into Year/Production rows
4. Filter to "Crude oil including lease condensate" only, exclude "World"
5. Map country names to ISO codes (3 groups: direct name-fix, manual
   territory codes, and dissolved entities with no ISO)
"""

import pandas as pd
from common import (
    RAW, PROCESSED, read_file,
    PRODUCTION_NAME_FIXES_A, PRODUCTION_MANUAL_ISO_B, PRODUCTION_DISSOLVED_ENTITIES,
)

TARGET_INDICATOR = "Crude oil including lease condensate (Mb/d)"


def parse_raw_production():
    raw, note = read_file(RAW / "eia" / "oil_production.csv", skiprows=1)
    if raw is None:
        raise RuntimeError(f"Failed to read oil_production.csv: {note}")

    # Identify country-name rows: blank API, and label isn't the literal
    # word "Production" (must strip whitespace first - the raw file has
    # "    Production" with leading spaces, which silently breaks a
    # direct "== 'Production'" comparison if not stripped)
    label_stripped = raw["Unnamed: 1"].str.strip()
    is_country_row = raw["API"].isna() & (label_stripped != "Production") & raw["Unnamed: 1"].notna()

    raw["Country"] = raw["Unnamed: 1"].where(is_country_row)
    raw["Country"] = raw["Country"].ffill()

    # Keep only real data rows (API code present)
    data_rows = raw[raw["API"].notna()].copy()
    data_rows["Indicator"] = data_rows["Unnamed: 1"].str.strip()

    # Melt year columns into Year/Production rows
    year_columns = [c for c in data_rows.columns if c.isdigit()]
    long_df = data_rows.melt(
        id_vars=["Country", "API", "Indicator"],
        value_vars=year_columns,
        var_name="Year",
        value_name="Production",
    )
    long_df["Year"] = long_df["Year"].astype(int)
    long_df["Production"] = pd.to_numeric(long_df["Production"], errors="coerce")
    long_df = long_df.dropna(subset=["Production"])

    return long_df


def map_country_iso(prod_final, country_lookup):
    df = prod_final.copy()
    df["Country_lookup_name"] = df["Country"].replace(PRODUCTION_NAME_FIXES_A)

    df = df.merge(country_lookup, left_on="Country_lookup_name", right_on="WB_Name", how="left")

    for name, iso in PRODUCTION_MANUAL_ISO_B.items():
        mask = (df["Country"] == name) & (df["Country_ISO"].isna())
        df.loc[mask, "Country_ISO"] = iso

    df["Entity_Type"] = df["Country"].apply(
        lambda c: "Historical/Dissolved" if c in PRODUCTION_DISSOLVED_ENTITIES else "Current Country/Territory"
    )
    return df


def build_fact_production():
    long_df = parse_raw_production()

    # Filter: exclude "World", keep only the one chosen Indicator
    prod_final = long_df[
        (long_df["Country"] != "World") & (long_df["Indicator"] == TARGET_INDICATOR)
    ][["Country", "Year", "Production"]].rename(columns={"Production": "Crude_Oil_Production_Mb_d"})

    # Build the World Bank name/ISO lookup table
    meta, _ = read_file(RAW / "world bank" / "country_metadata.csv")
    country_lookup = meta.loc[meta["Region"].notna(), ["Country Code", "TableName"]].rename(
        columns={"Country Code": "Country_ISO", "TableName": "WB_Name"}
    )

    mapped = map_country_iso(prod_final, country_lookup)
    final = mapped[["Country", "Country_ISO", "Entity_Type", "Year", "Crude_Oil_Production_Mb_d"]]
    return final


def validate(fact_production):
    print("Shape:", fact_production.shape)
    print("Duplicate (Country, Year):", fact_production.duplicated(subset=["Country", "Year"]).sum())
    print("Year range:", fact_production["Year"].min(), "-", fact_production["Year"].max())
    print("Negative values:", (fact_production["Crude_Oil_Production_Mb_d"] < 0).sum())
    print("Distinct ISO-coded entities:", fact_production[fact_production["Country_ISO"].notna()]["Country_ISO"].nunique())
    print("Historical/Dissolved entities:", fact_production[fact_production["Entity_Type"] == "Historical/Dissolved"]["Country"].nunique())


if __name__ == "__main__":
    fact_production = build_fact_production()
    validate(fact_production)

    output_path = PROCESSED / "Fact_Production.csv"
    fact_production.sort_values(["Country", "Year"]).to_csv(output_path, index=False)
    print(f"\nSaved to: {output_path}")
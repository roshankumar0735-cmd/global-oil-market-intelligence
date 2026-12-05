"""
build_dim_country.py
Builds Dim_Country.csv from World Bank's country_metadata.csv,
extended with manually-researched territories not covered by World Bank.
Logic validated interactively in notebooks/02_data_modeling.ipynb (Phase 3).
"""

import pandas as pd
from common import RAW, PROCESSED, read_file, DIM_COUNTRY_TERRITORY_ADDITIONS


def build_dim_country():
    # Load World Bank's country reference file
    meta, note = read_file(RAW / "world bank" / "country_metadata.csv")
    if meta is None:
        raise RuntimeError(f"Failed to read country_metadata.csv: {note}")

    # Real countries only - a populated Region means it's a real country,
    # not an aggregate (confirmed method from Phase 1/2 audits)
    dim_country = meta.loc[
        meta["Region"].notna(),
        ["Country Code", "TableName", "Region", "IncomeGroup"]
    ].copy()

    dim_country = dim_country.rename(columns={
        "Country Code": "Country_ISO",
        "TableName": "Country_Name",
        "IncomeGroup": "Income_Group",
    })
    dim_country["Entity_Type"] = "Current Country"

    # Add the 16 territories we manually researched and ISO-mapped
    territory_df = pd.DataFrame(DIM_COUNTRY_TERRITORY_ADDITIONS)
    dim_country = pd.concat([dim_country, territory_df], ignore_index=True)

    return dim_country


def validate(dim_country):
    """Prints the same checks we ran interactively, so a human can confirm
    the script output matches what we already verified in the notebook."""
    print("Shape:", dim_country.shape)
    print("Duplicate Country_ISO:", dim_country["Country_ISO"].duplicated().sum())
    print(dim_country["Entity_Type"].value_counts())


if __name__ == "__main__":
    dim_country = build_dim_country()
    validate(dim_country)

    output_path = PROCESSED / "Dim_Country.csv"
    dim_country.to_csv(output_path, index=False)
    print(f"\nSaved to: {output_path}")
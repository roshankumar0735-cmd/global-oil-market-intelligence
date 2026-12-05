"""
build_fact_trade.py
Builds Fact_Trade.csv from the 17 raw UN Comtrade oil_trade_*.csv files.
Logic validated interactively across Phase 1-2 (notebooks/01_dataset_audit.ipynb).

Steps:
1. Load and combine all 17 raw files (index_col=False prevents column shift)
2. Exclude 3 known non-country aggregate reporter codes
3. Pivot flowCode (Export/Import) into separate value/weight columns
4. Standardize 3 territorial-discontinuity country names
"""

import pandas as pd
import numpy as np
from common import RAW, PROCESSED, read_file, TRADE_AGGREGATE_CODES, TRADE_NAME_FIXES


def load_raw_trade_files():
    all_rows = []
    for p in sorted((RAW / "un_comtrade").glob("oil_trade_*.csv")):
        df, note = read_file(p)
        if df is None:
            print(f"WARNING: failed to read {p.name}: {note}")
            continue
        all_rows.append(df)

    if not all_rows:
        raise RuntimeError("No oil_trade_*.csv files found in data/raw/un_comtrade/")

    combined = pd.concat(all_rows, ignore_index=True)
    return combined


def build_fact_trade():
    trade_raw = load_raw_trade_files()
    print("Rows before exclusions:", len(trade_raw))

    # Exclude known non-country aggregates (S19, SCG, ZA1)
    trade = trade_raw[~trade_raw["reporterISO"].isin(TRADE_AGGREGATE_CODES)].copy()
    print("Rows after excluding aggregates:", len(trade))

    # Slim to the columns we need, rename for clarity
    trade_slim = trade[[
        "reporterISO", "reporterDesc", "refYear", "flowCode",
        "primaryValue", "netWgt"
    ]].rename(columns={
        "reporterISO": "Country_ISO",
        "reporterDesc": "Country",
        "refYear": "Year",
        "flowCode": "Flow",
        "primaryValue": "Value_USD",
        "netWgt": "Net_Weight_KG",
    })

    # Pivot Export(X)/Import(M) into separate columns
    trade_pivot = trade_slim.pivot_table(
        index=["Country", "Country_ISO", "Year"],
        columns="Flow",
        values=["Value_USD", "Net_Weight_KG"],
        aggfunc="sum"
    )
    trade_pivot.columns = [
        f"{ {'X': 'Export', 'M': 'Import'}[flow] }_{metric}"
        for metric, flow in trade_pivot.columns
    ]
    trade_pivot = trade_pivot.reset_index()

    # Standardize territorial-discontinuity names (Germany, Belgium, Sudan)
    trade_pivot["Country"] = trade_pivot["Country"].replace(TRADE_NAME_FIXES)

        # Zero weight next to a positive value = weight not reported -> NaN (not a real zero)
    for flow in ["Export", "Import"]:
        w = f"{flow}_Net_Weight_KG"
        v = f"{flow}_Value_USD"
        mask = (trade_pivot[w] == 0) & (trade_pivot[v] > 0)
        print(f"{flow}: zero-weight cells converted to NaN = {mask.sum()}")
        trade_pivot[w] = trade_pivot[w].mask(mask)
        
            # Weight plausibility flag: crude is roughly $100-$1,100/t, so $50-$2,000/t is "plausible"
    for flow in ["Export", "Import"]:
        w = f"{flow}_Net_Weight_KG"
        v = f"{flow}_Value_USD"
        usd_per_tonne = trade_pivot[v] / (trade_pivot[w] / 1000)
        trade_pivot[f"{flow}_Weight_Flag"] = np.select(
            [trade_pivot[w].isna(), usd_per_tonne.between(50, 2000)],
            ["Not reported", "Plausible"],
            default="Implausible",
        )
        print(f"\n{flow} weight flag counts:")
        print(trade_pivot[f"{flow}_Weight_Flag"].value_counts())

    return trade_pivot


def validate(fact_trade):
    print("\nShape:", fact_trade.shape)
    print("Duplicate (Country_ISO, Year):", fact_trade.duplicated(subset=["Country_ISO", "Year"]).sum())
    print("Year range:", fact_trade["Year"].min(), "-", fact_trade["Year"].max())
    print("Distinct countries:", fact_trade["Country_ISO"].nunique())
    numeric_cols = ["Export_Value_USD", "Import_Value_USD", "Export_Net_Weight_KG", "Import_Net_Weight_KG"]
    print("Negative values:", (fact_trade[numeric_cols] < 0).sum().sum())


if __name__ == "__main__":
    fact_trade = build_fact_trade()
    validate(fact_trade)

    output_path = PROCESSED / "Fact_Trade.csv"
    fact_trade.sort_values(["Country_ISO", "Year"]).to_csv(output_path, index=False)
    print(f"\nSaved to: {output_path}")
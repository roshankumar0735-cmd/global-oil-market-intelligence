"""
build_fact_prices.py
Builds Fact_Oil_Prices.csv by merging Brent and WTI daily prices
(FRED series DCOILBRENTEU and DCOILWTICO, both confirmed USD per barrel).
Logic validated interactively in Phase 2-3.
"""

import pandas as pd
from common import RAW, PROCESSED, read_file


def build_fact_prices():
    brent_raw, note1 = read_file(RAW / "fred" / "brent_oil_prices.csv")
    wti_raw, note2 = read_file(RAW / "fred" / "wti_oil_prices.csv")

    if brent_raw is None:
        raise RuntimeError(f"Failed to read brent_oil_prices.csv: {note1}")
    if wti_raw is None:
        raise RuntimeError(f"Failed to read wti_oil_prices.csv: {note2}")

    brent = brent_raw.rename(columns={
        "observation_date": "Date",
        "DCOILBRENTEU": "Brent_Price_USD_Per_Barrel",
    })
    wti = wti_raw.rename(columns={
        "observation_date": "Date",
        "DCOILWTICO": "WTI_Price_USD_Per_Barrel",
    })

    fact_prices = brent.merge(wti, on="Date", how="outer")
    return fact_prices


def validate(fact_prices):
    print("Shape:", fact_prices.shape)
    print("Duplicate Date:", fact_prices.duplicated(subset=["Date"]).sum())
    print("Date range:", fact_prices["Date"].min(), "-", fact_prices["Date"].max())


if __name__ == "__main__":
    fact_prices = build_fact_prices()
    validate(fact_prices)

    output_path = PROCESSED / "Fact_Oil_Prices.csv"
    fact_prices.sort_values("Date").to_csv(output_path, index=False)
    print(f"\nSaved to: {output_path}")
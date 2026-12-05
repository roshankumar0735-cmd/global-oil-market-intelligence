"""
run_pipeline.py
Runs the full ETL pipeline end-to-end: rebuilds every table in
data/processed/ from raw source files, in dependency order.

Usage:
    python scripts/run_pipeline.py
"""

import time
import build_dim_country
import build_fact_trade
import build_fact_production
import build_fact_economic
import build_fact_prices


def run_step(name, build_fn, validate_fn, save_path):
    print("=" * 70)
    print(f"BUILDING: {name}")
    print("=" * 70)
    start = time.time()

    df = build_fn()
    validate_fn(df)

    df.to_csv(save_path, index=False)
    elapsed = time.time() - start
    print(f"\nSaved to: {save_path}")
    print(f"Completed in {elapsed:.1f}s\n")
    return df


def main():
    pipeline_start = time.time()

    run_step(
        "Dim_Country",
        build_dim_country.build_dim_country,
        build_dim_country.validate,
        build_dim_country.PROCESSED / "Dim_Country.csv",
    )

    run_step(
        "Fact_Trade",
        build_fact_trade.build_fact_trade,
        build_fact_trade.validate,
        build_fact_trade.PROCESSED / "Fact_Trade.csv",
    )

    run_step(
        "Fact_Production",
        build_fact_production.build_fact_production,
        build_fact_production.validate,
        build_fact_production.PROCESSED / "Fact_Production.csv",
    )

    run_step(
        "Fact_Economic_Indicators",
        build_fact_economic.build_fact_economic,
        build_fact_economic.validate,
        build_fact_economic.PROCESSED / "Fact_Economic_Indicators.csv",
    )

    run_step(
        "Fact_Oil_Prices",
        build_fact_prices.build_fact_prices,
        build_fact_prices.validate,
        build_fact_prices.PROCESSED / "Fact_Oil_Prices.csv",
    )

    total = time.time() - pipeline_start
    print("=" * 70)
    print(f"PIPELINE COMPLETE — all 5 tables rebuilt in {total:.1f}s")
    print("=" * 70)


if __name__ == "__main__":
    main()
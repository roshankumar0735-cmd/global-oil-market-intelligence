"""
common.py
Shared setup used by every build_*.py script in this project:
- project paths
- safe file reader with encoding fallback
- shared constants (aggregate codes, name-fix mappings)
"""

from pathlib import Path
import pandas as pd

# ----------------------------------------------------------------------
# PROJECT PATHS
# ----------------------------------------------------------------------
# This file lives in scripts/, so the project root is one level up
PROJECT_ROOT = Path(__file__).resolve().parent.parent

RAW = PROJECT_ROOT / "data" / "raw"
CLEANED = PROJECT_ROOT / "data" / "cleaned"
PROCESSED = PROJECT_ROOT / "data" / "processed"


# ----------------------------------------------------------------------
# SAFE FILE READER (same logic validated throughout Phase 1-3)
# ----------------------------------------------------------------------
def read_file(path, nrows=None, skiprows=0):
    """
    Reads a CSV or Excel file safely, trying utf-8-sig first, then
    latin-1 if that fails. Always uses index_col=False to prevent
    pandas from silently shifting columns when a row has one more
    field than the header (the UN Comtrade bug from Phase 1).
    Returns (DataFrame or None, note_string).
    """
    ext = path.suffix.lower()
    try:
        if ext == ".csv":
            for enc in ("utf-8-sig", "latin-1"):
                try:
                    return pd.read_csv(
                        path, encoding=enc, low_memory=False,
                        nrows=nrows, index_col=False, skiprows=skiprows
                    ), enc
                except UnicodeDecodeError:
                    continue
        elif ext in (".xlsx", ".xls"):
            return pd.read_excel(path, nrows=nrows, skiprows=skiprows), "excel"
        return None, "unsupported file type"
    except Exception as e:
        return None, f"READ ERROR: {type(e).__name__}: {e}"


# ----------------------------------------------------------------------
# SHARED CONSTANTS (decisions validated in Phase 1-3)
# ----------------------------------------------------------------------

# UN Comtrade reporter codes that are aggregates, not real countries
TRADE_AGGREGATE_CODES = ["S19", "SCG", "ZA1"]

# Country name fixes for territorial discontinuities (same ISO, different
# country over time) - standardized to the MODERN name
TRADE_NAME_FIXES = {
    "Fed. Rep. of Germany (...1990)": "Germany",
    "Belgium-Luxembourg (...1998)": "Belgium",
    "Sudan (...2011)": "Sudan",
}

# EIA production: Group A - naming differences vs World Bank's official names
PRODUCTION_NAME_FIXES_A = {
    "Congo-Brazzaville": "Congo, Rep.",
    "Congo-Kinshasa": "Congo, Dem. Rep.",
    "Egypt": "Egypt, Arab Rep.",
    "Iran": "Iran, Islamic Rep.",
    "Venezuela": "Venezuela, RB",
    "Brunei": "Brunei Darussalam",
    "Burma": "Myanmar",
    "Cote d'Ivoire": "Côte d'Ivoire",
    "Syria": "Syrian Arab Republic",
    "Vietnam": "Viet Nam",
    "Yemen": "Yemen, Rep.",
    "Kyrgyzstan": "Kyrgyz Republic",
    "Russia": "Russian Federation",
    "Slovakia": "Slovak Republic",
    "Turkiye": "Türkiye",
    "Hong Kong": "Hong Kong SAR, China",
    "Laos": "Lao PDR",
    "Macau": "Macao SAR, China",
    "North Korea": "Korea, Dem. People's Rep.",
    "South Korea": "Korea, Rep.",
    "Palestinian Territories": "West Bank and Gaza",
    "Puerto Rico": "Puerto Rico (US)",
    "Saint Kitts and Nevis": "St. Kitts and Nevis",
    "Saint Lucia": "St. Lucia",
    "Saint Vincent/Grenadines": "St. Vincent and the Grenadines",
    "Sao Tome and Principe": "São Tomé and Principe",
    "Somalia": "Somalia, Fed. Rep.",
    "The Bahamas": "Bahamas, The",
    "U.S. Virgin Islands": "Virgin Islands (US)",
}

# EIA production: Group B - real territories, manual ISO codes (not in World Bank)
PRODUCTION_MANUAL_ISO_B = {
    "Cook Islands": "COK", "Falkland Islands": "FLK", "French Guiana": "GUF",
    "Guadeloupe": "GLP", "Martinique": "MTQ", "Montserrat": "MSR",
    "Niue": "NIU", "Reunion": "REU", "Saint Helena": "SHN",
    "Saint Pierre and Miquelon": "SPM", "Western Sahara": "ESH",
    "Antarctica": "ATA", "Taiwan": "TWN",
}

# EIA production: Group C - dissolved entities, no ISO, labeled instead
PRODUCTION_DISSOLVED_ENTITIES = [
    "Former U.S.S.R.", "Former Yugoslavia", "Former Serbia and Montenegro",
    "Netherlands Antilles", "U.S. Pacific Islands", "Wake Island",
]

# Dim_Country: territories not in World Bank's metadata at all
DIM_COUNTRY_TERRITORY_ADDITIONS = [
    {"Country_ISO": "AIA", "Country_Name": "Anguilla", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "COK", "Country_Name": "Cook Islands", "Region": "East Asia & Pacific", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "MSR", "Country_Name": "Montserrat", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "MTQ", "Country_Name": "Martinique", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "MYT", "Country_Name": "Mayotte", "Region": "Sub-Saharan Africa", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "WLF", "Country_Name": "Wallis and Futuna", "Region": "East Asia & Pacific", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "FLK", "Country_Name": "Falkland Islands", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "GUF", "Country_Name": "French Guiana", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "GLP", "Country_Name": "Guadeloupe", "Region": "Latin America & Caribbean", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "NIU", "Country_Name": "Niue", "Region": "East Asia & Pacific", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "REU", "Country_Name": "Reunion", "Region": "Sub-Saharan Africa", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "SHN", "Country_Name": "Saint Helena", "Region": "Sub-Saharan Africa", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "SPM", "Country_Name": "Saint Pierre and Miquelon", "Region": "North America", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "ESH", "Country_Name": "Western Sahara", "Region": "Middle East & North Africa", "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "ATA", "Country_Name": "Antarctica", "Region": None, "Income_Group": None, "Entity_Type": "Territory"},
    {"Country_ISO": "TWN", "Country_Name": "Taiwan", "Region": "East Asia & Pacific", "Income_Group": None, "Entity_Type": "Territory"},
]


# ----------------------------------------------------------------------
# Self-test: runs ONLY when this file is executed directly
# (not when another script imports it)
# ----------------------------------------------------------------------
if __name__ == "__main__":
    print("PROJECT_ROOT:", PROJECT_ROOT)
    print("RAW exists:", RAW.exists())
    print("CLEANED exists:", CLEANED.exists())
    print("PROCESSED exists:", PROCESSED.exists())
    print("\ncommon.py loaded successfully - this file is meant to be")
    print("imported by the other build_*.py scripts, not run standalone.")
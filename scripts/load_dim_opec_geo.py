import shutil
from common import PROCESSED

MYSQL_UPLOAD_FOLDER = r"C:\ProgramData\MySQL\MySQL Server 8.0\Uploads"

for fname in ["Dim_OPEC_Members.csv", "Dim_Geopolitical_Events.csv"]:
    shutil.copy(PROCESSED / fname, f"{MYSQL_UPLOAD_FOLDER}\\{fname}")
    print(f"Copied {fname} to MySQL upload folder")
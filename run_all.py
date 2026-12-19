"""Rebuild everything: database -> SQL KPIs -> charts -> trend report (under a minute)."""
import subprocess
import sys

for s in ["01_load_database.py", "02_run_analysis.py", "03_charts.py", "04_trend_report.py"]:
    print(f">>> {s}")
    subprocess.run([sys.executable, s], check=True, cwd="src", stdout=subprocess.DEVNULL)
print("Done: data/walmart.db, outputs/, figures/, report/")

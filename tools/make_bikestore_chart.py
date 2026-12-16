"""Monthly completed revenue + open pipeline chart, straight from the database (run from repo root)."""
import subprocess, io, pandas as pd, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
def q(sql):
    r = subprocess.run(["mariadb", "-uroot", "bike_store", "-B", "-e", sql], capture_output=True, text=True, check=True); return pd.read_csv(io.StringIO(r.stdout), sep="\t")
done = q("SELECT DATE_FORMAT(order_date,'%Y-%m') ym, ROUND(SUM(line_revenue),2) revenue FROM v_order_lines WHERE order_status=4 GROUP BY ym ORDER BY ym")
openp = q("SELECT DATE_FORMAT(order_date,'%Y-%m') ym, ROUND(SUM(line_revenue),2) revenue FROM v_order_lines WHERE order_status IN (1,2) GROUP BY ym")
months = list(done.ym) + list(openp.ym)
fig, ax = plt.subplots(figsize=(12, 4.6)); x = range(len(done))
ax.bar(x, done.revenue / 1e3, color="#1f77b4", label="Completed orders (revenue)")
ax.bar(len(done), openp.revenue.iloc[0] / 1e3, color="white", edgecolor="#d62728", hatch="//", label="Open orders (pending + processing), not yet revenue")
ax.set_xticks(range(len(months))); ax.set_xticklabels(months, rotation=60, ha="right", fontsize=8)
ax.set(ylabel="$ thousands", title="BikeStore monthly revenue, Jan 2016 to Mar 2018, and the open April 2018 pipeline"); ax.legend(loc="upper left"); ax.spines[["top", "right"]].set_visible(False)
ax.text(len(done), openp.revenue.iloc[0] / 1e3 + 10, "all 125 orders\nstill open", ha="center", fontsize=8, color="#d62728")
plt.tight_layout(); fig.savefig("docs/images/bikestore_monthly_revenue.png", dpi=200)
print(done.revenue.sum().round(2), openp.revenue.iloc[0])

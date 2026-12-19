"""Step 3 - Charts for the trend report, built only from the SQL outputs in outputs/."""
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
OUT, FIG = ROOT / "outputs", ROOT / "figures"
FIG.mkdir(exist_ok=True)
rd = lambda n: pd.read_csv(OUT / f"{n}.csv")
INK, INK2, GRID = "#191919", "#666666", "#eeeeee"
BLUE, ORANGE, AQUA, YELLOW, MAG, GREEN, VIOLET, RED = "#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647"
plt.rcParams.update({"font.size": 10, "axes.edgecolor": "#cccccc", "axes.labelcolor": INK2, "xtick.color": INK2,
                     "ytick.color": INK2, "axes.spines.top": False, "axes.spines.right": False})


def title(ax, t):
    ax.set_title(t, loc="left", color=INK, fontsize=11.5, pad=10)


def save(name):
    plt.tight_layout(); plt.savefig(FIG / name, dpi=170); plt.close()


# 1 chain weekly sales
w = rd("A14_chain_weekly_rolling"); w["week_date"] = pd.to_datetime(w.week_date)
hol = pd.read_sql("SELECT * FROM holidays", __import__("sqlite3").connect(ROOT / "data" / "walmart.db"))
fig, ax = plt.subplots(figsize=(10, 3.8))
ax.plot(w.week_date, w.sales_mn, color=BLUE, lw=1.4, label="Weekly chain sales")
ax.plot(w.week_date, w.rolling_4wk_mn, color=INK, lw=1.8, label="4-week rolling mean")
for d in ["2010-12-24", "2011-12-23"]:
    v = w.loc[w.week_date == d, "sales_mn"].iloc[0]
    ax.annotate("week before\nChristmas", (pd.Timestamp(d), v), xytext=(10, -8), textcoords="offset points", fontsize=8, color=INK2)
for d in ["2010-11-26", "2011-11-25"]:
    v = w.loc[w.week_date == d, "sales_mn"].iloc[0]
    ax.annotate("Thanksgiving", (pd.Timestamp(d), v), xytext=(-70, 2), textcoords="offset points", fontsize=8, color=INK2)
ax.set_ylabel("USD million"); ax.legend(frameon=False, fontsize=9, loc="upper left"); ax.grid(axis="y", color=GRID)
title(ax, "Weekly sales, 45 stores, Feb-2010 to Oct-2012")
save("a_weekly_sales.png")

# 2 seasonality index
s = rd("A04_seasonality_index")
fig, ax = plt.subplots(figsize=(10, 3.4))
cols = [ORANGE if v >= 105 else (BLUE if v >= 97 else "#9dc8f7") for v in s.seasonality_index]
ax.bar(s.month, s.seasonality_index, color=cols, width=0.62)
ax.axhline(100, color=INK2, lw=1, ls=":")
for i, v in enumerate(s.seasonality_index):
    ax.text(i, v + 1.2, f"{v:.0f}", ha="center", fontsize=8.5, color=INK2)
ax.set_ylim(70, 130); ax.set_ylabel("Index (100 = average week)"); ax.grid(axis="y", color=GRID); ax.set_axisbelow(True)
title(ax, "Seasonality index: average weekly sales by calendar month")
save("a_seasonality.png")

# 3 holiday lift
h = rd("A06_holiday_lift").query("event != 'Normal week'").sort_values("lift_vs_normal_pct")
fig, ax = plt.subplots(figsize=(10, 3.0))
ax.barh(h.event, h.lift_vs_normal_pct, color=[RED if v < 0 else BLUE for v in h.lift_vs_normal_pct], height=0.55)
for y, v in enumerate(h.lift_vs_normal_pct):
    ax.text(v + (1 if v >= 0 else -1), y, f"{v:+.1f}%", va="center", ha="left" if v >= 0 else "right", fontsize=9, color=INK2)
ax.axvline(0, color=INK2, lw=0.8); ax.set_xlim(-15, 85); ax.set_xlabel("Lift in average weekly sales vs a normal week")
ax.grid(axis="x", color=GRID); ax.set_axisbelow(True)
title(ax, "Holiday lift - the flagged 'Christmas' week is the week AFTER Christmas")
save("a_holiday_lift.png")

# 4 store growth (diverging)
g = rd("A08_store_growth").sort_values("growth_pct")
fig, ax = plt.subplots(figsize=(10, 4.6))
cmap = {"A": BLUE, "B": ORANGE, "C": AQUA}
ax.bar(range(len(g)), g.growth_pct, color=[cmap[t] for t in g.store_type], width=0.75)
ax.set_xticks(range(len(g))); ax.set_xticklabels(g.store_id, fontsize=7); ax.set_xlabel("Store (sorted by growth)")
ax.axhline(0, color=INK2, lw=0.8); ax.set_ylabel("% change, Feb-Oct 2012 vs 2011")
from matplotlib.patches import Patch
ax.legend(handles=[Patch(color=c, label=f"Type {t}") for t, c in cmap.items()], frameon=False, fontsize=9, loc="upper left")
ax.grid(axis="y", color=GRID); ax.set_axisbelow(True)
title(ax, "Store growth on a comparable basis: 37 stores growing, 8 declining")
save("a_store_growth.png")

# 5 store size vs productivity
l = rd("A07_store_league")
fig, ax = plt.subplots(figsize=(10, 4.0))
for t, c in cmap.items():
    d = l[l.store_type == t]
    ax.scatter(d.size_sqft / 1e3, d.annual_sales_per_sqft, s=d.sales_mn / 2.2, color=c, alpha=0.8, label=f"Type {t}", edgecolors="white", lw=1)
for _, r in l[l.store_id.isin([20, 10, 33, 36, 38])].iterrows():
    ax.annotate(f"Store {r.store_id}", (r.size_sqft / 1e3, r.annual_sales_per_sqft), xytext=(6, 4), textcoords="offset points", fontsize=8, color=INK2)
ax.set_xlabel("Store size ('000 sq ft)"); ax.set_ylabel("Annual sales per sq ft (USD)")
from matplotlib.lines import Line2D
ax.legend(handles=[Line2D([], [], marker="o", ls="", color=c, ms=8, label=f"Type {t}") for t, c in cmap.items()], frameon=False, fontsize=9)
ax.grid(color=GRID); ax.set_axisbelow(True)
title(ax, "Bigger stores sell more, but not more per square foot (bubble = total sales)")
save("a_store_productivity.png")

# 6 dept pareto (single axis: cumulative share curve)
p = rd("A10_dept_pareto")
fig, ax = plt.subplots(figsize=(10, 3.6))
x = np.arange(1, len(p) + 1)
ax.fill_between(x, p.cumulative_pct, color=BLUE, alpha=0.15, lw=0)
ax.plot(x, p.cumulative_pct, color=BLUE, lw=2)
ax.plot(x, x / len(p) * 100, color=INK2, lw=1, ls=":")
n80 = int((p.cumulative_pct < 80).sum() + 1)
ax.axhline(80, color=INK2, lw=0.8, ls=":"); ax.axvline(n80, color=INK2, lw=0.8, ls=":")
ax.annotate(f"{n80} of 81 departments\n= 80 % of sales", (n80, 80), xytext=(n80 + 6, 55), fontsize=9, color=INK2,
            arrowprops=dict(arrowstyle="-", color=INK2, lw=0.8))
ax.text(60, 66, "equal-share line", fontsize=8, color=INK2, rotation=26)
ax.set_xlim(0, 82); ax.set_ylim(0, 102); ax.set_xlabel("Departments ranked by sales"); ax.set_ylabel("Cumulative share of sales %")
ax.grid(color=GRID); ax.set_axisbelow(True)
title(ax, "Department Pareto: sales are concentrated in a few departments")
save("a_dept_pareto.png")

# 7 dept growth vs holiday dependence
dg = rd("A11_dept_growth").merge(rd("A12_dept_holiday_dependence")[["dept_id", "holiday_ratio"]], on="dept_id", how="left")
fig, ax = plt.subplots(figsize=(10, 4.0))
ax.scatter(dg.holiday_ratio, dg.growth_pct, s=dg.sales_2012_window_mn * 2.5, color=BLUE, alpha=0.75, edgecolors="white")
for _, r in dg.iterrows():
    if int(r.dept_id) in (87, 92, 72, 5, 7, 9):
        ax.annotate(f"Dept {int(r.dept_id)}", (r.holiday_ratio, r.growth_pct), xytext=(5, 3), textcoords="offset points", fontsize=8, color=INK2)
ax.axhline(0, color=INK2, lw=0.8)
ax.set_xlabel("Holiday dependence (Nov-Dec weekly sales / Feb-Oct weekly sales)"); ax.set_ylabel("Growth %, Feb-Oct 2012 vs 2011")
ax.grid(color=GRID); ax.set_axisbelow(True)
title(ax, "Departments: growth vs holiday dependence (bubble = sales)")
save("a_dept_growth.png")

# 8 branch monthly revenue
bm = rd("B04_month_branch")
fig, ax = plt.subplots(figsize=(10, 3.4))
months = ["January", "February", "March"]; x = np.arange(3); wdt = 0.26
for i, (b, c) in enumerate(zip(["A", "B", "C"], [BLUE, ORANGE, AQUA])):
    d = bm[bm.branch == b].set_index("month_name").reindex(months)
    ax.bar(x + (i - 1) * (wdt + 0.01), d.revenue / 1e3, wdt, color=c, label=f"Branch {b}")
ax.set_xticks(x); ax.set_xticklabels(months); ax.set_ylabel("Revenue ('000)"); ax.legend(frameon=False, fontsize=9, ncol=3)
ax.grid(axis="y", color=GRID); ax.set_axisbelow(True); ax.set_ylim(0, 48)
title(ax, "Branch revenue by month, Q1 2019 - all branches dip in February")
save("b_branch_month.png")

# 9 mix index heatmap (diverging, neutral midpoint at 100)
mi = rd("B06_branch_mix_index").pivot(index="product_line", columns="branch", values="mix_index")
from matplotlib.colors import LinearSegmentedColormap, TwoSlopeNorm
cm = LinearSegmentedColormap.from_list("div", ["#e76624", "#efefef", "#1b64be"])
fig, ax = plt.subplots(figsize=(8, 3.8))
im = ax.imshow(mi.values, cmap=cm, norm=TwoSlopeNorm(vmin=70, vcenter=100, vmax=130))
ax.set_xticks(range(3)); ax.set_xticklabels([f"{b}" for b in mi.columns]); ax.set_xlabel("Branch"); ax.set_yticks(range(len(mi))); ax.set_yticklabels(mi.index)
for i in range(mi.shape[0]):
    for j in range(mi.shape[1]):
        ax.text(j, i, f"{mi.values[i, j]:.0f}", ha="center", va="center", fontsize=9.5, color=INK)
for sp in ax.spines.values():
    sp.set_visible(False)
plt.colorbar(im, ax=ax, fraction=0.04).set_label("Mix index (100 = chain average)")
title(ax, "Product-mix index by branch")
save("b_mix_index.png")

# 10 weekday x time heatmap
tw = rd("B08_time_of_day_weekday").pivot(index="time_of_day", columns="day_name", values="revenue")
tw = tw.reindex(["Morning", "Afternoon", "Evening"])[["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]]
fig, ax = plt.subplots(figsize=(10, 2.6))
im = ax.imshow(tw.values / 1e3, cmap="Blues", aspect="auto")
ax.set_xticks(range(7)); ax.set_xticklabels([d[:3] for d in tw.columns]); ax.set_yticks(range(3)); ax.set_yticklabels(tw.index)
for i in range(3):
    for j in range(7):
        v = tw.values[i, j] / 1e3
        ax.text(j, i, f"{v:.1f}k", ha="center", va="center", fontsize=9, color="white" if v > 17 else INK)
for sp in ax.spines.values():
    sp.set_visible(False)
title(ax, "Revenue by weekday and time of day (morning before 12:00, evening from 16:00)")
save("b_weekday_time.png")
print("charts written:", len(list(FIG.glob('*.png'))))

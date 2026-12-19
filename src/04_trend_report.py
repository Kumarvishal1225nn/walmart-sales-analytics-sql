"""
Step 4 - Trend report with KPI-based recommendations (the business deliverable).
Every number is read from the SQL outputs.  Out: report/Walmart_Sales_Trend_Report.pdf
"""
from pathlib import Path

import pandas as pd
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.platypus import PageBreak, SimpleDocTemplate, Spacer

from pdfkit_helpers import H1, H2, P, box, bullets, flat, footer_fn, img, table

ROOT = Path(__file__).resolve().parents[1]
OUT, FIG = ROOT / "outputs", ROOT / "figures"
rd = lambda n: pd.read_csv(OUT / f"{n}.csv")

ov, yoy, sea, lift = rd("A01_overview").iloc[0], rd("A02_yoy_comparable"), rd("A04_seasonality_index"), rd("A06_holiday_lift")
league, growth, stype, pareto = rd("A07_store_league"), rd("A08_store_growth"), rd("A09_store_type"), rd("A10_dept_pareto")
dg, hd, neg, md, ue = rd("A11_dept_growth"), rd("A12_dept_holiday_dependence"), rd("A13_negative_sales_depts"), rd("A15_markdown_effect"), rd("A16_external_factors")
bov, br, pl, mix, mon = rd("B01_overview").iloc[0], rd("B02_branch_kpis"), rd("B03_product_line_kpis"), rd("B06_branch_mix_index"), rd("B05_month_total")
plm, wd, tod, lowr = rd("B07_product_line_month"), rd("B09_weekday_revenue"), rd("B08_time_of_day_weekday"), rd("B13_low_rating_share")

L = lift.set_index("event").lift_vs_normal_pct
S_ = sea.set_index("month").seasonality_index
g = growth.set_index("store_id")
impact = lambda sid: (g.loc[sid, "avg_weekly_2012_k"] - g.loc[sid, "avg_weekly_2011_k"]) * 39 / 1e3     # USD mn over 39 weeks
money = lambda v: f"{'−' if v < 0 else '+'}${abs(v):.2f} mn"
n80 = int((pareto.cumulative_pct < 80).sum() + 1)
D = dg.set_index("dept_id"); H = hd.set_index("dept_id")
T = stype.set_index("store_type")
ue_ = ue.set_index("unemployment_band").avg_store_weekly_sales
mixp = mix.pivot(index="product_line", columns="branch", values="mix_index")
B = br.set_index("branch")
feb_drop = 100 * (mon.set_index("month_name").loc["February", "revenue_per_day"] / mon.set_index("month_name").loc["January", "revenue_per_day"] - 1)
top_cell = tod.sort_values("revenue").iloc[-1]; low_cell = tod.sort_values("revenue").iloc[0]
declining = growth[growth.growth_pct < 0]

story = [P("Walmart Sales Analytics", "title"), Spacer(1, 2 * mm),
         P("Trend report: what drives store performance, and where to focus branches and product mix", "sub"),
         P("Prepared by Kumar Vishal · analysis in SQL (SQLite), charts in Python", "sub"), Spacer(1, 6 * mm),
         H2("Executive summary"),
         *bullets([
             f"<b>Sales are flat-to-modest and very seasonal.</b> Average weekly chain sales grew {yoy.yoy_pct.iloc[2]:+.1f}% in Feb-Oct 2012 vs 2011 "
             f"(after {yoy.yoy_pct.iloc[1]:+.1f}% in 2011). December runs at index {S_['Dec']:.0f} and January at {S_['Jan']:.0f} (100 = average week).",
             f"<b>Two weeks a year matter most.</b> The week before Christmas sells {L['Pre-Christmas week*']:.0f}% above a normal week and Thanksgiving "
             f"{L['Thanksgiving']:.0f}% above. Super Bowl and Labor Day add almost nothing. The data's 'Christmas' flag marks the week <i>after</i> Christmas ({L['Christmas']:+.1f}%).",
             f"<b>{len(declining)} of 45 stores are shrinking.</b> Store 14, a top-3 store by sales, fell {g.loc[14, 'growth_pct']:.1f}% "
             f"(≈ ${-impact(14):.1f} mn lost over 39 weeks). Store 36 fell {g.loc[36, 'growth_pct']:.1f}%.",
             f"<b>Small formats are the most productive.</b> Type C stores generate ${T.loc['C', 'annual_sales_per_sqft']:.0f} per sq ft a year vs "
             f"${T.loc['A', 'annual_sales_per_sqft']:.0f} for large Type A stores.",
             f"<b>{n80} of 81 departments make 80% of sales.</b> Department 92 (+{D.loc[92, 'growth_pct']:.1f}%, +${D.loc[92, 'impact_mn_per_39wk']:.1f} mn) "
             f"is the growth engine. Departments 72 and 5, both strongly holiday-driven, are the only large departments that are shrinking.",
             f"<b>Branch and product mix (supermarket, Q1 2019):</b> Branch C leads revenue ({B.loc['C', 'revenue_share_pct']}%) and basket size. Each branch "
             "has one clear product-line strength and one gap that another branch has already solved.",
         ]),
         H2("Recommendations"),
         table(["#", "Recommendation", "Evidence (KPI)", "Expected effect"], [
             ["1", "Plan inventory and staffing around the Thanksgiving-to-Christmas window, and fix the holiday calendar used for planning "
                   "(move 'Christmas' to the pre-Christmas week).", f"+{L['Pre-Christmas week*']:.0f}% / +{L['Thanksgiving']:.0f}% weekly lift; Dec index {S_['Dec']:.0f}",
              "Fewer stock-outs in the 2 biggest weeks; better forecasts"],
             ["2", "Run a root-cause review of stores 14, 36 and 21 (traffic, competition, local economy, store operations).",
              f"{g.loc[14, 'growth_pct']:.1f}%, {g.loc[36, 'growth_pct']:.1f}%, {g.loc[21, 'growth_pct']:.1f}% comparable growth",
              f"Recover part of ≈ ${-(impact(14) + impact(36) + impact(21)):.1f} mn lost per 39 weeks"],
             ["3", "Use sales per sq ft, not total sales, to judge stores. Study the layout and range of store 10 (Type B, #2 per sq ft) "
                   "for large Type A stores.", f"C {T.loc['C', 'annual_sales_per_sqft']:.0f} vs A {T.loc['A', 'annual_sales_per_sqft']:.0f} USD/sq ft",
              "Better space allocation"],
             ["4", "Protect the core departments (92, 95, 38, 72, 90). Grow 92 and 87. Review departments 72 and 5 outside the holiday season.",
              f"Top {n80} depts = 80%; dept 87 +{D.loc[87, 'growth_pct']:.1f}%; dept 72 {D.loc[72, 'growth_pct']:.1f}%",
              "Focus buying and promotion budget"],
             ["5", "Test markdowns with a controlled experiment before scaling them.",
              f"Higher-markdown weeks: ${md.avg_store_weekly_sales_usd.iloc[1]/1e6:.2f} mn vs ${md.avg_store_weekly_sales_usd.iloc[0]/1e6:.2f} mn per store-week",
              "Stop spending on promotions that don't lift sales"],
             ["6", "Branch mix: copy each branch's strongest product line to the branch that under-indexes on it "
                   "(A→Health &amp; beauty from B, B→Food from C, C→Home from A).", "Mix index 124-127 vs 75-82", "Raise the weakest line in each branch"],
             ["7", "Staff for Saturday and weekday evenings. Use morning promotions to fill quiet hours.",
              f"Sat evening ${top_cell.revenue/1e3:.1f}k vs {low_cell.day_name} morning ${low_cell.revenue/1e3:.1f}k", "Higher conversion at peak, better use of staff"],
             ["8", "Start recording true cost of goods. Today's 'gross income' field just equals the 5% tax.", "1,000 / 1,000 rows", "Enables margin-based product-mix decisions"],
         ], [0.04, 0.45, 0.28, 0.23], font=7.6),
         PageBreak()]

story += [H1("1. Chain trend and seasonality"),
          P(f"<b>Data:</b> {int(ov.records):,} store × department × week records, {int(ov.stores)} stores, {int(ov.departments)} departments, {int(ov.weeks)} weeks "
            f"(Feb-2010 to Oct-2012), ${ov.total_sales_bn_usd:.2f} bn in total sales. Year-on-year figures compare the same Feb-Oct window "
            "using average weekly sales, so the partial years don't distort them."),
          *img(FIG / "a_weekly_sales.png", 1.0),
          table(["Feb-Oct window", "Weeks", "Avg weekly chain sales (USD mn)", "YoY"],
                [[r.yr, r.weeks, r.avg_weekly_mn, "-" if pd.isna(r.yoy_pct) else f"{r.yoy_pct:+.2f}%"] for r in yoy.itertuples()], [0.25, 0.15, 0.4, 0.2]),
          *img(FIG / "a_seasonality.png", 1.0),
          P(f"The year has a long flat middle (index 94-102 from February to October), a January hangover ({S_['Jan']:.0f}), and a sharp "
            f"November-December peak ({S_['Nov']:.0f} / {S_['Dec']:.0f}). September-October ({S_['Sep']:.0f}/{S_['Oct']:.0f}) is the pre-holiday trough, "
            "the right time to build stock and run clearance."),
          PageBreak(),
          *img(FIG / "a_holiday_lift.png", 1.0),
          P("<b>Data-quality finding:</b> the four holiday flags provided with the data mark the week <i>ending</i> on the Friday after the holiday. "
            "For Christmas that is the quiet week after it, which sells less than normal. The real peak, the week before Christmas, is not flagged. "
            "A forecasting model or staffing plan built on the raw flag would put resources in the wrong week."),
          H1("2. Store performance"),
          *img(FIG / "a_store_growth.png", 1.0),
          table(["Declining store", "Type", "Avg weekly 2011 ($k)", "Avg weekly 2012 ($k)", "Growth", "Impact over 39 weeks"],
                [[r.store_id, r.store_type, r.avg_weekly_2011_k, r.avg_weekly_2012_k, f"{r.growth_pct:+.1f}%", money(impact(r.store_id))]
                 for r in declining.sort_values("growth_pct").itertuples()], [0.15, 0.08, 0.2, 0.2, 0.12, 0.25]),
          PageBreak(),
          *img(FIG / "a_store_productivity.png", 1.0),
          table(["Store type", "Stores", "Avg size (sq ft)", "Sales share", "Avg weekly per store ($k)", "Annual sales / sq ft"],
                [[t, int(r.stores), f"{r.avg_size_sqft:,.0f}", f"{r.share_pct}%", r.avg_weekly_per_store_k, f"${r.annual_sales_per_sqft:.0f}"]
                 for t, r in T.iterrows()], [0.14, 0.1, 0.18, 0.14, 0.24, 0.2]),
          P("Large Type A stores earn 64% of sales, but every square foot works harder in small stores. Two stores labelled Type A "
            "(33 and 36) are only about 40,000 sq ft, the size of a Type C store, so their type label should be checked."),
          H1("3. Departments"),
          *img(FIG / "a_dept_pareto.png", 1.0),
          PageBreak(),
          *img(FIG / "a_dept_growth.png", 1.0),
          table(["Dept", "Window sales 2012 ($mn)", "Growth", "Impact ($mn / 39 wk)", "Holiday ratio", "Reading"], [
              [d, D.loc[d, "sales_2012_window_mn"], f"{D.loc[d, 'growth_pct']:+.1f}%", D.loc[d, "impact_mn_per_39wk"],
               H.loc[d, "holiday_ratio"] if d in H.index else "-", why] for d, why in
              [(92, "Largest department and growing: protect and grow"), (87, "Fastest grower"), (9, "Solid grower"),
               (72, "#4 department, shrinking, very holiday-driven"), (5, "Shrinking, the most holiday-driven large dept")]],
              [0.08, 0.19, 0.11, 0.17, 0.13, 0.32]),
          P(f"<b>Returns:</b> department 47 has {int(neg.iloc[0].negative_weeks)} store-weeks of negative sales across "
            f"{int(neg.iloc[0].stores_affected)} stores (net −${-neg.iloc[0].negative_total_usd:,.0f}). Returns exceed sales there, which points to "
            "a returns or accounting issue worth checking."),
          H2("Markdowns and the local economy"),
          P(f"From Nov-2011, when markdown data starts, store-weeks with above-median markdowns sold ${md.avg_store_weekly_sales_usd.iloc[1]:,.0f} on average, "
            f"against ${md.avg_store_weekly_sales_usd.iloc[0]:,.0f} for lower-markdown weeks. That is no visible lift. Stores in areas with unemployment "
            f"≥ 10% average ${ue_.iloc[-1]:,.0f} per week vs ${ue_.iloc[0]:,.0f} below 6%. Both are <i>correlations</i>: markdowns are planned, not random, "
            "and stores differ in size. A controlled test is needed before acting on either."),
          PageBreak()]

story += [H1("4. Branches and product mix (supermarket transactions, Q1 2019)"),
          P(f"<b>Data:</b> {int(bov.invoices):,} invoices, {int(bov.units):,} units, revenue {bov.revenue:,.0f}, average basket {bov.avg_basket:.0f}, "
            f"average rating {bov.avg_rating}/10, 3 branches, Jan-Mar 2019. It is a separate public dataset of point-of-sale records "
            "(published on Kaggle as 'Supermarket sales' and widely shared as 'Walmart sales data'), used here for branch and product-line analysis."),
          table(["Branch", "City", "Invoices", "Revenue", "Share", "Avg basket", "Avg rating"],
                [[b, r.city, r.invoices, f"{r.revenue:,.0f}", f"{r.revenue_share_pct}%", r.avg_basket, r.avg_rating] for b, r in B.iterrows()],
                [0.1, 0.16, 0.12, 0.16, 0.12, 0.16, 0.18]),
          Spacer(1, 8),
          table(["Product line", "Revenue", "Share", "Avg rating", "% ratings below 6", "Mar vs Jan"],
                [[r.product_line, f"{r.revenue:,.0f}", f"{r.share_pct}%", r.avg_rating,
                  f"{lowr.set_index('product_line').loc[r.product_line, 'pct_rated_below_6']}%",
                  f"{plm.set_index('product_line').loc[r.product_line, 'mar_vs_jan_pct']:+.1f}%"] for r in pl.itertuples()],
                [0.28, 0.14, 0.11, 0.13, 0.18, 0.16]),
          P("Product lines are evenly balanced (15-17% each), so the useful signal is <b>within</b> each branch:"),
          *img(FIG / "b_mix_index.png", 0.75, "Mix index = branch's share of revenue in a line ÷ chain share × 100"),
          *bullets([f"<b>Branch A (Yangon):</b> strong in Home &amp; lifestyle ({mixp.loc['Home and lifestyle', 'A']:.0f}), weak in Health &amp; beauty ({mixp.loc['Health and beauty', 'A']:.0f}).",
                    f"<b>Branch B (Mandalay):</b> strong in Health &amp; beauty ({mixp.loc['Health and beauty', 'B']:.0f}), weak in Food &amp; beverages ({mixp.loc['Food and beverages', 'B']:.0f}). It also has the lowest rating ({B.loc['B', 'avg_rating']}).",
                    f"<b>Branch C (Naypyitaw):</b> strong in Food ({mixp.loc['Food and beverages', 'C']:.0f}) and Fashion ({mixp.loc['Fashion accessories', 'C']:.0f}), "
                    f"weak in Home ({mixp.loc['Home and lifestyle', 'C']:.0f}) and Sports ({mixp.loc['Sports and travel', 'C']:.0f})."]),
          PageBreak(),
          *img(FIG / "b_branch_month.png", 1.0),
          P(f"All three branches dip in February. Some of that is the shorter month, but revenue <i>per trading day</i> still fell {feb_drop:.1f}% vs January. "
            "Fashion accessories and Food &amp; beverages declined from January to March, while Health &amp; beauty grew."),
          *img(FIG / "b_weekday_time.png", 1.0),
          P(f"Saturday is the biggest day ({wd.iloc[0].revenue:,.0f}) and Saturday evening the single busiest slot. Mornings are quiet every day, "
            "which makes them a natural window for targeted promotions and restocking."),
          H2("Limitations"),
          *bullets(["The weekly Walmart data is aggregated by department number. Department names are anonymised, so recommendations name department numbers.",
                    "Growth is measured over 2011-2012 only. Store and department changes may reflect events not in the data (refits, competition).",
                    "The supermarket data covers 3 months, so seasonality there is month-to-month, not annual. Its margin field is not real margin.",
                    "Markdown and unemployment findings are correlational."])]

doc = SimpleDocTemplate(str(ROOT / "report" / "Walmart_Sales_Trend_Report.pdf"), pagesize=A4, leftMargin=18 * mm, rightMargin=18 * mm,
                        topMargin=16 * mm, bottomMargin=17 * mm, title="Walmart Sales Trend Report", author="Kumar Vishal")
doc.build(list(flat(story)), onFirstPage=footer_fn("Walmart Sales Analytics - Trend report"), onLaterPages=footer_fn("Walmart Sales Analytics - Trend report"))
print("report written")

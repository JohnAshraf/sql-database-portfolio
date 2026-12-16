#!/usr/bin/env python3
"""Re-create every result snapshot in docs/images from the analysis scripts (run from repo root)."""
import subprocess
SNAPS = [
 ("bike_store","01_bikestore/analysis.sql","-- A1.","bikestore_revenue_by_store","Revenue per store"),
 ("bike_store","01_bikestore/analysis.sql","-- A2.","bikestore_monthly_trend","Monthly revenue, MoM growth, running total"),
 ("bike_store","01_bikestore/analysis.sql","-- A2b.","bikestore_open_pipeline","Open pipeline: April 2018 orders not yet sales"),
 ("bike_store","01_bikestore/analysis.sql","-- A4.","bikestore_category_share","Category share of revenue (completed orders)"),
 ("bike_store","01_bikestore/analysis.sql","-- A6.","bikestore_staff_leaderboard","Staff ranked within store"),
 ("bike_store","01_bikestore/analysis.sql","-- A9.","bikestore_rejection_rate","Order pipeline and rejection rate per store"),
 ("bike_store","01_bikestore/analysis.sql","-- A10.","bikestore_customer_segments","Customer segments by completed orders"),
 ("company_erd","02_company/analysis.sql","-- Q12.","company_dept_payroll","Department payroll summary"),
 ("company_erd","02_company/analysis.sql","-- Q15.","company_org_chart","Org chart (recursive CTE)"),
 ("company_erd","02_company/analysis.sql","-- Q10.","company_non_supervisors","Employees who supervise nobody"),
 ("Parks_and_Recreation","03_parks_recreation/parks_and_recreation.sql","-- B2.","parks_dept_payroll","Payroll per department (LEFT JOIN keeps empty depts)"),
 ("musicana","04_erd_exercises/01_musicana.sql","-- M2.","musicana_albums","Albums, producers and performers"),
 ("real_estate","04_erd_exercises/02_real_estate.sql","-- R3.","real_estate_audit","Audit: ownership not adding to 100%"),
 ("hospital","04_erd_exercises/03_hospital.sql","-- H4.","hospital_dose_audit","Safety audit: dose differs from recommended"),
 ("airline_db","04_erd_exercises/04_airline.sql","-- F2.","airline_route_revenue","Revenue and load factor per route"),
]
for db, path, marker, name, cap in SNAPS:
    s = open(path).read(); i = s.index(marker)
    body = "\n".join(l for l in s[i:].split("\n") if not l.strip().startswith("--"))   # drop comment lines first
    stmt = body[: body.index(";") + 1]
    subprocess.run(["python3", "tools/make_snapshot.py", db, stmt, f"docs/images/{name}.png", cap], check=True)

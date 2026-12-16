#!/usr/bin/env python3
"""Build the one-file portfolio PDF (run from repo root):  python3 tools/build_pdf.py out.pdf"""
import sys, textwrap
from datetime import date
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_LEFT, TA_CENTER
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, PageBreak, Image,
                                Table, TableStyle, KeepTogether, Preformatted, NextPageTemplate)
from reportlab.platypus.tableofcontents import TableOfContents
from PIL import Image as PILImage

OUT = sys.argv[1] if len(sys.argv) > 1 else "docs/SQL_Database_Portfolio.pdf"
AUTHOR = "John Ashraf"
D = "/usr/share/fonts/truetype/dejavu/"
for n, f in [("Sans","DejaVuSans.ttf"),("Sans-B","DejaVuSans-Bold.ttf"),("Sans-I","DejaVuSans-Oblique.ttf"),
             ("Sans-BI","DejaVuSans-BoldOblique.ttf"),("Mono","DejaVuSansMono.ttf"),("Mono-B","DejaVuSansMono-Bold.ttf")]:
    pdfmetrics.registerFont(TTFont(n, D + f))
pdfmetrics.registerFontFamily("Sans", normal="Sans", bold="Sans-B", italic="Sans-I", boldItalic="Sans-BI")

NAVY, BLUE, GREEN, GREY, LIGHT = colors.HexColor("#14284B"), colors.HexColor("#1F6FB2"), colors.HexColor("#2E8B57"), colors.HexColor("#5B6475"), colors.HexColor("#F3F6FA")
W, H = A4; M = 2 * cm; AVAIL = W - 2 * M

st = {
 "body": ParagraphStyle("body", fontName="Sans", fontSize=9.5, leading=14, textColor=colors.HexColor("#222222"), spaceAfter=6),
 "small": ParagraphStyle("small", fontName="Sans", fontSize=8, leading=11, textColor=GREY),
 "bullet": ParagraphStyle("bullet", fontName="Sans", fontSize=9.5, leading=13.5, leftIndent=14, bulletIndent=2, spaceAfter=3),
 "h1": ParagraphStyle("h1", fontName="Sans-B", fontSize=20, leading=24, textColor=NAVY, spaceBefore=0, spaceAfter=4),
 "h2": ParagraphStyle("h2", fontName="Sans-B", fontSize=12.5, leading=16, textColor=BLUE, spaceBefore=12, spaceAfter=5, keepWithNext=1),
 "h1n": ParagraphStyle("h1n", fontName="Sans-B", fontSize=20, leading=24, textColor=NAVY, spaceAfter=4),
 "h2n": ParagraphStyle("h2n", fontName="Sans-B", fontSize=12.5, leading=16, textColor=BLUE, spaceBefore=12, spaceAfter=5, keepWithNext=1),
 "h3": ParagraphStyle("h3", fontName="Sans-B", fontSize=10.5, leading=14, textColor=NAVY, spaceBefore=8, spaceAfter=3),
 "tag": ParagraphStyle("tag", fontName="Sans", fontSize=10.5, leading=15, textColor=GREY, spaceAfter=10),
 "cap": ParagraphStyle("cap", fontName="Sans-I", fontSize=8, leading=10, textColor=GREY, alignment=TA_CENTER, spaceAfter=8),
 "code": ParagraphStyle("code", fontName="Mono", fontSize=6.9, leading=9.2, backColor=LIGHT, borderPadding=(5, 6, 5, 6),
                        borderColor=colors.HexColor("#D5DCE8"), borderWidth=0.5, spaceBefore=4, spaceAfter=10, textColor=colors.HexColor("#1B2A41")),
 "cell": ParagraphStyle("cell", fontName="Sans", fontSize=8.6, leading=11.5),
 "cellb": ParagraphStyle("cellb", fontName="Sans-B", fontSize=8.6, leading=11.5, textColor=colors.white),
 "toc1": ParagraphStyle("toc1", fontName="Sans-B", fontSize=10.5, leading=20, textColor=NAVY),
 "toc2": ParagraphStyle("toc2", fontName="Sans", fontSize=9, leading=15, leftIndent=16, textColor=GREY),
}
P = lambda t, s="body": Paragraph(t, st[s])
def bullets(items): return [Paragraph(i, st["bullet"], bulletText="•") for i in items]

def code(path, start, end=None, maxlines=60):
    s = open(path).read(); i = s.index(start); e = end or ";"; j = s.index(e, i) + len(e)
    lines = [l.rstrip() for l in s[i:j].split("\n")]
    out = []
    for l in lines:
        out += textwrap.wrap(l, 112, subsequent_indent="      ", replace_whitespace=False, drop_whitespace=False) if len(l) > 112 else [l]
    return KeepTogether([Preformatted("\n".join(out[:maxlines]), st["code"])])

def img(path, maxw=AVAIL, maxh=None, scale=None, caption=None):
    w, h = PILImage.open(path).size
    tw = scale and min(maxw, w * scale) or maxw
    th = tw * h / w
    if maxh and th > maxh: tw, th = tw * maxh / th, maxh
    parts = [Image(path, width=tw, height=th)]
    if caption: parts.append(Paragraph(caption, st["cap"]))
    t = Table([[parts[0]]], colWidths=[AVAIL]); t.setStyle(TableStyle([("ALIGN", (0,0), (-1,-1), "CENTER"), ("BOTTOMPADDING",(0,0),(-1,-1),2)]))
    return KeepTogether([t] + parts[1:])
I = "docs/images/"
snap = lambda n, cap: img(I + n + ".png", scale=0.30, caption=cap)    # 2x snapshots -> 0.30 pt/px keeps text ~9pt

def table(rows, widths, header=True):
    data = [[Paragraph(str(c), st["cellb" if (header and r == 0) else "cell"]) for c in row] for r, row in enumerate(rows)]
    t = Table(data, colWidths=widths, repeatRows=1 if header else 0)
    sty = [("VALIGN", (0,0), (-1,-1), "TOP"), ("GRID", (0,0), (-1,-1), 0.4, colors.HexColor("#CBD3E1")),
           ("TOPPADDING", (0,0), (-1,-1), 4), ("BOTTOMPADDING", (0,0), (-1,-1), 4), ("ROWBACKGROUNDS", (0,1), (-1,-1), [colors.white, LIGHT])]
    if header: sty.append(("BACKGROUND", (0,0), (-1,0), NAVY))
    t.setStyle(TableStyle(sty)); return t

class Doc(BaseDocTemplate):
    def afterFlowable(self, f):
        if isinstance(f, Paragraph) and f.style.name in ("h1", "h2n"):
            lvl = 0 if f.style.name == "h1" else 1
            key = "h" + self.seq.nextf("toc")
            self.canv.bookmarkPage(key); self.canv.addOutlineEntry(f.getPlainText(), key, lvl, 0)
            self.notify("TOCEntry", (lvl, f.getPlainText(), self.page, key))

def cover(c, doc):
    c.saveState()
    c.setFillColor(NAVY); c.rect(0, H * 0.42, W, H * 0.58, fill=1, stroke=0)
    c.setFillColor(BLUE); c.rect(0, H * 0.42 - 6, W, 6, fill=1, stroke=0)
    c.setFillColor(colors.white); c.setFont("Sans-B", 34); c.drawString(M, H - 7.2 * cm, "SQL & Database")
    c.drawString(M, H - 8.9 * cm, "Design Portfolio")
    c.setFont("Sans", 13); c.setFillColor(colors.HexColor("#BFD3EE"))
    c.drawString(M, H - 10.4 * cm, "From requirements to ER design, constraints, and analytical SQL")
    c.setFont("Sans-B", 14); c.setFillColor(colors.white); c.drawString(M, H - 13.2 * cm, AUTHOR)
    c.setFont("Sans", 10); c.setFillColor(colors.HexColor("#BFD3EE")); c.drawString(M, H - 14.0 * cm, "MySQL  ·  Relational modelling  ·  Window functions & CTEs")
    c.setFillColor(NAVY); c.setFont("Sans-B", 11); c.drawString(M, H * 0.42 - 1.6 * cm, "Projects")
    c.setFont("Sans", 10); c.setFillColor(colors.HexColor("#333333"))
    for k, t in enumerate(["1   BikeStore — sales & inventory", "2   Company — employees, departments, projects",
                           "3   Parks & Recreation — SQL fundamentals", "4   ER exercises — Musicana, Real-estate, Hospital, Airline"]):
        c.drawString(M, H * 0.42 - (2.5 + k * 0.7) * cm, t)
    c.setFont("Sans", 8); c.setFillColor(GREY); c.drawString(M, 1.5 * cm, date.today().strftime("%B %Y"))
    c.restoreState()

def page(c, doc):
    pw = c._pagesize[0]
    c.saveState(); c.setFont("Sans", 7.5); c.setFillColor(GREY)
    c.drawString(M, 1.1 * cm, f"{AUTHOR}  ·  SQL & Database Design Portfolio"); c.drawRightString(pw - M, 1.1 * cm, f"{doc.page}")
    c.setStrokeColor(colors.HexColor("#D5DCE8")); c.setLineWidth(0.5); c.line(M, 1.5 * cm, pw - M, 1.5 * cm); c.restoreState()

doc = Doc(OUT, pagesize=A4, leftMargin=M, rightMargin=M, topMargin=1.8 * cm, bottomMargin=2.0 * cm,
          title="SQL & Database Design Portfolio", author=AUTHOR, subject="MySQL database design projects")
fr = Frame(M, 2.0 * cm, AVAIL, H - 3.8 * cm, id="f", leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
LW, LH = landscape(A4); LAVAIL = LW - 2 * M
frl = Frame(M, 2.0 * cm, LAVAIL, LH - 3.4 * cm, id="fl", leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
doc.addPageTemplates([PageTemplate("cover", [fr], onPage=cover), PageTemplate("main", [fr], onPage=page),
                      PageTemplate("land", [frl], onPage=page, pagesize=landscape(A4))])

S = [NextPageTemplate("main"), PageBreak()]
toc = TableOfContents(); toc.levelStyles = [st["toc1"], st["toc2"]]
S += [P("Contents", "h1n"), Spacer(1, 8), toc, PageBreak()]

# ------------------------------------------------------------------ overview
def compact(t):
    t.setStyle(TableStyle([("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2)])); return t

S += [P("Overview", "h1"), P("Relational database projects built in MySQL, covering requirements, ER design, DDL with constraints, sample data, "
      "analytical SQL, and integrity checks. Every script was executed and verified; the diagrams and result images in this document "
      "were generated from the live databases.", "tag")]
S += [table([["#", "Project", "Focus", "Highlights"],
             ["1", "BikeStore", "Retail sales &amp; inventory", "9 tables, views, trigger, stored procedure, window-function analytics"],
             ["2", "Company", "Employee / Department / Project", "Recursive FK, circular dependency, 1NF fix, recursive-CTE org chart"],
             ["3", "Parks &amp; Recreation", "SQL fundamentals (NTI task)", "ALTER keys, filtering, GROUP BY, string functions, joins"],
             ["4", "ER exercises", "Requirements → schema", "Musicana, Real-estate, Hospital, Airline"]],
            [0.8*cm, 3.4*cm, 4.6*cm, AVAIL - 8.8*cm]), Spacer(1, 14)]
S += [P("Skills demonstrated", "h2n")] + bullets([
 "<b>Modelling:</b> ER → relational mapping; 1:1, 1:N and M:N; weak entities; recursive and circular relationships; normalization to 3NF.",
 "<b>DDL:</b> primary/foreign and composite keys, CHECK, UNIQUE, ON DELETE/UPDATE strategy, indexes on foreign keys, views.",
 "<b>Analytics:</b> multi-table joins, LEFT JOIN and anti-joins, aggregation with HAVING, CTEs, recursive CTEs, window functions "
 "(LAG, RANK, DENSE_RANK, ROW_NUMBER, running totals).",
 "<b>Programmability:</b> stored procedures, triggers, transactions.",
 "<b>Quality:</b> audit queries for business rules, data-quality checks, EXPLAIN for index impact."])
S += [P("Diagram legend", "h2n"), P("Gold <b>PK</b> = primary key · red <b>FK</b> = foreign key · <b>?</b> after a type = nullable column · "
      "crow’s foot = the “many” side of a relationship · grey tables are junction (M:N) tables. "
      "In BikeStore, blue = sales domain and green = production/catalogue domain.")]
S += [PageBreak()]

# ------------------------------------------------------------------ 1 BikeStore
S += [P("1. BikeStore — sales &amp; inventory", "h1"),
      P("A multi-store bicycle retailer needs to understand revenue, product mix, staff performance, fulfilment speed and stock levels.", "tag"),
      img(I + "erd_bikestore.png", maxh=12.5 * cm, caption="Figure 1 — BikeStore entity-relationship diagram (full size: Appendix A)"),
      P("Design decisions", "h2n")] + bullets([
 "<b>Domains.</b> <font name='Mono'>sales_</font> and <font name='Mono'>production_</font> prefixes separate selling from catalogue/inventory.",
 "<b>Historical accuracy.</b> <font name='Mono'>sales_order_items.list_price</font> stores the price <i>at time of sale</i>, so later price changes never rewrite history.",
 "<b>Hierarchy.</b> <font name='Mono'>sales_staffs.manager_id</font> is a self-reference (NULL = top of the hierarchy).",
 "<b>Safe deletes.</b> ON DELETE RESTRICT from orders to customers, staff and stores protects sales history; CASCADE is used only for true child rows.",
 "<b>Constraints.</b> Status 1–4, discount 0–1, quantity &gt; 0, stock ≥ 0, required date ≥ order date.",
 "<b>Views.</b> <font name='Mono'>v_order_lines</font> and <font name='Mono'>v_order_totals</font> calculate revenue once "
 "(list_price × quantity × (1 − discount)), keeping every analysis query short."])
S += [P("Selected DDL", "h2n"), code("01_bikestore/schema.sql", "CREATE TABLE sales_orders (", ") ENGINE=InnoDB;"),
      code("01_bikestore/schema.sql", "CREATE OR REPLACE VIEW v_order_lines AS", ";")]
S += [P("Programmability: stock trigger", "h2n"),
      P("Inserting an order line automatically reduces that store’s stock; the CHECK (quantity ≥ 0) on stock rejects overselling. "
        "The trigger is created <i>after</i> the data load so importing historical orders does not subtract stock a second time.")]
S += [code("01_bikestore/programmability.sql", "CREATE TRIGGER trg_item_reduce_stock", "END //"),
      table([["Test (Trek 820, Santa Cruz store)", "Result"], ["Stock before sale", "27"], ["Insert order line for 2 units", "stock becomes 25 (rolled back afterwards)"],
             ["Insert order line for 999 units", "ERROR 4025: CONSTRAINT ck_stock_qty failed — stock stays 27"]], [6*cm, AVAIL - 6*cm])]
S += [PageBreak(), P("Analysis highlights (full dataset)", "h2n"),
      P("Full BikeStore data: 3 stores, 1,445 customers, 1,615 orders, 4,722 order lines, 321 products. "
        "<b>Revenue counts completed orders only</b> (order_status = 4): every pending or processing order is from April 2018, so counting them as sales would show a false +125% jump.", "small"), Spacer(1, 4),
      img(I + "bikestore_monthly_revenue.png", maxh=6.4 * cm, caption="Completed revenue by month (27 months) and the open April 2018 pipeline"),
      snap("bikestore_revenue_by_store", "Revenue, units and average order value per store (completed orders)"),
      code("01_bikestore/analysis.sql", "WITH monthly AS (", ";"),
      snap("bikestore_open_pipeline", "Open pipeline: orders not yet sales"),
      snap("bikestore_category_share", "Category share of revenue — SUM(SUM()) OVER ()"),
      snap("bikestore_staff_leaderboard", "Staff ranked within their store — RANK() OVER (PARTITION BY …)"),
      snap("bikestore_rejection_rate", "Order pipeline and rejection rate per store"),
      P("Key findings", "h2n")] + bullets([
 "<b>$6.66M</b> of completed revenue over 27 months; <b>Baldwin Bikes (NY) earns 70.6%</b> of it ($4.70M), Santa Cruz $1.26M, Rowlett $0.71M.",
 "<b>Mountain bikes are 37.3% of revenue and road bikes 19.9%</b> (from only 449 units); cruisers sell the most units (1,865) but bring 13% of revenue, and children’s bikes 3.9% with 1,047 units.",
 "<b>$817,921 of orders (125) are still open</b> (62 pending, 63 processing); these are a pipeline, not revenue.",
 "<b>Rowlett rejects 10.9% of its orders</b> versus 1.3% at Baldwin and 3.4% at Santa Cruz.",
 "<b>26% to 37% of orders ship after the required date</b> (Santa Cruz 36.6%) even though the average is only 2 days from order to shipment.",
 "<b>Every order line carries a discount</b> (minimum 5%); the 1,084 lines discounted more than 10% gave away $371,791.",
 "<b>Every one of the 1,445 customers has exactly one completed order</b>: there are no repeat buyers, so retention and lifetime-value analysis is not meaningful on this dataset.",
 "Each store has 13% to 15% of its products at 3 units or fewer, and 25 product-store combinations are at zero stock."]) + [
      P("The script also covers top customers (DENSE_RANK), best product per category (ROW_NUMBER), stock-outs, days-to-ship and late-shipment rate, discount-band impact, "
        "a recursive management chain, and an EXPLAIN before/after-index demo (15 queries in total).", "small"), PageBreak(),
      P("The 24 business questions, answered", "h2n"),
      compact(table([["#", "Question", "Answer (full dataset)"],
             ["1", "Most expensive bike", "Trek Domane SLR 9 Disc – 2018 (Road Bikes), $11,999.99"],
             ["2", "How many customers? Do rejected-order people count?", "1,445 registered; all 1,445 have a completed order; none are rejected-only"],
             ["3", "How many stores?", "3"],
             ["4", "Largest order total", "Order 1541: 9 units, $29,147.02"],
             ["5", "Revenue per store", "Baldwin $4.70M, Santa Cruz $1.26M, Rowlett $0.71M"],
             ["6", "Most-sold category / bike", "Cruisers (1,865 units) / Surly Ice Cream Truck Frameset – 2016 (162 units)"],
             ["7", "Category with most rejected orders", "Cruisers (31 orders)"],
             ["8", "Least-sold bike", "Several sold only 1 unit (e.g. Electra Amsterdam Royal 8i – 2017/2018); 43 products never sold"],
             ["9", "Name of customer 259", "Johnathan Velazquez"],
             ["10", "What customer 259 bought", "Order 1 on 2016-01-01, status Completed: 5 products, 8 units, $10,231.04"],
             ["11", "Staff and store for that order", "Mireya Copeland, Santa Cruz Bikes"],
             ["12", "Staff count and lead", "10 (all active); top of hierarchy Fabiola Jackson"],
             ["13", "Most-liked brand", "Electra (2,329 units)"],
             ["14", "Categories / least liked", "7 / Electric Bikes (252 units)"],
             ["15", "Store with most stock of that brand", "Santa Cruz Bikes (1,715 Electra units)"],
             ["16", "Best state by sales", "NY ($4.70M)"],
             ["17", "Discounted price of product 259", "$1,199.99 list: $1,115.99 (7% off) or $959.99 (20% off)"],
             ["18", "Product 44", "Haro SR 1.1 – 2017, Mountain Bikes, $539.99, 51 units in stock"],
             ["19", "Zip code of CA", "95060 (Santa Cruz Bikes)"],
             ["20", "States served", "3 (CA, NY, TX)"],
             ["21", "Children’s bikes sold in the last 8 months", "347 units (2017-07-31 to 2018-03-31, from the latest completed sale)"],
             ["22", "Shipped date for customer 523", "2016-01-03 (order 3)"],
             ["23", "Orders still pending", "62"],
             ["24", "Brand and category of Electra White Water 3i – 2018", "Electra, Cruisers Bicycles"]],
            [1.0 * cm, 5.6 * cm, AVAIL - 6.6 * cm])),
      P("Corrections to the first-draft queries are marked [fixed] in business_questions.sql (revenue per store was grouped by staff and order; "
        "\"discounted price\" multiplied price by the discount instead of by one minus the discount; states were counted as rows rather than DISTINCT; "
        "“last 8 months” used hard-coded dates; the top brand was typed in rather than looked up).", "small")]
S += [PageBreak()]

# ------------------------------------------------------------------ 2 Company
S += [P("2. Company — employees, departments, projects", "h1"),
      P("The classic EMPLOYEE / DEPARTMENT / PROJECT model, rebuilt with proper normalization and integrity rules.", "tag"),
      img(I + "erd_company.png", maxh=9 * cm, caption="Figure 2 — Company entity-relationship diagram (full size: Appendix A)"),
      P("Design decisions", "h2n")] + bullets([
 "<b>1NF fix.</b> The original <font name='Mono'>department.locations VARCHAR(100)</font> held several values in one cell; it became a "
 "<font name='Mono'>dept_locations (dnum, location)</font> table.",
 "<b>Circular dependency.</b> An employee belongs to a department <i>and</i> a department has a manager who is an employee. "
 "Both tables are created first, the manager FK is added with ALTER TABLE, and data is loaded in the order "
 "departments → employees → supervisors → managers.",
 "<b>Weak entity.</b> <font name='Mono'>dependent</font> has composite key (essn, dependent_name) and cascades on delete; "
 "<font name='Mono'>works_on</font> is the M:N link carrying <i>hours</i>.",
 "<b>Self-supervision.</b> A trigger blocks an employee supervising themselves (MySQL forbids a CHECK on a column that has ON DELETE/UPDATE actions)."])
S += [code("02_company/schema.sql", "ALTER TABLE department\n    ADD CONSTRAINT fk_dept_mgr", ";"),
      P("Analysis highlights", "h2n"),
      snap("company_dept_payroll", "Department payroll summary"),
      code("02_company/analysis.sql", "WITH RECURSIVE org AS (", ";"),
      snap("company_org_chart", "Org chart built with a recursive CTE"),
      code("02_company/analysis.sql", "SELECT CONCAT(e.fname,' ',e.lname) AS full_name\nFROM   employee e\nWHERE  NOT EXISTS", ";"),
      snap("company_non_supervisors", "Employees who supervise nobody — NOT EXISTS anti-join"),
      P("Twenty queries in total: joins, aggregates with HAVING, anti-joins, window functions (above-department-average salary, dense rank), "
        "manager tenure, cross-department work, gender pay by department, GROUP_CONCAT, and a data-quality check on weekly hours.")]
S += [PageBreak()]

# ------------------------------------------------------------------ 3 Parks
S += [P("3. Parks &amp; Recreation — NTI MySQL task", "h1"),
      P("Hands-on SQL fundamentals following the course assignment step by step.", "tag"),
      img(I + "erd_parks.png", maxh=7 * cm, caption="Figure 3 — Parks and Recreation schema (full size: Appendix A)"),
      P("Coverage", "h2n"),
      P("Create database and tables → ALTER TABLE … MODIFY to set primary keys and AUTO_INCREMENT → insert rows → WHERE filters "
        "(&gt;, ≥, !=, date comparison) → LIKE 'a%' → GROUP BY → ORDER BY … LIMIT 4 → string and numeric functions "
        "(UPPER, LOWER, LEFT, RIGHT, LOCATE, CONCAT, ROUND, LENGTH, SUBSTR and more)."),
      code("03_parks_recreation/parks_and_recreation.sql", "ALTER TABLE employee_demographics", "ADD PRIMARY KEY (department_id);"),
      P("Observations", "h2n")] + bullets([
 "<b>GROUP BY collapses duplicates.</b> Grouping by occupation lists “Office Manager” once although two people hold it; adding COUNT(*) reveals them.",
 "<b>Data-quality finding.</b> Ron Swanson (id 2) exists in employee_salary but not in employee_demographics — which is why completeness checks use LEFT JOIN.",
 "<b>Comparison edge case.</b> salary &gt; 50000 excludes people paid exactly 50,000; ≥ includes them."])
S += [snap("parks_dept_payroll", "Payroll per department — LEFT JOIN keeps departments with no employees")]
S += [PageBreak()]

# ------------------------------------------------------------------ 4 ERD exercises
S += [P("4. ER exercises — requirements to schema", "h1"),
      P("Four written requirement sets converted into normalized schemas. Business rules are enforced in the database itself, not just drawn.", "tag"),
      P("4.1 Musicana Records", "h2"),
      img(I + "erd_musicana.png", maxh=5.5 * cm, caption="Figure 4 — Musicana ER (full size: Appendix A)"),
      P("A song belongs to exactly one album; an album has exactly one producer (a musician); <i>plays</i> (musician ↔ instrument) and "
        "<i>performs</i> (musician ↔ song) are M:N link tables."),
      snap("musicana_albums", "Albums with producer, track count and distinct performers"),
      PageBreak(),
      P("4.2 Real-estate firm", "h2"),
      img(I + "erd_real_estate.png", maxh=8 * cm, caption="Figure 5 — Real-estate ER (full size: Appendix A)"),
      P("Each office has exactly one manager <b>who must work in that office</b>. This is enforced with a composite foreign key from "
        "(manager_id, office_number) to employee(employee_id, office_number); assigning a manager from another office is rejected. "
        "Ownership percentage lives on the M:N link table, and an audit query flags properties whose stakes do not total 100%."),
      code("04_erd_exercises/02_real_estate.sql", "ALTER TABLE sales_office\n    ADD CONSTRAINT fk_office_manager", ";"),
      snap("real_estate_audit", "Audit — ownership that does not add up to 100%"),
      PageBreak(),
      P("4.3 General Hospital", "h2"),
      img(I + "erd_hospital.png", maxh=7.5 * cm, caption="Figure 6 — Hospital ER (full size: Appendix A)"),
      P("One leading consultant per patient plus an M:N “also examined by”; each ward has one supervising nurse who must serve in that ward "
        "(same composite-FK pattern); drugs have several brand names; every administration records patient, nurse, drug, dose and timestamp."),
      snap("hospital_dose_audit", "Safety audit — doses that differ from the recommended dosage"),
      P("4.4 Airline companies", "h2"),
      img(I + "erd_airline.png", maxh=10 * cm, caption="Figure 7 — Airline ER (full size: Appendix A)"),
      P("Aircraft ↔ route is M:N with its own attributes, so it becomes the <i>flight</i> table. Travel time is <b>derived</b> (a view, not a stored column); "
        "phones and qualifications are multi-valued attributes with their own tables; crew is not stored as employees and is one-to-one with an aircraft."),
      snap("airline_route_revenue", "Revenue and average load factor per route (via view v_flight_summary)")]
S += [NextPageTemplate("land"), PageBreak(), P("Appendix A — ER diagrams (full size)", "h1"),
      P("Full-resolution diagrams generated from each database’s information_schema. Zoom in to read column types and keys.", "tag"), Spacer(1, 6)]
for i, (f, t) in enumerate([("erd_bikestore", "BikeStore"), ("erd_company", "Company"), ("erd_parks", "Parks and Recreation"),
                            ("erd_musicana", "Musicana Records"), ("erd_real_estate", "Real-estate firm"),
                            ("erd_hospital", "General Hospital"), ("erd_airline", "Airline companies")]):
    pw, ph = PILImage.open(I + f + ".png").size
    mh = 15.6 * cm if i else 12.4 * cm
    tw = min(LAVAIL, mh * pw / ph, pw * 0.16); th = tw * ph / pw
    S += [PageBreak() if i else Spacer(1, 0), P(f"A.{i+1}  {t}", "h2n"),
          Table([[Image(I + f + ".png", width=tw, height=th)]], colWidths=[LAVAIL], style=[("ALIGN", (0,0), (-1,-1), "CENTER")])]
S += [NextPageTemplate("main"), PageBreak(), P("Tools &amp; repository", "h1"),
      P("The full repository contains every script referenced here: schema, sample data, programmability and analysis files for each project, "
        "plus the scripts that regenerate the diagrams and result images from a live database.", "tag"),
      table([["Item", "Detail"],
             ["Database", "MySQL 8+ (CTEs, window functions and CHECK constraints required); verified on MariaDB 10.11"],
             ["Re-runnable", "Each script begins with DROP DATABASE IF EXISTS … CREATE DATABASE …"],
             ["Diagrams", "Generated from information_schema with Graphviz, so they always match the real schema"],
             ["Data", "BikeStore: the full dataset (1,615 orders) loads from data/*.csv with load_data.sql; the other databases include their sample data"]],
            [3.2*cm, AVAIL - 3.2*cm])]

doc.multiBuild(S)
print("wrote", OUT)

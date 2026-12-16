#!/usr/bin/env python3
"""Generate a colour-coded ER diagram (PNG) for a MySQL/MariaDB database.
usage: python3 tools/make_erd.py <database> <output.png> [title]
Reads information_schema via the `mariadb`/`mysql` CLI, so no Python DB driver is needed.
"""
import subprocess, sys, collections, html, os, re

db, out = sys.argv[1], sys.argv[2]
title = sys.argv[3] if len(sys.argv) > 3 else db
cli = "mariadb" if subprocess.call("which mariadb >/dev/null 2>&1", shell=True) == 0 else "mysql"

def q(sql):
    r = subprocess.run([cli, "-uroot", "-N", "-B", "-e", sql], capture_output=True, text=True, check=True)
    return [l.split("\t") for l in r.stdout.strip().split("\n") if l]

cols = q(f"""SELECT table_name, column_name, column_type, column_key, is_nullable
             FROM information_schema.columns WHERE table_schema='{db}'
             AND table_name IN (SELECT table_name FROM information_schema.tables WHERE table_schema='{db}' AND table_type='BASE TABLE')
             ORDER BY table_name, ordinal_position""")
fks = q(f"""SELECT table_name, column_name, referenced_table_name, referenced_column_name, constraint_name
            FROM information_schema.key_column_usage
            WHERE table_schema='{db}' AND referenced_table_name IS NOT NULL ORDER BY constraint_name, ordinal_position""")

tables = collections.OrderedDict()
for t, c, ty, key, nul in cols:
    ty = re.sub(r"^(tinyint|smallint|mediumint|int|bigint)\(\d+\)", r"\1", ty)   # drop MariaDB display width
    ty = ty if ty.lower().startswith("enum") else ty
    tables.setdefault(t, []).append((c, ty.split("(")[0].upper() + ("(" + ty.split("(")[1] if "(" in ty else ""), key, nul))
fkcols = {(t, c) for t, c, *_ in fks}
pk_by_table = {t: [c for c, _, k, _ in v if k == "PRI"] for t, v in tables.items()}

PALETTE = {"sales": ("#1F6FB2", "#E8F1FA"), "production": ("#2E8B57", "#E6F4EC"),
           "default": ("#3B5B92", "#EAEFF8"), "junction": ("#7A7A7A", "#F0F0F0")}
def style(t):
    pks = pk_by_table[t]
    if len(pks) >= 2 and all((t, c) in fkcols for c in pks): return PALETTE["junction"]
    for pre in ("sales", "production"):
        if t.startswith(pre + "_"): return PALETTE[pre]
    return PALETTE["default"]

lines = ['digraph G {', f'  graph [rankdir=LR, bgcolor="white", pad=0.4, nodesep=0.5, ranksep=1.1, splines=true, fontname="DejaVu Sans", labelloc=t, fontsize=22, label=<<B>{html.escape(title)}</B>>];',
         '  node [shape=plain, fontname="DejaVu Sans"]; edge [color="#555555", arrowsize=0.8, fontname="DejaVu Sans", fontsize=9];']
for t, cs in tables.items():
    head, body = style(t)
    rows = [f'<TR><TD BGCOLOR="{head}" COLSPAN="3"><FONT COLOR="white"><B> {html.escape(t)} </B></FONT></TD></TR>']
    for c, ty, key, nul in cs:
        tag = "PK" if key == "PRI" else ("FK" if (t, c) in fkcols else "")
        if key == "PRI" and (t, c) in fkcols: tag = "PK,FK"
        name = f"<B>{html.escape(c)}</B>" if key == "PRI" else html.escape(c)
        null = "" if nul == "NO" else " ?"
        tagc = {"PK": "#B8860B", "FK": "#B22222", "PK,FK": "#B22222"}.get(tag, "#999999")
        rows.append(f'<TR><TD ALIGN="LEFT" BGCOLOR="{body}" PORT="{c}"> {name} </TD>'
                    f'<TD ALIGN="LEFT" BGCOLOR="{body}"><FONT COLOR="#555555" POINT-SIZE="10">{html.escape(ty)}{null}</FONT></TD>'
                    f'<TD BGCOLOR="{body}"><FONT COLOR="{tagc}" POINT-SIZE="9"><B>{tag or '&nbsp;'}</B></FONT></TD></TR>')
    lines.append(f'  "{t}" [label=<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="3" COLOR="{head}">' + "".join(rows) + '</TABLE>>];')
seen = set()
for t, c, rt, rc, name in fks:
    if name in seen: continue          # draw composite FKs once
    seen.add(name)
    lines.append(f'  "{t}" -> "{rt}" [arrowhead=tee, arrowtail=crowodot, dir=both, tooltip="{name}"];')
lines.append("}")
dotfile = out.rsplit(".", 1)[0] + ".dot"
open(dotfile, "w").write("\n".join(lines))
subprocess.run(["dot", "-Tpng", "-Gdpi=" + os.environ.get("DPI", "250"), dotfile, "-o", out], check=True)
os.remove(dotfile)
print("wrote", out)

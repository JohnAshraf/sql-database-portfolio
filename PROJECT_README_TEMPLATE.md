# <Project name>

> One sentence: what business problem does this database solve, and for whom?

![ERD](docs/images/erd_<project>.png)

## 1. Requirements
- Entities & key attributes:
- Business rules (cardinalities, optional vs mandatory, derived data):
- Assumptions you had to make:

## 2. Design decisions
| Decision | Why | Trade-off |
|---|---|---|
| e.g. Junction table `enrollment` for student↔course | M:N can't be stored in one column | extra join |
| e.g. `ON DELETE RESTRICT` on orders → customers | never lose sales history | must archive instead of delete |

**Normalization:** state the normal form reached and any deliberate denormalization.

## 3. How to run
```bash
mysql -u root -p < schema.sql
mysql -u root -p < sample_data.sql
mysql -u root -p -t < analysis.sql
```
Requirements: MySQL 8+ (CTEs, window functions, CHECK constraints).

## 4. Data dictionary
| Table | Column | Type | Constraints | Meaning |
|---|---|---|---|---|

## 5. Key queries
For each: the business question → the SQL idea (join / window / CTE) → a result snapshot.

| Question | Technique | Snapshot |
|---|---|---|
| Which store earns most? | JOIN + GROUP BY | ![](docs/images/q1.png) |

## 6. Integrity & performance
- Constraints that enforce the rules (CHECK, composite FK, trigger):
- `EXPLAIN` before/after adding an index (paste both plans + the speed-up):

## 7. What I learned / what I'd improve
- Biggest design challenge and how I solved it:
- Next steps (partitioning, audit table, role-based access, …):

## 8. Résumé line
*Designed and implemented a normalized MySQL schema (N tables) with constraints, triggers and views; wrote N analytical queries using window functions and CTEs to answer <business questions>.*

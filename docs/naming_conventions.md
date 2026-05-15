# Naming Conventions

> **Industry alignment:** SQL Server community standard is PascalCase for tables and columns — this project follows that throughout. snake_case is common in PostgreSQL/MySQL communities but is not standard for SQL Server.

---

## SQL Files

| Scope | Convention | Example |
|---|---|---|
| Fact files | `snake_case` with `fact_` prefix | `fact_commercial_tax_credit.sql` |
| Dimension files | `snake_case` with `dim_` prefix | `dim_geography_tall.sql` |
| Directory structure | Type-based subfolder | `sql/facts/`, `sql/dimensions/` |

## Power BI Table Names

`Fact_` and `Dim_` prefixes follow **Kimball-style** star schema convention. This is a deliberate choice for developer clarity in a SQL-to-Power BI workflow. Note: SQLBI recommends omitting prefixes entirely for business-user-facing models; either approach is valid, but must be applied consistently.

| Table Type | Convention | Example |
|---|---|---|
| Fact tables | `Fact_` + PascalCase | `Fact_Commercial_TC_Decisions` |
| Dimension tables | `Dim_` + PascalCase | `Dim_Date`, `Dim_GeographyTall` |

## SQL Column Names

All columns use **PascalCase**. Specific suffixes and prefixes signal role:

| Pattern | Purpose | Example |
|---|---|---|
| `[Entity]Id` | Source system foreign/primary key | `TaxCreditCommercialId`, `USNId` |
| `[Entity]DateKey` | Integer surrogate key for DimDate joins (YYYYMMDD) | `DecisionDateKey` |
| `[Entity]Date` | Actual DATE column | `DecisionDate` |
| `[Entity]Key` | Non-date surrogate key | `GeographyKey`, `DateKey` |
| `Is[Condition]` | Boolean flag (BIT, 0/1) | `IsLatestPhase` |
| `Has[Condition]` | Boolean flag indicating presence (BIT, 0/1) | `HasMetrics` |
| `[Entity]Before` / `[Entity]After` | Pre/post-rehab metric pair | `HousingUnitsBefore`, `HousingUnitsAfter` |

## SQL CTE Names

PascalCase, descriptive of the step's purpose.

> Examples: `EarliestDecisions`, `FilteredEarliest`, `USNSelection`, `USNGeographies`, `TallGeographies`

## Source Database Objects (CRIS / CRISGIS)

These are read-only source objects — naming follows the existing CRIS schema convention, not this project's.

| Prefix | Type |
|---|---|
| `tbl` | Application table |
| `lut` | Lookup table |
| `xrf` | Cross-reference (junction) table |
| `View` | View |

## DAX Measures

- **Title case with spaces** for all measure names.
- **Qualifiers in parentheses** describe the filter context applied: `(Latest; 5-year rule)`, `(Part 3)`.
- **Aggregations built on a base measure** use a plain descriptive name or a part qualifier: `Current Part 2 Projects`.
- **Display folder** = subject area name: `Commercial Tax Credit`.

### DAX Variables

Two variable patterns are used depending on measure type:

**Row-context measures** (using `SELECTEDVALUE` to read column values row-by-row) use short underscore-prefixed names:

```dax
VAR _Latest = SELECTEDVALUE(Fact_Commercial_TC_Decisions[IsLatestPhase])
VAR _Part   = SELECTEDVALUE(Fact_Commercial_TC_Decisions[PartNumber])
VAR _5yr    = SELECTEDVALUE('Dim_Date'[IsLast5Years])
RETURN
    IF(
        _Latest = 1
            && (_Part = 3 || (_Part IN {1,2} && _5yr = 1)),
        1, 0
    )
```

**Aggregation measures** that delegate to a base measure use a single variable `v` and return via `COALESCE` to suppress blanks:

```dax
VAR v =
    CALCULATE(
        [Base Measure],
        Fact_Commercial_TC_Decisions[PartNumber] = 2
    )
RETURN COALESCE(v, 0)
```

## Docs / Catalog Files

`snake_case` for all files in `docs/`. Use descriptive nouns: `table_catalog.csv`, `measure_catalog.csv`, `naming_conventions.md`.

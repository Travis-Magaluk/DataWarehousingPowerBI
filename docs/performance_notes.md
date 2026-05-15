# SQL Performance Notes

Notes on query performance considerations for this semantic model. The most expensive query by far is `Dim_GeographyTall`, which performs spatial intersects against four polygon layers.

---

## Dim_GeographyTall

### Context

`Dim_GeographyTall` produces ~55k–65k rows (7 rows per USN for ~8k–9k USNs) by spatially intersecting each project site point against four polygon layers: `NYCONGRESS`, `NYS_ASSEMBLY`, `NYS_SENATE`, and `OPRHP_REGIONS`. Each STIntersects call is the most expensive operation in the query.

### Implemented Optimizations

The current query (`sql/dimensions/dim_geography_tall.sql`) already incorporates the following:

**1. CROSS APPLY VALUES for unpivot (biggest win)**

Replaced a 7-branch `UNION ALL` (which caused the CTE to be scanned 7 times) with a single `CROSS APPLY (VALUES ...)`. This reads the CTE once and fans out the rows in a single pass:

```sql
FROM USNGeographies
CROSS APPLY (VALUES
    ('MCD',                    CAST(MCDName AS VARCHAR)),
    ('County',                 CAST(CountyName AS VARCHAR)),
    ('Congressional District', CAST(CongressionalDistrict AS VARCHAR)),
    ('Assembly District',      CAST(AssemblyDistrict AS VARCHAR)),
    ('Senate District',        CAST(SenateDistrict AS VARCHAR)),
    ('OPRHP Region',           CAST(OPRHPRegion AS VARCHAR)),
    ('REDC',                   CAST(REDC AS VARCHAR))
) AS g(GeographyType, GeographyName)
```

**Reduced query from over 20 minutes to 3 minutes.** Cannot access ShowPlan permissions due to IT restrictions so have try various queries and time to test performance. 

**2. NOLOCK hints on CRIS tables**

CRIS joins are used only for filtering eligible USNs — stale reads are acceptable for reporting purposes. `NOLOCK` reduces lock contention during business hours:

```sql
INNER JOIN CRIS.dbo.tblUSN tu WITH (NOLOCK) ON ...
INNER JOIN CRIS.dbo.xrfProjectUSN xpu WITH (NOLOCK) ON ...
```

> Do not add `NOLOCK` to CRISGIS spatial tables — it can corrupt geometry reads.

**3. OPTION (MAXDOP 2)**

Spatial intersects are aggressive about parallelism. Capping at 2 threads significantly reduces server load with only modest latency impact, since this dimension refreshes infrequently:

```sql
ORDER BY USNNum, GeographyType
OPTION (MAXDOP 2);
```

---

### Recommended DBA Action (Not a Code Change)
#### Future work with ITS

The 4 `STIntersects` calls are the most expensive operations in the model. If the polygon layers (`NYCONGRESS`, `NYS_ASSEMBLY`, `NYS_SENATE`, `OPRHP_REGIONS`) do not have spatial indexes on their `Shape` columns, each intersect is a full table scan. A one-time spatial index creation on these columns would be the single largest performance gain possible, with no query changes required.

---

### Future: ETL Materialization

As additional program areas are onboarded, materializing `Dim_GeographyTall` as a physical table with appropriate indexes is the recommended path. This would eliminate the spatial intersect cost on every semantic model refresh and enable incremental updates via triggers or scheduled jobs. Another approach would be to include a wide form geography table with other Boolean geography values `IsInErieCanalCorridor`. From the wide form table a view could be created to turn the wide form table into a tall table used in geography slicers. 

See `docs/decision_log.md` (DEC-005) for context on the current direct-SQL approach.

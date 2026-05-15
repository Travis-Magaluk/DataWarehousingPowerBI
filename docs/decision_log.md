# Architectural Decision Log

This document records the key design decisions made during the Tax Credit semantic model pilot, along with the reasoning behind each choice.

---

## DEC-001: Tall Geography Dimension

**Decision:** `Dim_GeographyTall` uses a tall (unpivoted) format — one row per USN + geography type — producing 7 rows per site (MCD, County, Congressional District, Assembly District, Senate District, OPRHP Region, REDC).

**Alternatives considered:**
- Wide format: one row per USN, with separate columns for each geography type

**Rationale:**
The tall format allows a single relationship from the fact table to the geography dimension (`USNId → Dim_GeographyTall.USNId`). A wide format would require either multiple relationships (one per geography type) or complex DAX to support cross-geography filtering. Power BI's M:N relationship support and slicer behavior work naturally with the tall format — a user can filter by any geography type using a single slicer on `GeographyType` + `GeographyName` without additional DAX bridge logic.

**Trade-off:** The tall format multiplies row count (~7x per USN), increasing query cost. A wide dimension may be added in the future for queries that always filter by a single geography type.

**Future-Work** Develop a wide table format to be stored in SQL Server, triggers to update USN location changes. Wide form can be source of truth and then a tall form table or view can then be created from the wide form table once all of the geoprocessing is complete. This would also allow users to filter binary geographies such as IsErieCanalNationalHistoricCorridor. 

---

## DEC-002: IsLatestPhase and HasMetrics Flags in Fact Table

**Decision:** Pre-compute `IsLatestPhase` (highest part number achieved per project) and `HasMetrics` (Part 2 or 3 rows that contain financial data) as columns in the fact table rather than computing them in DAX.

**Alternatives considered:**
- Compute in DAX using `CALCULATE` with `RANKX` or `MAXX` filters
- Filter in reports

**Rationale:**
Pushing these filters into SQL reduces DAX complexity and improves report performance. `IsLatestPhase` requires a correlated subquery (or window function) that is straightforward in SQL but would require a complex DAX `CALCULATE` with context transitions to replicate. Encoding them as flags makes the filtering intent explicit and auditable in the table catalog, rather than hidden in individual measure definitions.

**Trade-off:** The flags must be maintained if the part number logic or business rules change.

---

## DEC-003: The 5-Year Rule for Part 1 and Part 2 **COMERCIAL** Projects

**Decision:** Core aggregate measures include Part 3 projects regardless of decision date, but only include Part 1 and Part 2 projects when their decision date falls within the last 5 calendar years. This is due to specific NYS Legislation requireing building owners to reapply if there has been no activity in more than 5 years. 

**Rationale:**
Part 3 decisions represent completed rehabilitation work — the project has received final certification and the tax credit has been fully realized. These are considered permanent historical records. Part 1 and Part 2 decisions represent in-progress or pending applications. Showing only recent incomplete applications avoids inflating counts with stale, abandoned, or never-completed projects that remain in the system without a final decision as outlined by the law. 

**Implementation:** The `Dim_Date` table includes an `IsLast5Years` flag that is recalculated dynamically on each query using `GETDATE()`.

---

## DEC-004: Shared Semantic Model + Thin Report Architecture

**Decision:** Publish one semantic model to Power BI Service that both the Commercial Tax Credit report and the Homeowner Tax Credit report connect to, rather than embedding the full data model inside each report.

**Alternatives considered:**
- Self-contained reports: each report contains its own data model and all measures

**Rationale:**
With self-contained reports, the same business logic (shared dimensions, shared measures, shared date logic) must be duplicated across reports. Changes to a core measure definition require updating every report independently, which introduces drift and inconsistency. The shared model pattern centralizes logic once and allows multiple thin reports to consume it, reducing maintenance overhead and improving consistency.

**Trade-off:** The shared model must be published to Power BI Service before thin reports can be opened in Desktop. This introduces a dependency on a published service endpoint and a slightly more complex development workflow.

---

## DEC-005: No ETL — Direct SQL Queries in Power BI

**Decision:** All Power BI tables are loaded using raw SQL queries via the "Get Data > SQL Server" flow. There is no ETL pipeline that materializes tables into a staging database.

**Alternatives considered:**
- Materialize dimension and fact tables into a staging database via a scheduled ETL job
- Use Power BI dataflows as a transformation layer

**Rationale:**
This is an intentional transitional pattern. The pilot objective is to externalize and document transformation logic that was previously embedded inside report `.pbix` files or did not exist. Moving to a SQL-based query provides version control, documentation, and portability without requiring infrastructure changes (SSIS packages, Azure Data Factory pipelines, etc.). The queries are performant enough at current row counts without materialization. 

**Known limitations:**
- `Dim_GeographyTall` is the most expensive query (~55k–65k rows, 4 spatial intersects). ETL materialization is a candidate improvement when additional program areas are onboarded.
- Semantic model refresh time is bounded by the slowest query.

**Future direction:** As this model scales beyond the Tax Credit pilot, a materialized staging layer (physical tables with indexes) is the anticipated next step for the geography dimension.

---

## DEC-006: No Surrogate Keys on Fact Tables

**Decision:** Fact tables use composite logical keys (`TaxCreditCommercialId + PartNumber`, `TaxCreditHomeownerId + PartNumber`) rather than an integer surrogate key.

**Rationale:**
At the current scale and load pattern (direct SQL queries, no ETL), surrogate key generation adds complexity without clear benefit. The source system composite keys are stable and meaningful. Using them directly makes the data lineage transparent — any row in the fact table can be traced back to its source record without a key mapping table.

**Trade-off:** If a surrogate key is needed in the future (for ETL change detection or indexing optimization), it would need to be added to the SQL and potentially to existing Power BI relationships.

---

## DEC-007: Dim_Date Generated via Recursive CTE

**Decision:** `Dim_Date` is generated entirely in SQL using a recursive CTE anchored at 1995-01-01, with no source table.

**Rationale:**
A date dimension is a pure derivation — it requires no source data, only a date range and calendar logic. Generating it in SQL avoids a dependency on any pre-existing calendar table in CRIS or CRISGIS, and keeps the logic fully portable and version-controlled in this repository. The range (1995–2028) covers the full history of the SHPO tax credit programs. Relative period flags (`IsCurrentYear`, `IsLast5Years`, etc.) use `GETDATE()` so they remain accurate without intervention.

**Known limitation:** The upper bound (2028-12-31) must be extended manually as the range approaches expiration.

**Future work** Make upper bound a moving value based on current date. 

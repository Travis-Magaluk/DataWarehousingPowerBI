# Power BI Projects

This folder contains three Power BI projects in `.pbip` format (plain-text folder structure, compatible with git version control).

---

## Projects

### SHPO_Semantic_Model

The shared semantic model. This is the authoritative backend for all Tax Credit analytics — it contains the fact tables, shared dimensions, relationships, and core measures.

- Published to Power BI Service; thin reports connect to it as a live connection
- All SQL queries are documented in `sql/` and cataloged in `docs/table_catalog.yaml`
- All measures are cataloged in `docs/measure_catalog.yaml`

**Tables:**
| Table | Type | Status |
|-------|------|--------|
| Fact_Commercial_TC_Decisions | Fact | Production |
| Fact_HomeownerTaxCredit | Fact | Draft |
| Dim_CommercialProjectAttributes | Dimension | Production |
| Dim_HomeownerProjectAttributes | Dimension | Draft |
| Dim_Date | Shared Dimension | Production |
| Dim_GeographyTall | Shared Dimension | Production |

---

### Commercial_Tax_Credit_Report

Thin report connecting to the published `SHPO_Semantic_Model`. Covers the Commercial Historic Tax Credit program, which supports rehabilitation of income-producing historic properties.

- Contains report layout, visuals, and audience-specific slicers
- Does not contain its own data model or SQL — all data comes from the shared semantic model
- Serves as the primary validation report for the thin-report pattern

---

### Homeowner_Tax_Credit_Report

Thin report connecting to the published `SHPO_Semantic_Model`. Covers the Homeowner Historic Tax Credit program, which supports rehabilitation of owner-occupied historic residences.

- Status: **Draft** — under active development alongside the homeowner tables in the semantic model
- Mirrors the structure of the Commercial Tax Credit report

---

## Development Notes

- Both reports use `.pbip` format — Power BI Desktop (version 2.118+) is required to open them
- To open a project: launch Power BI Desktop, then **File > Open > Browse** to the `.pbip` folder
- The semantic model must be published to Power BI Service before thin reports can connect to it in the service; in Desktop, reports can be opened locally against a local model
- See `docs/git_workflow.md` for the recommended branch and file-handle workflow when editing `.pbip` files

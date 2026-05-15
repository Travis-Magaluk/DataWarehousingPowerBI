# data_warehousing_powerBI

## Overview

`data_warehousing_powerBI` is a Power BI semantic model project for New York SHPO.

The current scope of this repository is a **Tax Credit pilot** focused on building a reusable shared semantic model for:

- Commercial Tax Credit reporting
- Homeowner Tax Credit reporting

The immediate objective is to move away from report-specific data shaping and toward a more maintainable model-centered architecture in which multiple Power BI reports can connect to a common published semantic model.

This Tax Credit pilot is explicitly a **proving ground** for a broader SHPO-wide semantic reporting model. If the patterns established here — shared dimensions, centralized measures, thin reports connecting to a published model — prove effective, they are intended to be extended across other SHPO reporting areas and programs.

This repository is intended to serve as the technical working area for:

- SQL used to create semantic-model tables
- semantic model design and organization
- measure documentation
- table documentation
- model decisions and structure
- future migration toward a broader SHPO semantic model if this pilot pattern proves effective

---

## Project Objectives

The Tax Credit pilot has four primary objectives:

1. **Centralize reusable tax credit reporting logic**
   - Move toward a shared semantic model rather than embedding the same logic across multiple Power BI reports

2. **Document the existing model and transformations**
   - Capture SQL, table purpose, grain, and measure definitions in a maintainable format

3. **Support multiple tax credit reporting domains**
   - Use one semantic model to support both Commercial and Homeowner Tax Credit reporting

4. **Establish a repeatable modeling pattern**
   - Create a structure that can potentially be extended to other SHPO reporting areas after the pilot is validated

---

## Current Scope

### In Scope
- Commercial Tax Credit fact modeling
- Homeowner Tax Credit fact modeling
- Shared dimensions for tax credit reporting
- Core tax credit measures
- Thin-report pattern testing in Power BI
- Documentation of tables, measures, and SQL logic

### Out of Scope for Current Pilot
- Full SHPO-wide semantic model
- Enterprise ETL redesign
- Broad upstream data architecture changes
- Full optimization of all existing reporting logic
- Refactoring all report-specific UX helpers into shared assets

---

## Architectural Approach

This project follows a **shared semantic model + thin report** approach.

### Shared Semantic Model
The shared semantic model is intended to be the authoritative backend for tax credit analytics. It should contain:

- fact tables
- reusable dimensions
- standardized relationships
- shared business logic
- core measures used across reports

### Thin Reports
Power BI reports should connect to the published semantic model and primarily contain:

- report layout
- page design
- visual configuration
- audience-specific slicers/selectors
- report-only helper tables or measures where appropriate

This architecture is intended to improve:

- consistency across reports
- measure standardization
- reusability
- maintainability
- future scalability

---

## Pilot Subject Area: Tax Credits

This repository currently treats **Tax Credits** as the initial subject area for semantic model development.

### Current / Planned Fact Tables
- `FactCommercialTaxCredit`
- `FactHomeownerTaxCredit`

These fact tables should remain separate, since they represent related but distinct business processes.

### Current / Planned Shared Dimensions
- `DimDate`
- `DimGeographyTall`

These dimensions are intended to support both Commercial and Homeowner reporting and provide consistent filtering and slicing behavior.

### Current / Planned Domain-Specific Dimensions
- `DimCommercialProjectAttributes`
- `DimHomeownerProjectAttributes`

These dimensions store descriptive attributes relevant to each tax credit domain.

### Measures
Measures should be organized into:
- shared tax credit measures
- commercial-specific measures
- homeowner-specific measures

Core business measures belong in the semantic model. Report-specific presentation helpers should generally remain report-level.

---

## Current Modeling Direction

The current pilot is based on the following model pattern:

- multiple fact tables by business process
- shared conformed dimensions where appropriate
- domain-specific dimensions where needed
- centralized core measures
- separate downstream reports built from the same published semantic model

The existing Commercial Tax Credit report serves as the first strong candidate for validating the thin-report pattern. The Homeowner Tax Credit report is expected to be the next major reporting use case built from the same backend model.

---

## Semantic Model vs Report Boundary

The general rule for this project is:

> Shared business entities, shared business logic, reusable dimensions, and reusable measures belong in the semantic model. Report interaction and presentation-layer helpers belong in the report unless they become standardized across multiple reports.

### Typically Belongs in the Semantic Model
- fact tables
- dimension tables
- shared date logic
- shared geography logic
- relationships
- core measures
- standardized business definitions

### Typically Belongs in the Report
- metric selector tables
- date grain selector tables
- visual title helpers
- page-specific sort helpers
- one-off disconnected helper tables
- report-only experimental calculations

Examples for the Tax Credit pilot:
- `DimDate` belongs in the semantic model
- `DimGeographyTall` belongs in the semantic model
- metric selection and date-grain toggle tables likely remain report-level for now

---

## Source and Transformation Pattern

At the current stage of development, much of the transformation logic is implemented through SQL queries used to create virtual tables for Power BI.

This repository is intended to externalize and document that logic so it is no longer trapped only inside report files.

Expected transformation assets include:
- source-aligned SQL
- dimension-building SQL
- fact-building SQL
- QA / validation SQL where needed

This is a transitional implementation pattern intended to improve governance and maintainability while informing future architecture decisions.

---

## Model Diagram

![Shared Tax Credit Model Overview](diagrams/shared_tax_credit_semantic_model.jpg)

---

## Getting Started

> **Note:** This repository documents SQL and semantic model design. It does not contain a runnable application. Access to the source databases (CRIS and CRISGIS on NYS SQL Server infrastructure) is required to execute the SQL files.

1. **Clone the repository**
   ```bash
   git clone <repo-url>
   cd DataWarehousingPowerBI
   ```

2. **Browse the documentation**
   - [`docs/table_catalog.yaml`](docs/table_catalog.yaml) — grain, source objects, and status for each table
   - [`docs/measure_catalog.yaml`](docs/measure_catalog.yaml) — DAX formulas and business definitions for all measures
   - [`docs/naming_conventions.md`](docs/naming_conventions.md) — naming standards for SQL, Power BI, and DAX
   - [`docs/decision_log.md`](docs/decision_log.md) — rationale behind key architectural choices

3. **Open a Power BI project**
   - Open any `.pbip` folder in `powerbi/` using Power BI Desktop
   - See [`powerbi/README.md`](powerbi/README.md) for a description of each project

4. **Regenerate the Excel catalog** (requires Python)
   ```bash
   pip install -r requirements.txt
   python scripts/export_catalog_excel.py
   ```

---

## Repository Structure

```text
DataWarehousingPowerBI/
├── README.md
├── requirements.txt
├── docs/
│   ├── table_catalog.yaml          # source of truth for all tables
│   ├── measure_catalog.yaml        # source of truth for all measures
│   ├── measure_catalog.xlsx        # generated Excel export (do not edit directly: edit yaml files, generate Excel from Python script. )
│   ├── naming_conventions.md       # SQL, Power BI, and DAX naming standards
│   ├── decision_log.md             # architectural decision rationale
│   ├── git_workflow.md             # git workflow reminders
│   └── performance_notes.md        # SQL performance optimization notes
├── sql/
│   ├── facts/
│   │   ├── fact_commercial_tax_credit.sql
│   │   └── fact_homeowner_tax_credit.sql
│   └── dimensions/
│       ├── dim_date.sql
│       ├── dim_geography_tall.sql
│       ├── dim_commercial_project_attributes.sql
│       └── dim_homeowner_project_attributes.sql
├── diagrams/
│   └── commercial_tax_credit_model_overview.png
├── powerbi/
│   ├── SHPO_Semantic_Model/        # shared semantic model (.pbip)
│   ├── Commercial_Tax_Credit_Report/
│   └── Homeowner_Tax_Credit_Report/
└── scripts/
    └── export_catalog_excel.py     # regenerates measure_catalog.xlsx from YAML
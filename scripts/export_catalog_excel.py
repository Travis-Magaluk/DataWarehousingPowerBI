#!/usr/bin/env python3
"""
Export catalog YAML files to a formatted Excel workbook.

Run from the repo root:
    python scripts/export_catalog_excel.py

Output: docs/measure_catalog.xlsx (two sheets: Measures, Tables)
"""

import yaml
from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter

REPO_ROOT = Path(__file__).parent.parent

HEADER_FILL = PatternFill(start_color="1F3864", end_color="1F3864", fill_type="solid")
HEADER_FONT = Font(bold=True, color="FFFFFF", name="Calibri")
BODY_FONT = Font(name="Calibri", size=11)
WRAP_TOP = Alignment(wrap_text=True, vertical="top")
HEADER_ALIGN = Alignment(wrap_text=True, vertical="center", horizontal="center")

# (display header, yaml field key, column width in characters)
MEASURE_COLUMNS = [
    ("Measure Name",               "name",                        32),
    ("Display Folder",             "display_folder",              20),
    ("Subject Area",               "subject_area",                20),
    ("Measure Type",               "measure_type",                14),
    ("Business Definition",        "business_definition",         52),
    ("DAX Formula",                "dax_formula",                 72),
    ("Dependencies",               "dependencies",                36),
    ("Grain / Context Notes",      "grain_context_notes",         36),
    ("Filter Behavior Notes",      "filter_behavior_notes",       52),
    ("Format String",              "format_string",               14),
    ("Shared or Report Specific",  "shared_or_report_specific",   22),
    ("Certification Status",       "certification_status",        18),
    ("Known Caveats",              "known_caveats",               40),
]

TABLE_COLUMNS = [
    ("Table Name",                 "table_name",                  26),
    ("Table Type",                 "table_type",                  12),
    ("Subject Area",               "subject_area",                20),
    ("Grain",                      "grain",                       42),
    ("Business Purpose",           "business_purpose",            52),
    ("Primary Key",                "primary_key",                 32),
    ("Foreign Keys",               "foreign_keys",                42),
    ("Related Tables",             "related_tables",              30),
    ("Source System",              "source_system",               16),
    ("Source Objects",             "source_objects",              52),
    ("SQL File",                   "sql_file",                    42),
    ("Load Method",                "load_method",                 32),
    ("Shared or Domain Specific",  "shared_or_domain_specific",   24),
    ("Status",                     "status",                      14),
    ("Data Quality Notes",         "data_quality_notes",          52),
    ("Used In Reports",            "used_in_reports",             16),
    ("Contains Sensitive Data",    "contains_sensitive_data",     22),
    ("Row Count Estimate",         "row_count_estimate",          18),
    ("Performance Notes",          "performance_notes",           60),
]


def write_sheet(ws, columns, records):
    """Write headers and data rows to a worksheet with consistent formatting."""
    # Header row
    for col_idx, (header, _, width) in enumerate(columns, 1):
        cell = ws.cell(row=1, column=col_idx, value=header)
        cell.font = HEADER_FONT
        cell.fill = HEADER_FILL
        cell.alignment = HEADER_ALIGN
        ws.column_dimensions[get_column_letter(col_idx)].width = width

    ws.freeze_panes = "A2"
    ws.row_dimensions[1].height = 30

    # Data rows
    for row_idx, record in enumerate(records, 2):
        for col_idx, (_, field, _) in enumerate(columns, 1):
            value = record.get(field)
            # Normalize None/null to empty string for display
            display = "" if value is None else str(value).strip()
            cell = ws.cell(row=row_idx, column=col_idx, value=display)
            cell.font = BODY_FONT
            cell.alignment = WRAP_TOP


def main():
    measure_path = REPO_ROOT / "docs" / "measure_catalog.yaml"
    table_path   = REPO_ROOT / "docs" / "table_catalog.yaml"
    output_path  = REPO_ROOT / "docs" / "measure_catalog.xlsx"

    with open(measure_path, encoding="utf-8") as f:
        measures = yaml.safe_load(f)

    with open(table_path, encoding="utf-8") as f:
        tables = yaml.safe_load(f)

    wb = Workbook()

    ws_measures = wb.active
    ws_measures.title = "Measures"
    write_sheet(ws_measures, MEASURE_COLUMNS, measures)

    ws_tables = wb.create_sheet("Tables")
    write_sheet(ws_tables, TABLE_COLUMNS, tables)

    wb.save(output_path)
    print(f"Exported {len(measures)} measures and {len(tables)} tables → {output_path}")


if __name__ == "__main__":
    main()


/* ===========================================================================
   VIEW: DimDate (Virtual)
   PURPOSE:
       Generates a complete calendar date dimension from 1995 to 2028.
       Used to support date-based analysis in Power BI by providing
       keys, labels, fiscal years, and relative period flags.

   REFRESH BEHAVIOR:
       This query is virtual (no INTO table). It recalculates daily,
       so all "current period" flags always stay accurate automatically.

   PRIMARY KEY (logical):
       DateKey (INT in YYYYMMDD format)

   EXAMPLE JOINS:
       FactTaxCreditPhase.DecisionDateKey → DimDate.DateKey

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   DateKey               INT        -- YYYYMMDD integer key
   FullDate              DATE       -- Calendar date

   Year                  INT        -- Calendar year
   Month                 INT        -- Calendar month number (1–12)
   MonthName             NVARCHAR   -- Full month name ("September")
   MonthShortName        NVARCHAR   -- Abbreviated month ("Sep")
   Quarter                INT        -- Calendar quarter (1–4)
   Day                   INT        -- Day of month (1–31)
   DayOfWeek              NVARCHAR   -- Day of week name ("Monday")
   DayOfWeekNumber       INT        -- 1 = Sunday ... 7 = Saturday
   WeekOfYear             INT        -- ISO-like week number (1–53)

   FederalFiscalYear      INT        -- Federal FY (Oct 1 – Sep 30)
   NYSFiscalYear           INT        -- NY State FY (Apr 1 – Mar 31)

   YearMonthKey            INT        -- YYYYMM for easy sorting/joins
   MonthYear               NVARCHAR   -- 'Sep 2024' label
   SortOrder               INT        -- YYYYMM; used to sort MonthYear in visuals

   IsCurrentYear            BIT        -- 1 if same calendar year as today
   IsLastYear                BIT        -- 1 if prior calendar year
   IsCurrentMonth             BIT        -- 1 if same month and year as today
   IsCurrentQuarter             BIT        -- 1 if same quarter and year as today
   IsLastMonth                   BIT        -- 1 if last month relative to today
   IsLast5Years                     BIT        -- 1 if within last 5 calendar years
   ===========================================================================
*/

WITH Dates AS (
    -- Recursive CTE: generate one row per date from 1995-01-01 to 2028-12-31
    SELECT CAST('1995-01-01' AS DATE) AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d)
    FROM Dates
    WHERE d < '2028-12-31'
)
SELECT
    -- Surrogate key
    CONVERT(INT, FORMAT(d, 'yyyyMMdd')) AS DateKey,
    d AS FullDate,

    -- Calendar breakdown
    YEAR(d) AS [Year],
    MONTH(d) AS [Month],
    DATENAME(MONTH, d) AS MonthName,
    LEFT(DATENAME(MONTH, d), 3) AS MonthShortName,
    DATEPART(QUARTER, d) AS [Quarter],
    DAY(d) AS [Day],
    DATENAME(WEEKDAY, d) AS DayOfWeek,
    DATEPART(WEEKDAY, d) AS DayOfWeekNumber,
    DATEPART(WEEK, d) AS WeekOfYear,

    -- Fiscal years
    CASE WHEN MONTH(d) >= 10 THEN YEAR(d) + 1 ELSE YEAR(d) END AS FederalFiscalYear,
    CASE WHEN MONTH(d) >= 4 THEN YEAR(d) + 1 ELSE YEAR(d) END AS NYSFiscalYear,

    -- Month-level metadata
    CONVERT(INT, FORMAT(d, 'yyyyMM')) AS YearMonthKey,
    FORMAT(d, 'MMM yyyy') AS MonthYear,
    CONVERT(INT, FORMAT(d, 'yyyyMM')) AS SortOrder,  -- used to sort MonthYear in Power BI

    -- Relative period flags (dynamic based on GETDATE())
    CASE WHEN YEAR(d) = YEAR(GETDATE()) THEN 1 ELSE 0 END AS IsCurrentYear,
    CASE WHEN YEAR(d) = YEAR(GETDATE()) - 1 THEN 1 ELSE 0 END AS IsLastYear,
    CASE WHEN MONTH(d) = MONTH(GETDATE()) AND YEAR(d) = YEAR(GETDATE()) THEN 1 ELSE 0 END AS IsCurrentMonth,
    CASE WHEN YEAR(d) = YEAR(GETDATE())
              AND DATEPART(QUARTER, d) = DATEPART(QUARTER, GETDATE())
         THEN 1 ELSE 0 END AS IsCurrentQuarter,
    CASE WHEN MONTH(d) = MONTH(DATEADD(MONTH, -1, GETDATE()))
              AND YEAR(d) = YEAR(DATEADD(MONTH, -1, GETDATE()))
         THEN 1 ELSE 0 END AS IsLastMonth,
    CASE WHEN YEAR(d) >= YEAR(GETDATE()) - 5 THEN 1 ELSE 0 END AS IsLast5Years

FROM Dates
OPTION (MAXRECURSION 0);

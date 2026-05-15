
/* ===========================================================================
   VIEW: FactTaxCreditPhase
   PURPOSE:
       Provides one row per Project + Tax Credit Phase (Part 1, 2, or 3).
       Combines:
         • Earliest decision per part
         • Phase-specific financial and housing metrics
         • Dimension keys for linking to other tables
         • Flags for IsLatestPhase and HasMetrics

   PRIMARY KEY (logical):
       (TaxCreditCommercialId, PartNumber)

   DIMENSION LINKS:
       • TaxCreditCommercialId → DimProjectAttributes
       • ProjectId → DimProjectAttributes (optional)
       • USNId → DimGeography
       • DecisionDateKey → DimDate

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   ProjectId                         INT      -- Project identifier (from tblProject)
   ProjectNum                        NVARCHAR -- Internal project number (from tblProject)
   TaxCreditCommercialId             INT      -- Commercial tax credit application ID (from tblTaxCreditCommercial)
   USNId                              INT      -- Representative Unique Site Number ID for geography linking

   PartNumber                         INT      -- Part (1 = Eligibility, 2 = Proposed Work, 3 = Final Approval)
   PhaseName                          NVARCHAR -- Part label ('Part 1', 'Part 2', 'Part 3')

   PartDecision                       NVARCHAR -- Simplified decision category ('Approve', 'Deny', 'CA')
   TaxCreditDecisionId                INT      -- Original decision ID from tblTaxCreditCommercialDecision
   DecisionDate                       DATE     -- Date of earliest decision for this part
   DecisionDateKey                    INT      -- YYYYMMDD integer key for joining to DimDate

   QualifyingRehabExpenses             DECIMAL  -- QRE cost; from Part 2 or 3 depending on PartNumber
   TotalProjectCosts                    DECIMAL  -- Total project costs; from Part 2 or 3 depending on PartNumber

   HousingUnitsBefore                  INT      -- Units before rehabilitation (Part 2 or 3 only)
   HousingUnitsAfter                   INT      -- Units after rehabilitation (Part 2 or 3 only)
   LowModHousingUnitsBefore             INT      -- Low/mod units before rehab (Part 2 or 3 only)
   LowModHousingUnitsAfter               INT      -- Low/mod units after rehab (Part 2 or 3 only)

   IsLatestPhase                        BIT      -- 1 if this part is the highest phase achieved for the project
   HasMetrics                           BIT      -- 1 if the phase contains financial/housing metrics (Part 2 & 3 only)

   NOTES:
       • Part 1 rows will have NULLs for all financial/housing columns.
       • Only the earliest decision per part is used.
       • Only projects with at least one decision are included.
   ===========================================================================
*/


/* ============================================================
   FACT TABLE: FactTaxCreditPhase
   Purpose: Produces one row per Project + Phase (Part 1, 2, or 3)
   Includes: Earliest decision per phase, decision metadata,
             financial/housing metrics, and dimension keys
   ============================================================ */

-- ==========================================
-- Step 1: Get the earliest decision per project + part
-- ==========================================
WITH EarliestDecisions AS (
    SELECT
        tccd.TaxCreditCommercialId,
        ltcd.TaxCreditPart AS PartNumber,

        -- Map verbose decision IDs into simplified categories
        CASE
            WHEN ltcd.TaxCreditPart = 1 AND tccd.TaxCreditDecisionId IN (1,2,4,6,7,8,32) THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 1 AND tccd.TaxCreditDecisionId IN (3,5,33) THEN 'Deny'
            WHEN ltcd.TaxCreditPart = 2 AND tccd.TaxCreditDecisionId = 9 THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 2 AND tccd.TaxCreditDecisionId = 10 THEN 'CA'
            WHEN ltcd.TaxCreditPart = 2 AND tccd.TaxCreditDecisionId = 11 THEN 'Deny'
            WHEN ltcd.TaxCreditPart = 3 AND tccd.TaxCreditDecisionId IN (12,13) THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 3 AND tccd.TaxCreditDecisionId = 14 THEN 'Deny'
            ELSE 'Other'
        END AS PartDecision,

        tccd.TaxCreditCommercialDecisionId,
        tccd.TaxCreditDecisionId,
        tccd.DateDecision,

        -- Rank decisions chronologically within each part
        ROW_NUMBER() OVER (
            PARTITION BY tccd.TaxCreditCommercialId, ltcd.TaxCreditPart
            ORDER BY tccd.DateDecision ASC
        ) AS rn

    FROM dbo.tblTaxCreditCommercialDecision tccd
    INNER JOIN dbo.lutTaxCreditDecision ltcd
        ON tccd.TaxCreditDecisionId = ltcd.TaxCreditDecisionId
    WHERE tccd.Active = 1
),

-- ==========================================
-- Step 2: Keep only the earliest decision per part/project
-- ==========================================
FilteredEarliest AS (
    SELECT *
    FROM EarliestDecisions
    WHERE rn = 1
),

-- ==========================================
-- Step 3: Select one representative USN per project (lowest-numbered)
-- Used to link project to geography table
-- ==========================================
USNSelection AS (
    SELECT
        xpu.ProjectId,
        MIN(gu.USNId) AS USNId
    FROM dbo.xrfProjectUSN xpu
    INNER JOIN dbo.tblUSN tu ON xpu.USNId = tu.USNId
    INNER JOIN CRISGIS.dbo.ViewUSNBldgPoint gu ON tu.USNNum = gu.USNNum
    GROUP BY xpu.ProjectId
)

-- ==========================================
-- Step 4: Combine decisions, project info, and financial metrics
-- ==========================================
SELECT
    p.ProjectId,
    p.ProjectNum,
    c.TaxCreditCommercialId,
    u.USNId,

    -- Phase metadata
    fe.PartNumber,
    CASE fe.PartNumber
        WHEN 1 THEN 'Part 1'
        WHEN 2 THEN 'Part 2'
        WHEN 3 THEN 'Part 3'
    END AS PhaseName,

    -- Decision info
    fe.PartDecision,
    fe.TaxCreditDecisionId,
    fe.DateDecision AS DecisionDate,
    CONVERT(INT, FORMAT(fe.DateDecision, 'yyyyMMdd')) AS DecisionDateKey,

    -- Phase-specific financial and housing data
    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoEstimatedRehabCost
         WHEN fe.PartNumber = 3 THEN c.PartThreeEstimatedRehabCost
         ELSE NULL END AS QualifyingRehabExpenses,

    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoEstimatedRehabCost
         WHEN fe.PartNumber = 3 THEN c.PartThreeTotalEstimatedProjectCost
         ELSE NULL END AS TotalProjectCosts,

    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoNumHousingUnitsRehabBefore
         WHEN fe.PartNumber = 3 THEN c.PartThreeNumHousingUnitsRehabBefore
         ELSE NULL END AS HousingUnitsBefore,

    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoNumHousingUnitsRehabAfter
         WHEN fe.PartNumber = 3 THEN c.PartThreeNumHousingUnitsRehabAfter
         ELSE NULL END AS HousingUnitsAfter,

    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoNumLowModIncomeHousingUnitsRehabBefore
         WHEN fe.PartNumber = 3 THEN c.PartThreeNumLowModIncomeHousingUnitsRehabBefore
         ELSE NULL END AS LowModHousingUnitsBefore,

    CASE WHEN fe.PartNumber = 2 THEN c.PartTwoNumLowModIncomeHousingUnitsRehabAfter
         WHEN fe.PartNumber = 3 THEN c.PartThreeNumLowModIncomeHousingUnitsRehabAfter
         ELSE NULL END AS LowModHousingUnitsAfter,

    -- Flags
    CASE
        -- If this part number is the highest part achieved on the project
        WHEN fe.PartNumber = (
            SELECT MAX(fe2.PartNumber)
            FROM FilteredEarliest fe2
            WHERE fe2.TaxCreditCommercialId = fe.TaxCreditCommercialId
        )
        THEN 1 ELSE 0
    END AS IsLatestPhase,

    CASE WHEN fe.PartNumber IN (2,3) THEN 1 ELSE 0 END AS HasMetrics

FROM dbo.tblTaxCreditCommercial c
INNER JOIN dbo.tblProject p
    ON c.TaxCreditCommercialId = p.TaxCreditCommercialId
    AND p.Active = 1
LEFT JOIN FilteredEarliest fe
    ON c.TaxCreditCommercialId = fe.TaxCreditCommercialId LEFT JOIN USNSelection u
    ON p.ProjectId = u.ProjectId

WHERE fe.PartNumber IS NOT NULL
  AND c.Active = 1
ORDER BY DecisionDate;


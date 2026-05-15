
/* ===========================================================================
   VIEW: FactHomeownerTaxCreditPhase
   PURPOSE:
       Provides one row per Homeowner Tax Credit Application + Phase (Part 1, 2, or 3).
       Combines:
         • Earliest decision per part
         • Phase-specific financial metrics (qualifying rehab expenses, fees paid)
         • Dimension keys for linking to other tables
         • Flags for IsLatestPhase and HasMetrics

   PRIMARY KEY (logical):
       (TaxCreditHomeownerId, PartNumber)

   DIMENSION LINKS:
       • TaxCreditHomeownerId → DimHomeownerProjectAttributes
       • ProjectId → DimHomeownerProjectAttributes (optional)
       • USNId → DimGeography
       • DecisionDateKey → DimDate

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   ProjectId                         INT      -- Project identifier (from tblProject)
   ProjectNum                        NVARCHAR -- Internal project number (from tblProject)
   TaxCreditHomeownerId              INT      -- Homeowner tax credit application ID (from tblTaxCreditHomeowner)
   USNId                             INT      -- Representative Unique Site Number ID for geography linking

   PartNumber                        INT      -- Part (1 = Eligibility, 2 = Proposed Work, 3 = Final Approval)
   PhaseName                         NVARCHAR -- Part label ('Part 1', 'Part 2', 'Part 3')

   PartDecision                      NVARCHAR -- Simplified decision category ('Approve', 'Deny', 'CA', 'Other')
   TaxCreditDecisionId               INT      -- Original decision ID from tblTaxCreditHomeownerDecision
   DecisionDate                      DATE     -- Date of earliest decision for this part
   DecisionDateKey                   INT      -- YYYYMMDD integer key for joining to DimDate

   QualifyingRehabExpenses           DECIMAL  -- Rehab cost; from Part 2 or 3 depending on PartNumber
   StateFeePaid                      DECIMAL  -- State fee amount paid; from Part 2 or 3 depending on PartNumber

   IsLatestPhase                     BIT      -- 1 if this part is the highest phase achieved for the application
   HasMetrics                        BIT      -- 1 if the phase contains financial metrics (Part 2 & 3 only)

   NOTES:
       • Part 1 rows will have NULLs for all financial columns.
       • Only the earliest decision per part is used.
       • Only applications with at least one decision are included.
   ===========================================================================
*/


/* ============================================================
   FACT TABLE: FactHomeownerTaxCreditPhase
   Purpose: Produces one row per Application + Phase (Part 1, 2, or 3)
   Includes: Earliest decision per phase, decision metadata,
             financial metrics, and dimension keys
   ============================================================ */

-- ==========================================
-- Step 1: Get the earliest decision per application + part
-- ==========================================
WITH EarliestDecisions AS (
    SELECT
        tcd.TaxCreditHomeownerId,
        tcd.TaxCreditDecisionId,
        ltcd.TaxCreditPart AS PartNumber,
        tcd.DateDecision,

        -- Map verbose decision IDs into simplified categories
        CASE
            WHEN ltcd.TaxCreditPart = 1 AND tcd.TaxCreditDecisionId IN (20) THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 1 AND tcd.TaxCreditDecisionId IN (30) THEN 'Deny'
            WHEN ltcd.TaxCreditPart = 2 AND tcd.TaxCreditDecisionId = 21 THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 2 AND tcd.TaxCreditDecisionId = 22 THEN 'CA'
            WHEN ltcd.TaxCreditPart = 2 AND tcd.TaxCreditDecisionId IN (23, 24) THEN 'Deny'
            WHEN ltcd.TaxCreditPart = 3 AND tcd.TaxCreditDecisionId IN (25) THEN 'Approve'
            WHEN ltcd.TaxCreditPart = 3 AND tcd.TaxCreditDecisionId = 31 THEN 'Deny'
            ELSE 'Other'
        END AS PartDecision,

        -- Rank decisions chronologically within each part
        ROW_NUMBER() OVER (
            PARTITION BY tcd.TaxCreditHomeownerId, ltcd.TaxCreditPart
            ORDER BY tcd.DateDecision ASC
        ) AS rn

    FROM dbo.tblTaxCreditHomeownerDecision tcd
    INNER JOIN dbo.lutTaxCreditDecision ltcd
        ON tcd.TaxCreditDecisionId = ltcd.TaxCreditDecisionId
    WHERE tcd.Active = 1
),

-- ==========================================
-- Step 2: Keep only the earliest decision per part/application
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
    h.TaxCreditHomeownerId,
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

    -- Phase-specific financial data
    CASE WHEN fe.PartNumber = 2 THEN h.TotalEstimatedProjectCost
         WHEN fe.PartNumber = 3 THEN h.PartThreeTotalFinalProjectCost
         ELSE NULL END AS QualifyingRehabExpenses,

    CASE WHEN fe.PartNumber = 2 THEN h.PartTwoFeeAmountPaid
         WHEN fe.PartNumber = 3 THEN h.PartThreeFeeAmountPaid
         ELSE NULL END AS StateFeePaid,

    -- Flags
    CASE
        -- 1 if this part is the highest phase achieved for the application
        WHEN fe.PartNumber = (
            SELECT MAX(fe2.PartNumber)
            FROM FilteredEarliest fe2
            WHERE fe2.TaxCreditHomeownerId = fe.TaxCreditHomeownerId
        )
        THEN 1 ELSE 0
    END AS IsLatestPhase,

    CASE WHEN fe.PartNumber IN (2,3) THEN 1 ELSE 0 END AS HasMetrics

FROM dbo.tblTaxCreditHomeowner h
INNER JOIN dbo.tblProject p
    ON h.TaxCreditHomeownerId = p.TaxCreditHomeownerId
    AND p.Active = 1
LEFT JOIN FilteredEarliest fe
    ON h.TaxCreditHomeownerId = fe.TaxCreditHomeownerId
LEFT JOIN USNSelection u
    ON p.ProjectId = u.ProjectId

WHERE fe.PartNumber IS NOT NULL
  AND h.Active = 1
ORDER BY DecisionDate;

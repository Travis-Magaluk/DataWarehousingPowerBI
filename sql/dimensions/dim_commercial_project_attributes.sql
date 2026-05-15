
/* ===========================================================================
   VIEW: DimProjectAttributes
   PURPOSE:
       Provides project-level descriptive information.
       Includes core project identity, descriptive fields, and
       project-wide metrics that apply across all phases.

   GRAIN:
       One row per ProjectId

   PRIMARY KEY (logical):
       ProjectId

   DIMENSION LINKS:
       FactTaxCreditPhase.TaxCreditCommercialId → DimProjectAttributes.TaxCreditCommercialId

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   ProjectId                      INT         -- Primary key from tblProject
   TaxCreditCommercialId          INT         -- FK to tblTaxCreditCommercial
   NPSProjectNumber                NVARCHAR    -- National Park Service project number
   ProjectNum                     NVARCHAR    -- Internal project number (for internal lookups)
   ProjectName                    NVARCHAR    -- Name/title of the project
   Comment                        NVARCHAR    -- General project comment text

   FloorAreaRehabSqFtBefore       INT         -- Total floor area before rehab (from Part 2 form)
   FloorAreaRehabSqFtAfter        INT         -- Total floor area after rehab (from Part 2 form)
   UsesBefore                     NVARCHAR    -- Building uses before rehab
   UsesAfter                      NVARCHAR    -- Building uses after rehab
   NumPhases                       INT         -- Number of project phases
   ===========================================================================
*/

SELECT
    p.ProjectId,
    p.TaxCreditCommercialId,
    c.NPSProjectNumber,
    p.ProjectNum,
    p.ProjectName,
    p.Comment,
    c.FloorAreaRehabSqFtBefore,
    c.FloorAreaRehabSqFtAfter,
    c.UsesBefore,
    c.UsesAfter,
    c.NumPhases
FROM CRIS.dbo.tblProject p
INNER JOIN dbo.tblTaxCreditCommercial c
    ON p.TaxCreditCommercialId = c.TaxCreditCommercialId;


/* ===========================================================================
   VIEW: DimHomeownerProjectAttributes
   PURPOSE:
       Provides project-level descriptive information for homeowner
       tax credit applications. Includes core project identity fields.

   GRAIN:
       One row per ProjectId

   PRIMARY KEY (logical):
       ProjectId

   DIMENSION LINKS:
       FactHomeownerTaxCreditPhase.TaxCreditHomeownerId → DimHomeownerProjectAttributes.TaxCreditHomeownerId

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   ProjectId                      INT         -- Primary key from tblProject
   TaxCreditHomeownerId           INT         -- FK to tblTaxCreditHomeowner
   ProjectNum                     NVARCHAR    -- Internal project number (for internal lookups)
   ProjectName                    NVARCHAR    -- Name/title of the project
   Comment                        NVARCHAR    -- General project comment text
   ExemptFromProgramFees          BIT         -- 1 if household income is under $60K (IsHouseholdIncomeUnderSixtyK); used to determine program fee exemption
   IncomeProducingComponent       BIT         -- 1 if the property has a multi-family / income-producing component (IsHouseMultiFamily)
   ===========================================================================
*/

SELECT
    p.ProjectId,
    p.TaxCreditHomeownerId,
    p.ProjectNum,
    p.ProjectName,
    p.Comment,
    ttch.IsHouseholdIncomeUnderSixtyK as ExemptFromProgramFees,
    ttch.IsHouseMultiFamily as IncomeProducingComponent
FROM dbo.tblProject p
INNER JOIN tblTaxCreditHomeowner ttch
    ON p.TaxCreditHomeownerId = ttch.TaxCreditHomeownerId;

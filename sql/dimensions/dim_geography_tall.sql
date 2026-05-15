
/* ===========================================================================
   VIEW: DimGeography (Tall Format) — Optimized
   PURPOSE:
       Provides geography attributes for each USN (Unique Site Number) linked
       to Tax Credit projects (commercial and homeowner). Each USN appears on
       multiple rows—one per geography type—for flexible filtering in Power BI.

   GRAIN:
       One row per USNId + GeographyType

   PRIMARY KEY (logical):
       GeographyKey

   DIMENSION LINKS:
       FactTaxCreditPhase.USNId → DimGeography.USNId

   PERFORMANCE NOTES (vs. dim_geography_tall.sql):
       1. TaxCreditUSNs CTE pre-filters to ~12k relevant USNs before any spatial
          work — spatial intersects run on the small set, not all 500k+ USNs.
          STIntersects is not sargable so the optimizer cannot reorder it; the
          two-CTE split makes the filter order explicit.
       2. CROSS APPLY VALUES replaces 7x UNION ALL — USNGeographies CTE is read
          once instead of seven times.
       3. WITH (NOLOCK) on all CRIS.dbo tables — reduces lock contention during
          business hours. NOT applied to CRISGIS (geometry LOB corruption risk).
       4. OPTION (MAXDOP 2) — caps parallelism to limit server load from the
          four spatial intersect operations.

   ---------------------------------------------------------------------------
   COLUMN DEFINITIONS
   ---------------------------------------------------------------------------
   GeographyKey            NVARCHAR     -- Surrogate key (USNId + '-' + GeographyType)
   USNId                   INT           -- Primary key for joining to facts
   USNNum                  NVARCHAR      -- Human-readable USN identifier
   GeographyType            NVARCHAR      -- Type of geography (County, REDC, etc.)
   GeographyName            NVARCHAR      -- Geography value
   GeographyNumber          INT           -- Integer value of GeographyName for district types; NULL for named geographies
   CombinedGeographyLabel   NVARCHAR      -- Display label: GeographyType + ' - ' + GeographyName
   TypeRank                 INT           -- Sort priority by type (Congressional=1000, Assembly=2000, Senate=3000, County=4000, MCD=5000, OPRHP=6000, REDC=7000)
   InTypeSortOrder          INT           -- Sort rank within type: district number if numeric, else alphabetical rank
   TypeGroupedSortOrder     INT           -- Global sort key: (TypeRank × 10000) + InTypeSortOrder
   ===========================================================================
*/

-- ==========================================
-- Step 1: Narrow to only USNs used in Tax Credit projects (~12k rows)
--         Done entirely within CRIS — no spatial work yet.
-- ==========================================
WITH TaxCreditUSNs AS (
    SELECT DISTINCT
        tu.USNId,
        tu.USNNum
    FROM CRIS.dbo.tblUSN tu WITH (NOLOCK)
    INNER JOIN CRIS.dbo.xrfProjectUSN xpu WITH (NOLOCK)
        ON tu.USNId = xpu.USNId AND xpu.Active = 1
    INNER JOIN CRIS.dbo.tblProject tp WITH (NOLOCK)
        ON xpu.ProjectId = tp.ProjectId AND tp.Active = 1
    LEFT JOIN CRIS.dbo.tblTaxCreditCommercial ttc WITH (NOLOCK)
        ON tp.TaxCreditCommercialId = ttc.TaxCreditCommercialId AND ttc.Active = 1
    LEFT JOIN CRIS.dbo.tblTaxCreditHomeowner tth WITH (NOLOCK)
        ON tp.TaxCreditHomeownerId = tth.TaxCreditHomeownerId AND tth.Active = 1
    WHERE tu.Active = 1
      AND (ttc.TaxCreditCommercialId IS NOT NULL OR tth.TaxCreditHomeownerId IS NOT NULL)
),

-- ==========================================
-- Step 2: Spatial intersects against the ~12k filtered USNs only
-- ==========================================
USNGeographies AS (
    SELECT
        tc.USNId,
        gu.USNNum,

        -- Local government geographies
        MCDName,
        MCDType,
        CountyName,

        -- Legislative districts (via spatial intersects)
        CAST(gcd.District AS VARCHAR) AS CongressionalDistrict,
        asm.DISTRICT AS AssemblyDistrict,
        sen.DISTRICT AS SenateDistrict,

        -- OPRHP administrative region
        opr.REG AS OPRHPRegion,

        -- REDC region derived from CountyName
        CASE
            WHEN CountyName IN ('Allegany', 'Cattaraugus', 'Chautauqua', 'Erie', 'Niagara') THEN 'Western New York'
            WHEN CountyName IN ('Genesee', 'Livingston', 'Monroe', 'Ontario', 'Orleans', 'Seneca', 'Wayne', 'Wyoming', 'Yates') THEN 'Finger Lakes'
            WHEN CountyName IN ('Broome', 'Chemung', 'Chenango', 'Delaware', 'Schuyler', 'Steuben', 'Tioga', 'Tompkins') THEN 'Southern Tier'
            WHEN CountyName IN ('Cayuga', 'Cortland', 'Madison', 'Onondaga', 'Oswego') THEN 'Central New York'
            WHEN CountyName IN ('Fulton', 'Herkimer', 'Montgomery', 'Oneida', 'Otsego', 'Schoharie') THEN 'Mohawk Valley'
            WHEN CountyName IN ('Clinton', 'Essex', 'Franklin', 'Hamilton', 'Jefferson', 'Lewis', 'St. Lawrence') THEN 'North Country'
            WHEN CountyName IN ('Albany', 'Columbia', 'Greene', 'Saratoga', 'Schenectady', 'Rensselaer', 'Warren', 'Washington') THEN 'Capital Region'
            WHEN CountyName IN ('Dutchess', 'Orange', 'Putnam', 'Rockland', 'Sullivan', 'Ulster', 'Westchester') THEN 'Mid-Hudson'
            WHEN CountyName IN ('Bronx', 'Kings', 'New York', 'Richmond', 'Queens') THEN 'New York City'
            WHEN CountyName IN ('Nassau', 'Suffolk') THEN 'Long Island'
        END AS REDC,

        ROW_NUMBER() OVER (PARTITION BY gu.USNNum ORDER BY gcd.District) AS rn

    FROM TaxCreditUSNs tc
    INNER JOIN CRISGIS.dbo.ViewUSNBldgPoint gu
        ON tc.USNNum = gu.USNNum

    -- Spatial intersects run only for the ~12k filtered USNs
    LEFT JOIN CRISGIS.dbo.NYCONGRESS gcd
        ON gu.Shape.STIntersects(gcd.Shape) = 1
    LEFT JOIN CRISGIS.dbo.NYS_ASSEMBLY asm
        ON gu.Shape.STIntersects(asm.Shape) = 1
    LEFT JOIN CRISGIS.dbo.NYS_SENATE sen
        ON gu.Shape.STIntersects(sen.Shape) = 1
    LEFT JOIN CRISGIS.dbo.OPRHP_REGIONS opr
        ON gu.Shape.STIntersects(opr.Shape) = 1

    -- MCD and County name lookups (CRIS side, small tables)
    INNER JOIN CRIS.dbo.xrfUSNMCD xum WITH (NOLOCK)
        ON tc.USNId = xum.USNId AND xum.Active = 1
    INNER JOIN lutMCD lm WITH (NOLOCK)
        ON xum.MCDCode = lm.MCDCode AND lm.Active = 1
    INNER JOIN lutCounty lc WITH (NOLOCK)
        ON lm.CountyCode = lc.CountyCode AND lc.Active = 1
)

-- ==========================================
-- Step 3: Unpivot wide fields into tall format, then derive sort columns
-- ==========================================
,Tall AS (
    SELECT
        USNId,
        USNNum,
        GeographyType,
        GeographyName,
        TRY_CAST(GeographyName AS INT)         AS GeographyNumber,
        GeographyType + N' - ' + GeographyName AS CombinedGeographyLabel,
        CASE GeographyType
            WHEN 'Congressional District' THEN 1000
            WHEN 'Assembly District'      THEN 2000
            WHEN 'Senate District'        THEN 3000
            WHEN 'County'                 THEN 4000
            WHEN 'MCD'                    THEN 5000
            WHEN 'OPRHP Region'           THEN 6000
            WHEN 'REDC'                   THEN 7000
            ELSE 9000
        END AS TypeRank,
        DENSE_RANK() OVER (
            PARTITION BY GeographyType
            ORDER BY GeographyName
        ) AS AlphaRank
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
    WHERE rn = 1
      AND GeographyName IS NOT NULL
)

SELECT
    CONCAT(USNId, '-', GeographyType)                         AS GeographyKey,
    USNId,
    USNNum,
    GeographyType,
    GeographyName,
    GeographyNumber,
    CombinedGeographyLabel,
    TypeRank,
    COALESCE(GeographyNumber, AlphaRank)                      AS InTypeSortOrder,
    (TypeRank * 10000) + COALESCE(GeographyNumber, AlphaRank) AS TypeGroupedSortOrder
FROM Tall
ORDER BY TypeGroupedSortOrder, USNNum
OPTION (MAXDOP 2);

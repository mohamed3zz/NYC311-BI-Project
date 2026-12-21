USE BI_NYC311_Project;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dw')
    EXEC('CREATE SCHEMA dw');
GO

IF OBJECT_ID('dw.DimAgency', 'U') IS NOT NULL DROP TABLE dw.DimAgency;
CREATE TABLE dw.DimAgency (
    AgencyKey INT IDENTITY(1,1) PRIMARY KEY,
    AgencyCode VARCHAR(50) NOT NULL UNIQUE
);

IF OBJECT_ID('dw.DimComplaintType', 'U') IS NOT NULL DROP TABLE dw.DimComplaintType;
CREATE TABLE dw.DimComplaintType (
    ComplaintTypeKey INT IDENTITY(1,1) PRIMARY KEY,
    ComplaintType NVARCHAR(255) NOT NULL,
    Descriptor NVARCHAR(1000) NOT NULL,
    CONSTRAINT UQ_DimComplaint UNIQUE (ComplaintType, Descriptor)
);

IF OBJECT_ID('dw.DimLocation', 'U') IS NOT NULL DROP TABLE dw.DimLocation;
CREATE TABLE dw.DimLocation (
    LocationKey INT IDENTITY(1,1) PRIMARY KEY,
    Borough NVARCHAR(50) NOT NULL,
    IncidentZip VARCHAR(30) NOT NULL,
    LocationType NVARCHAR(255) NOT NULL,
    CONSTRAINT UQ_DimLocation UNIQUE (Borough, IncidentZip, LocationType)
);

IF OBJECT_ID('dw.DimDate', 'U') IS NOT NULL DROP TABLE dw.DimDate;
CREATE TABLE dw.DimDate (
    DateKey INT PRIMARY KEY,          -- YYYYMMDD
    FullDate DATE NOT NULL UNIQUE,
    [Year] INT NOT NULL,
    [Quarter] TINYINT NOT NULL,
    [Month] TINYINT NOT NULL,
    MonthName VARCHAR(20) NOT NULL,
    [Day] TINYINT NOT NULL,
    DayName VARCHAR(20) NOT NULL,
    IsWeekend BIT NOT NULL
);

IF OBJECT_ID('dw.FactServiceRequests', 'U') IS NOT NULL DROP TABLE dw.FactServiceRequests;
CREATE TABLE dw.FactServiceRequests (
    ServiceRequestFactKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    UniqueKey BIGINT NOT NULL,
    AgencyKey INT NOT NULL REFERENCES dw.DimAgency(AgencyKey),
    ComplaintTypeKey INT NOT NULL REFERENCES dw.DimComplaintType(ComplaintTypeKey),
    LocationKey INT NOT NULL REFERENCES dw.DimLocation(LocationKey),
    CreatedDateKey INT NULL REFERENCES dw.DimDate(DateKey),
    ClosedDateKey INT NULL REFERENCES dw.DimDate(DateKey),
    CreatedDateTime DATETIME2(0) NULL,
    ClosedDateTime DATETIME2(0) NULL,
    ResolutionHours DECIMAL(12,2) NULL,
    IsClosed BIT NOT NULL
);
GO

INSERT INTO dw.DimAgency (AgencyCode)
SELECT DISTINCT
    COALESCE(NULLIF(LTRIM(RTRIM(AgencyRaw)), ''), 'Unknown')
FROM stg.NYC311_Raw;


INSERT INTO dw.DimComplaintType (ComplaintType, Descriptor)
SELECT DISTINCT
    COALESCE(NULLIF(LTRIM(RTRIM(ComplaintTypeRaw)), ''), 'Unknown'),
    COALESCE(NULLIF(LTRIM(RTRIM(DescriptorRaw)), ''), 'Unknown')
FROM stg.NYC311_Raw;


INSERT INTO dw.DimLocation (Borough, IncidentZip, LocationType)
SELECT DISTINCT
    UPPER(COALESCE(NULLIF(LTRIM(RTRIM(BoroughRaw)), ''), 'UNKNOWN')),
    COALESCE(NULLIF(LTRIM(RTRIM(IncidentZipRaw)), ''), 'Unknown'),
    COALESCE(NULLIF(LTRIM(RTRIM(LocationTypeRaw)), ''), 'Unknown')
FROM stg.NYC311_Raw;


WITH ParsedDates AS (
    SELECT
        TRY_CAST(UniqueKeyRaw AS BIGINT) AS UniqueKey,
        COALESCE(NULLIF(LTRIM(RTRIM(AgencyRaw)), ''), 'Unknown') AS AgencyCode,
        COALESCE(NULLIF(LTRIM(RTRIM(ComplaintTypeRaw)), ''), 'Unknown') AS ComplaintType,
        COALESCE(NULLIF(LTRIM(RTRIM(DescriptorRaw)), ''), 'Unknown') AS Descriptor,
        UPPER(COALESCE(NULLIF(LTRIM(RTRIM(BoroughRaw)), ''), 'UNKNOWN')) AS Borough,
        COALESCE(NULLIF(LTRIM(RTRIM(IncidentZipRaw)), ''), 'Unknown') AS IncidentZip,
        COALESCE(NULLIF(LTRIM(RTRIM(LocationTypeRaw)), ''), 'Unknown') AS LocationType,
        COALESCE(
            TRY_CONVERT(DATETIME2(0), CreatedDateRaw, 101), -- MM/DD/YYYY hh:mm:ss AM/PM
            TRY_CONVERT(DATETIME2(0), CreatedDateRaw, 1),   -- MM/DD/YY hh:mm:ss AM/PM
            TRY_CAST(CreatedDateRaw AS DATETIME2(0))
        ) AS CreatedDT,
        COALESCE(
            TRY_CONVERT(DATETIME2(0), ClosedDateRaw, 101),
            TRY_CONVERT(DATETIME2(0), ClosedDateRaw, 1),
            TRY_CAST(ClosedDateRaw AS DATETIME2(0))
        ) AS ClosedDT
    FROM stg.NYC311_Raw
)
SELECT *
INTO #ParsedNYC311
FROM ParsedDates;



WITH AllDates AS (
    SELECT CAST(CreatedDT AS DATE) AS Dt FROM #ParsedNYC311 WHERE CreatedDT IS NOT NULL
    UNION
    SELECT CAST(ClosedDT AS DATE) AS Dt FROM #ParsedNYC311 WHERE ClosedDT IS NOT NULL
)
INSERT INTO dw.DimDate (DateKey, FullDate, [Year], [Quarter], [Month], MonthName, [Day], DayName, IsWeekend)
SELECT
    CAST(CONVERT(VARCHAR(8), Dt, 112) AS INT),
    Dt,
    YEAR(Dt),
    DATEPART(QUARTER, Dt),
    MONTH(Dt),
    DATENAME(MONTH, Dt),
    DAY(Dt),
    DATENAME(WEEKDAY, Dt),
    CASE WHEN DATENAME(WEEKDAY, Dt) IN ('Saturday', 'Sunday') THEN 1 ELSE 0 END
FROM AllDates;



INSERT INTO dw.FactServiceRequests (
    UniqueKey, AgencyKey, ComplaintTypeKey, LocationKey,
    CreatedDateKey, ClosedDateKey, CreatedDateTime, ClosedDateTime,
    ResolutionHours, IsClosed
)
SELECT
    p.UniqueKey,
    a.AgencyKey,
    c.ComplaintTypeKey,
    l.LocationKey,
    CASE WHEN p.CreatedDT IS NOT NULL THEN CAST(CONVERT(VARCHAR(8), CAST(p.CreatedDT AS DATE), 112) AS INT) END,
    CASE WHEN p.ClosedDT IS NOT NULL THEN CAST(CONVERT(VARCHAR(8), CAST(p.ClosedDT AS DATE), 112) AS INT) END,
    p.CreatedDT,
    p.ClosedDT,
    CASE
        WHEN p.CreatedDT IS NOT NULL AND p.ClosedDT IS NOT NULL AND p.ClosedDT >= p.CreatedDT
            THEN CAST(DATEDIFF(MINUTE, p.CreatedDT, p.ClosedDT) / 60.0 AS DECIMAL(12,2))
        ELSE NULL
    END,
    CASE WHEN p.ClosedDT IS NOT NULL THEN 1 ELSE 0 END
FROM #ParsedNYC311 p
JOIN dw.DimAgency a
    ON a.AgencyCode = p.AgencyCode
JOIN dw.DimComplaintType c
    ON c.ComplaintType = p.ComplaintType AND c.Descriptor = p.Descriptor
JOIN dw.DimLocation l
    ON l.Borough = p.Borough AND l.IncidentZip = p.IncidentZip AND l.LocationType = p.LocationType
WHERE p.UniqueKey IS NOT NULL;

DROP TABLE #ParsedNYC311;
GO



SELECT 'stg.NYC311_Raw' AS TableName, COUNT(*) AS RowCount FROM stg.NYC311_Raw
UNION ALL
SELECT 'dw.FactServiceRequests', COUNT(*) FROM dw.FactServiceRequests
UNION ALL
SELECT 'dw.DimAgency', COUNT(*) FROM dw.DimAgency
UNION ALL
SELECT 'dw.DimComplaintType', COUNT(*) FROM dw.DimComplaintType
UNION ALL
SELECT 'dw.DimLocation', COUNT(*) FROM dw.DimLocation
UNION ALL
SELECT 'dw.DimDate', COUNT(*) FROM dw.DimDate;

SELECT
    SUM(CASE WHEN CreatedDateTime IS NULL THEN 1 ELSE 0 END) AS NullCreatedDT,
    SUM(CASE WHEN ClosedDateTime IS NULL THEN 1 ELSE 0 END) AS NullClosedDT,
    SUM(CASE WHEN ResolutionHours IS NULL AND IsClosed = 1 THEN 1 ELSE 0 END) AS ClosedWithoutDuration
FROM dw.FactServiceRequests;
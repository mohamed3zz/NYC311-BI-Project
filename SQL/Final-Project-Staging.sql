
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'stg')
    EXEC('CREATE SCHEMA stg');
GO

IF OBJECT_ID('stg.NYC311_Raw', 'U') IS NOT NULL
    DROP TABLE stg.NYC311_Raw;
GO

CREATE TABLE stg.NYC311_Raw (
    UniqueKeyRaw      NVARCHAR(50)   NULL,
    CreatedDateRaw    NVARCHAR(60)   NULL,
    ClosedDateRaw     NVARCHAR(60)   NULL,
    AgencyRaw         NVARCHAR(50)   NULL,
    ComplaintTypeRaw  NVARCHAR(200)  NULL,
    DescriptorRaw     NVARCHAR(300)  NULL,
    LocationTypeRaw   NVARCHAR(150)  NULL,
    IncidentZipRaw    NVARCHAR(30)   NULL,
    BoroughRaw        NVARCHAR(100)  NULL
);
GO
CREATE OR ALTER VIEW dw.vw_ServiceRequests_Report AS
SELECT
    f.ServiceRequestFactKey,
    f.UniqueKey,
    d.FullDate              AS CreatedDate,
    d.Year                  AS CreatedYear,
    d.Month                 AS CreatedMonth,
    d.MonthName             AS CreatedMonthName,
    d.IsWeekend             AS IsCreatedOnWeekend,
    a.AgencyCode,
    c.ComplaintType,
    c.Descriptor,
    l.Borough,
    l.LocationType,
    l.IncidentZip,
    f.IsClosed,
    f.ResolutionHours
FROM dw.FactServiceRequests AS f
INNER JOIN dw.DimDate          AS d ON f.CreatedDateKey     = d.DateKey
INNER JOIN dw.DimAgency        AS a ON f.AgencyKey          = a.AgencyKey
INNER JOIN dw.DimComplaintType AS c ON f.ComplaintTypeKey = c.ComplaintTypeKey
INNER JOIN dw.DimLocation      AS l ON f.LocationKey      = l.LocationKey;
GO

SELECT TOP (10) *
FROM dw.vw_ServiceRequests_Report;
GO
-- =========================================================
-- Q1 (LEFT JOIN): In a selected year and month, how many requests were created at each borough, including boroughs with zero matching requests?
-- Note: Time filter is placed inside the JOIN condition; inactive/zero months stay 0.
-- =========================================================
SELECT
    l.Borough,
    COUNT(f.ServiceRequestFactKey) AS MatchingRequests
FROM dw.DimLocation AS l
LEFT JOIN dw.FactServiceRequests AS f
    ON l.LocationKey = f.LocationKey
   AND f.CreatedDateKey >= 20150501
   AND f.CreatedDateKey <  20150601
GROUP BY
    l.Borough
ORDER BY
    MatchingRequests DESC,
    l.Borough;
GO

-- =========================================================
-- Q2 (Non-correlated subquery): Which complaint types had more total
-- requests than the overall average per complaint type across the dataset?
-- Note: Benchmark is calculated independently in the subquery.
-- =========================================================
SELECT
    c.ComplaintType,
    COUNT(*) AS TotalRequests
FROM dw.FactServiceRequests AS f
INNER JOIN dw.DimComplaintType AS c
    ON f.ComplaintTypeKey = c.ComplaintTypeKey
GROUP BY
    c.ComplaintType
HAVING COUNT(*) > (
    SELECT AVG(CAST(ComplaintCount AS FLOAT))
    FROM (
        SELECT COUNT(*) AS ComplaintCount
        FROM dw.FactServiceRequests
        GROUP BY ComplaintTypeKey
    ) AS SubCounts
)
ORDER BY
    TotalRequests DESC;
GO


-- =========================================================
-- Q3 (Correlated subquery): In which months did each borough exceed
-- its own average monthly request volume?
-- Note: Inner query correlates Borough with the outer monthly aggregation.
-- =========================================================
WITH MonthlyBorough AS (
    SELECT
        l.Borough,
        d.Year,
        d.Month,
        d.MonthName,
        COUNT(*) AS MonthlyRequests
    FROM dw.FactServiceRequests AS f
    INNER JOIN dw.DimLocation AS l ON f.LocationKey    = l.LocationKey
    INNER JOIN dw.DimDate     AS d ON f.CreatedDateKey = d.DateKey
    GROUP BY
        l.Borough,
        d.Year,
        d.Month,
        d.MonthName
)
SELECT
    mb.Borough,
    mb.Year,
    mb.Month,
    mb.MonthName,
    mb.MonthlyRequests
FROM MonthlyBorough AS mb
WHERE mb.MonthlyRequests > (
    SELECT AVG(CAST(inner_mb.MonthlyRequests AS FLOAT))
    FROM MonthlyBorough AS inner_mb
    WHERE inner_mb.Borough = mb.Borough
)
ORDER BY
    mb.Borough,
    mb.Year,
    mb.Month;
GO


-- =========================================================
-- Q4 (Window function): How do complaint types rank by request volume
-- within each borough using DENSE_RANK()?
-- =========================================================
WITH BoroughComplaintCounts AS (
    SELECT
        l.Borough,
        c.ComplaintType,
        COUNT(*) AS RequestCount
    FROM dw.FactServiceRequests AS f
    INNER JOIN dw.DimLocation      AS l ON f.LocationKey      = l.LocationKey
    INNER JOIN dw.DimComplaintType AS c ON f.ComplaintTypeKey = c.ComplaintTypeKey
    GROUP BY
        l.Borough,
        c.ComplaintType
)
SELECT
    Borough,
    ComplaintType,
    RequestCount,
    DENSE_RANK() OVER (
        PARTITION BY Borough
        ORDER BY RequestCount DESC
    ) AS RankInBorough
FROM BoroughComplaintCounts
ORDER BY
    Borough,
    RankInBorough,
    RequestCount DESC;
GO
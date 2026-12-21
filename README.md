# NYC 311 Service Requests — End-to-End BI Project

An end-to-end Business Intelligence pipeline analyzing **300,698** NYC 311 service requests using **SQL Server 2022**, **SSIS**, and **Power BI Desktop**. The project covers raw CSV ingestion, ETL processing, Star Schema data warehousing, DAX modeling, and an interactive dark-mode executive dashboard.

---

## 📌 Project Overview

- **Dataset:** `NYC311data.csv` (300,698 records)
- **Database:** `BI_NYC311_Project` on SQL Server (`desktop-1ducjha\sqlexpress`)
- **Architecture:** Staging Layer (`stg`) → Data Warehouse Star Schema (`dw`) → Power BI Semantic Model
- **Key Findings:**
  - **Total Requests:** 300,698
  - **Closure Rate:** 100% (all records in this sample are closed)
  - **Average Resolution Time:** 4.31 hours
  - **Top Issues:** Blocked Driveway, Illegal Parking, Noise complaints, and Derelict Vehicle
  - **Primary Location Type:** Street/Sidewalk accounts for the majority of requests (~249,299)
  - **Top Borough:** Brooklyn, followed by Queens and Manhattan

---

## 🏗️ Data Pipeline & Architecture

1. **ETL & Staging (`SSIS`)**
   - Extracted raw data from `D:\data\NYC311data.csv` into `stg.NYC311_Raw`.
   - Resolved flat-file text truncation issues by expanding `OutputColumnWidth` and fixed column synchronization warnings.
2. **Data Warehouse (`SQL Server`)**
   - Built the `dw` schema using `02_Warehouse.sql`.
   - Created surrogate keys, cleaned date/time columns, and calculated `ResolutionHours` and `IsClosed`.
3. **Semantic Model & Visualization (`Power BI`)**
   - Imported the 5 warehouse tables (`Import` mode) and removed SQL Server navigation columns in Power Query.
   - Configured a clean `*:1` Star Schema with **Single** cross-filter direction.
   - Implemented role-playing date relationships (`CreatedDateKey` active, `ClosedDateKey` inactive).

---

## ⭐ Star Schema

| Table | Type | Key Columns / Role |
| :--- | :--- | :--- |
| `stg.NYC311_Raw` | Staging | Raw CSV landing table |
| `dw.FactServiceRequests` | Fact | `ServiceRequestFactKey`, `UniqueKey`, `AgencyKey`, `ComplaintTypeKey`, `LocationKey`, `CreatedDateKey`, `ClosedDateKey`, `ResolutionHours`, `IsClosed` |
| `dw.DimDate` | Dimension | `DateKey`, `FullDate`, `Year`, `Month`, `MonthName`, `Quarter`, `Day`, `DayName`, `IsWeekend` |
| `dw.DimAgency` | Dimension | `AgencyKey`, `AgencyCode` (`NYPD` in this sample) |
| `dw.DimComplaintType` | Dimension | `ComplaintTypeKey`, `ComplaintType`, `Descriptor` |
| `dw.DimLocation` | Dimension | `LocationKey`, `Borough`, `IncidentZip`, `LocationType` |

---

## 📐 Core DAX Measures

```DAX
Total Requests = COUNTROWS('dw FactServiceRequests')

Closed Requests =
CALCULATE(
    [Total Requests],
    'dw FactServiceRequests'[IsClosed] = TRUE()
)

Open Requests = [Total Requests] - [Closed Requests]

Closure Rate % = DIVIDE([Closed Requests], [Total Requests])

Avg Resolution Hours = AVERAGE('dw FactServiceRequests'[ResolutionHours])

Median Resolution Hours = MEDIAN('dw FactServiceRequests'[ResolutionHours])

Closed by Close Date =
CALCULATE(
    [Total Requests],
    USERELATIONSHIP('dw FactServiceRequests'[ClosedDateKey], 'dw DimDate'[DateKey])
)

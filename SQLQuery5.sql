USE SQL_CHALLENGE_ARTAYOB;
GO

-- ===========================================
-- PHASE 1: DATA COLLECTION
-- ===========================================

-- 1. Create Staging Table
IF OBJECT_ID('bookings_stage', 'U') IS NOT NULL DROP TABLE bookings_stage;
CREATE TABLE bookings_stage (
    [Date] VARCHAR(20),
    [Time] VARCHAR(20),
    Booking_ID VARCHAR(50),
    Booking_Status VARCHAR(50),
    Customer_ID VARCHAR(50),
    Vehicle_Type VARCHAR(50),
    Pickup_Location VARCHAR(100),
    Drop_Location VARCHAR(100),
    Avg_VTAT VARCHAR(50),
    Avg_CTAT VARCHAR(50),
    Cancelled_Rides_by_Customer VARCHAR(50),
    Reason_for_cancelling_by_Customer VARCHAR(255),
    Cancelled_Rides_by_Driver VARCHAR(50),
    Driver_Cancellation_Reason VARCHAR(255),
    Incomplete_Rides VARCHAR(50),
    Incomplete_Rides_Reason VARCHAR(255),
    Booking_Value VARCHAR(50),
    Ride_Distance VARCHAR(50),
    Driver_Ratings VARCHAR(50),
    Customer_Rating VARCHAR(50),
    Payment_Method VARCHAR(50)
);

-- 2. Load CSV into Staging Table
BULK INSERT bookings_stage
FROM 'C:\Users\sakit\Desktop\Sql Assignment Artayob\NCR_Ride_bookings.csv'
WITH (
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    TABLOCK
);

-- 3. Create Final Typed Table
IF OBJECT_ID('bookings_raw', 'U') IS NOT NULL DROP TABLE bookings_raw;
SELECT
    TRY_CAST([Date] AS DATE) AS [Date],
    TRY_CAST([Time] AS TIME) AS [Time],
    Booking_ID,
    Booking_Status,
    Customer_ID,
    Vehicle_Type,
    Pickup_Location,
    Drop_Location,
    TRY_CAST(Avg_VTAT AS FLOAT) AS Avg_VTAT,
    TRY_CAST(Avg_CTAT AS FLOAT) AS Avg_CTAT,
    TRY_CAST(Cancelled_Rides_by_Customer AS INT) AS Cancelled_Rides_by_Customer,
    Reason_for_cancelling_by_Customer,
    TRY_CAST(Cancelled_Rides_by_Driver AS INT) AS Cancelled_Rides_by_Driver,
    Driver_Cancellation_Reason,
    TRY_CAST(Incomplete_Rides AS INT) AS Incomplete_Rides,
    Incomplete_Rides_Reason,
    TRY_CAST(Booking_Value AS FLOAT) AS Booking_Value,
    TRY_CAST(Ride_Distance AS FLOAT) AS Ride_Distance,
    TRY_CAST(Driver_Ratings AS FLOAT) AS Driver_Ratings,
    TRY_CAST(Customer_Rating AS FLOAT) AS Customer_Rating,
    Payment_Method
INTO bookings_raw
FROM bookings_stage;

-- 4. Clean Data
IF OBJECT_ID('bookings_clean', 'U') IS NOT NULL DROP TABLE bookings_clean;
SELECT *
INTO bookings_clean
FROM bookings_raw
WHERE Booking_ID IS NOT NULL
  AND Booking_Status IS NOT NULL
  AND Booking_Value IS NOT NULL
  AND Customer_ID IS NOT NULL;

-- 5. Missing Value Percentage per Column
-- Missing value % for each column
SELECT 
    'Date' AS ColumnName,
    100.0 * SUM(CASE WHEN [Date] IS NULL OR LTRIM(RTRIM([Date]))='' THEN 1 ELSE 0 END) / COUNT(*) AS MissingPct
FROM bookings_stage
UNION ALL
SELECT 
    'Time',
    100.0 * SUM(CASE WHEN [Time] IS NULL OR LTRIM(RTRIM([Time]))='' THEN 1 ELSE 0 END) / COUNT(*) 
FROM bookings_stage
UNION ALL
SELECT 
    'Booking_ID',
    100.0 * SUM(CASE WHEN Booking_ID IS NULL OR LTRIM(RTRIM(Booking_ID))='' THEN 1 ELSE 0 END) / COUNT(*) 
FROM bookings_stage
UNION ALL
SELECT 
    'Booking_Status',
    100.0 * SUM(CASE WHEN Booking_Status IS NULL OR LTRIM(RTRIM(Booking_Status))='' THEN 1 ELSE 0 END) / COUNT(*) 
FROM bookings_stage
-- keep repeating for all columns...


-- ===========================================
-- PHASE 2: DATA PREPARATION
-- ===========================================

-- Deduplication
IF OBJECT_ID('bookings_dedup', 'U') IS NOT NULL DROP TABLE bookings_dedup;
WITH Ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY Booking_ID ORDER BY [Date], [Time]) AS rn
    FROM bookings_clean
)
SELECT *
INTO bookings_dedup
FROM Ranked
WHERE rn = 1;

-- Duplicate Counts
SELECT Booking_ID, COUNT(*) AS DupCount
FROM bookings_clean
GROUP BY Booking_ID
HAVING COUNT(*) > 1;

-- Row Counts
SELECT COUNT(*) AS RowCount_Before FROM bookings_clean;
SELECT COUNT(*) AS RowCount_After FROM bookings_dedup;

-- Feature Engineering
ALTER TABLE bookings_dedup
ADD pickup_ts DATETIME,
    Day_Of_Week VARCHAR(20),
    Hour_Of_Day INT,
    Route VARCHAR(255),
    Payment_Method_Norm VARCHAR(50);

UPDATE bookings_dedup
SET pickup_ts = CAST([Date] AS DATETIME) + CAST([Time] AS DATETIME),
    Day_Of_Week = DATENAME(WEEKDAY, [Date]),
    Hour_Of_Day = DATEPART(HOUR, [Time]),
    Route = Pickup_Location + ' -> ' + Drop_Location,
    Payment_Method_Norm = UPPER(LTRIM(RTRIM(Payment_Method)));

-- ===========================================
-- PHASE 3: DATA EXPLORATION
-- ===========================================

-- Fare Distribution
SELECT Fare_Bucket,
       COUNT(*) AS Ride_Count,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 2) AS Pct
FROM (
    SELECT CASE 
               WHEN Booking_Value < 100 THEN '<100'
               WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
               WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
               ELSE '>=300'
           END AS Fare_Bucket
    FROM bookings_dedup
) t
GROUP BY Fare_Bucket;

-- Vehicle Type × Booking Status
SELECT Vehicle_Type,
       Booking_Status,
       COUNT(*) AS Ride_Count,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY Vehicle_Type), 2) AS RowPct,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY Booking_Status), 2) AS ColPct
FROM bookings_dedup
GROUP BY Vehicle_Type, Booking_Status;

-- Correlation Components
SELECT 
    COUNT(*) AS n,
    SUM(Ride_Distance) AS SumX,
    SUM(Booking_Value) AS SumY,
    SUM(Ride_Distance * Booking_Value) AS SumXY,
    SUM(Ride_Distance * Ride_Distance) AS SumX2,
    SUM(Booking_Value * Booking_Value) AS SumY2
FROM bookings_dedup
WHERE Ride_Distance IS NOT NULL AND Booking_Value IS NOT NULL;

-- Payment Method Quartiles
SELECT DISTINCT Payment_Method_Norm,
       PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) OVER (PARTITION BY Payment_Method_Norm) AS Q1,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY Booking_Value) OVER (PARTITION BY Payment_Method_Norm) AS Median,
       PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) OVER (PARTITION BY Payment_Method_Norm) AS Q3,
       MIN(Booking_Value) OVER (PARTITION BY Payment_Method_Norm) AS MinVal,
       MAX(Booking_Value) OVER (PARTITION BY Payment_Method_Norm) AS MaxVal
FROM bookings_dedup;

-- ===========================================
-- PHASE 4: STATISTICAL ANALYSIS
-- ===========================================

-- Descriptive Stats
SELECT 
    AVG(Booking_Value) AS MeanVal,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS MedianVal,
    STDEV(Booking_Value) AS StdDevVal,
    MIN(Booking_Value) AS MinVal,
    MAX(Booking_Value) AS MaxVal
FROM bookings_dedup
Group by Booking_Value;

-- Correlation
SELECT 
    (COUNT(*)*SUM(Ride_Distance*Booking_Value) - SUM(Ride_Distance)*SUM(Booking_Value)) /
    SQRT( (COUNT(*)*SUM(Ride_Distance*Ride_Distance) - POWER(SUM(Ride_Distance),2)) *
          (COUNT(*)*SUM(Booking_Value*Booking_Value) - POWER(SUM(Booking_Value),2)) ) AS CorrVal
FROM bookings_dedup
WHERE Ride_Distance IS NOT NULL AND Booking_Value IS NOT NULL;

-- Outlier Detection
WITH Quartiles AS (
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q3
    FROM bookings_dedup
)
SELECT Booking_ID, Route, Booking_Value
FROM bookings_dedup
CROSS JOIN (SELECT DISTINCT Q1, Q3 FROM Quartiles) q
WHERE Booking_Value > q.Q3 + 1.5 * (q.Q3 - q.Q1);

-- ===========================================
-- PHASE 5: ADVANCED ANALYSIS
-- ===========================================

-- Completion Rate by Vehicle Type
WITH StatusCount AS (
    SELECT Vehicle_Type,
           SUM(CASE WHEN Booking_Status='Completed' THEN 1 ELSE 0 END) AS Completed,
           SUM(CASE WHEN Booking_Status='Cancelled' THEN 1 ELSE 0 END) AS Cancelled,
           SUM(CASE WHEN Booking_Status='Incomplete' THEN 1 ELSE 0 END) AS Incomplete
    FROM bookings_dedup
    GROUP BY Vehicle_Type
)
SELECT Vehicle_Type,
       CAST(Completed AS FLOAT) / (Completed + Cancelled + Incomplete) AS Completion_Rate
FROM StatusCount;

-- Top 10 Routes by Booking Value
SELECT TOP 10 Route,
       SUM(Booking_Value) AS TotalVal,
       AVG(Booking_Value) AS AvgVal,
       COUNT(*) AS RideCount
FROM bookings_dedup
GROUP BY Route
ORDER BY TotalVal DESC;

-- Cancellation Forensics - Customer
SELECT TOP 5 
    COALESCE(NULLIF(LTRIM(RTRIM(Reason_for_cancelling_by_Customer)), ''), 'Unspecified') AS CancelReason,
    COUNT(*) AS Cnt,
    ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER(),2) AS Pct
FROM bookings_dedup
WHERE Booking_Status = 'Cancelled'
GROUP BY COALESCE(NULLIF(LTRIM(RTRIM(Reason_for_cancelling_by_Customer)), ''), 'Unspecified')
ORDER BY Cnt DESC;

-- Cancellation Forensics - Driver
SELECT TOP 5 
    COALESCE(NULLIF(LTRIM(RTRIM(Driver_Cancellation_Reason)), ''), 'Unspecified') AS CancelReason,
    COUNT(*) AS Cnt,
    ROUND(100.0*COUNT(*)/SUM(COUNT(*)) OVER(),2) AS Pct
FROM bookings_dedup
WHERE Booking_Status = 'Cancelled'
GROUP BY COALESCE(NULLIF(LTRIM(RTRIM(Driver_Cancellation_Reason)), ''), 'Unspecified')
ORDER BY Cnt DESC;

-- Service Levels by Hour
SELECT Top 4 Hour_Of_Day,
       AVG(Avg_VTAT) AS Avg_VTAT_Hourly,
       AVG(Avg_CTAT) AS Avg_CTAT_Hourly,
       COUNT(*) AS RideCount
FROM bookings_dedup
GROUP BY Hour_Of_Day
ORDER BY RideCount DESC;

-- Customer Cohorts
WITH FirstBooking AS (
    SELECT Customer_ID,
           CONVERT(CHAR(7), MIN(pickup_ts), 120) AS CohortMonth
    FROM bookings_dedup
    GROUP BY Customer_ID
)
SELECT CohortMonth, COUNT(*) AS CohortSize
FROM FirstBooking
GROUP BY CohortMonth
ORDER BY CohortMonth;

-- Churn Risk
SELECT 
    Customer_ID,
    First_Booking,
    Last_Booking,
    Total_Bookings,
    Days_Since_Last_Booking,
    CASE 
        WHEN MONTH(First_Booking) <= 3 AND MONTH(Last_Booking) <= 7 AND Total_Bookings <= 3 THEN 'High Risk'
        WHEN MONTH(Last_Booking) <= 7 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS Churn_Risk
FROM (
    SELECT 
        Customer_ID,
        MIN(pickup_ts) AS First_Booking,
        MAX(pickup_ts) AS Last_Booking,
        COUNT(*) AS Total_Bookings,
        DATEDIFF(DAY, MAX(pickup_ts), GETDATE()) AS Days_Since_Last_Booking
    FROM bookings_dedup
    GROUP BY Customer_ID
) AS CohortStats
ORDER BY Days_Since_Last_Booking DESC;

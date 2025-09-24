USE SQL_CHALLENGE_ARTAYOB;
Go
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
    Customer_ID,  -- ✅ Always keep it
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

-- 4. Clean Data (Remove Null Key Fields)
IF OBJECT_ID('bookings_clean', 'U') IS NOT NULL DROP TABLE bookings_clean;
SELECT *
INTO bookings_clean
FROM bookings_raw
WHERE Booking_ID IS NOT NULL
  AND Booking_Status IS NOT NULL
  AND Booking_Value IS NOT NULL
  AND Customer_ID IS NOT NULL;  -- ✅ Keep only rows with Customer_ID

-- 5. Remove Duplicates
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

-- ===========================================
-- PHASE 2: FEATURE ENGINEERING
-- ===========================================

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
SELECT
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END AS Fare_Bucket,
    COUNT(*) AS Ride_Count
FROM bookings_dedup
GROUP BY
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END;

-- Vehicle Type × Booking Status
SELECT Vehicle_Type, Booking_Status, COUNT(*) AS Ride_Count
FROM bookings_dedup
GROUP BY Vehicle_Type, Booking_Status;


SELECT TOP 20 Customer_ID, Booking_ID, Booking_Status, Vehicle_Type, Booking_Value
FROM bookings_dedup;

-- ===========================================
-- PHASE 4: STATISTICAL ANALYSIS
-- ===========================================

-- Descriptive Stats
SELECT 
    AVG(Booking_Value) AS MeanVal,
    STDEV(Booking_Value) AS StdDevVal
FROM bookings_dedup;

-- Outlier Detection
WITH Quartiles AS (
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q3
)
SELECT Booking_ID, Customer_ID, Booking_Value
FROM bookings_dedup, Quartiles
WHERE Booking_Value > Q3 + 1.5 * (Q3 - Q1);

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
       CAST(Completed AS FLOAT) / (Completed+Cancelled+Incomplete) AS Completion_Rate
FROM StatusCount;

-- Top 10 Routes by Booking Value
SELECT TOP 10 Route, SUM(Booking_Value) AS TotalVal
FROM bookings_dedup
GROUP BY Route
ORDER BY TotalVal DESC;

-- 5. Customer Cohorts and Churn
WITH FirstBooking AS (
    SELECT Customer_ID,
           CONVERT(CHAR(7), MIN(pickup_ts), 120) AS CohortMonth
    FROM bookings_dedup
    GROUP BY Customer_ID
)
SELECT CohortMonth,
       COUNT(*) AS CohortSize
FROM FirstBooking
GROUP BY CohortMonth
ORDER BY CohortMonth;

SELECT 
    Customer_ID,
    MIN(pickup_ts) AS First_Booking,
    MAX(pickup_ts) AS Last_Booking,
    COUNT(*) AS Total_Bookings,
    DATEDIFF(DAY, MAX(pickup_ts), GETDATE()) AS Days_Since_Last_Booking,
    CASE 
        WHEN MONTH(MIN(pickup_ts)) <= 3 AND MONTH(MAX(pickup_ts)) <= 7 AND COUNT(*) <= 3 THEN 'High Risk'
        WHEN MONTH(MAX(pickup_ts)) <= 7 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS Churn_Risk
FROM bookings_dedup
GROUP BY Customer_ID
ORDER BY Days_Since_Last_Booking DESC;

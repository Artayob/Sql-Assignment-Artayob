-- ===========================================
-- PHASE 5: ADVANCED ANALYSIS
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB;
GO

-- 1. Completion Rate by Vehicle Type
WITH StatusCount AS (
    SELECT Vehicle_Type,
           SUM(CASE WHEN Booking_Status='Completed' THEN 1 ELSE 0 END) AS Completed,
           SUM(CASE WHEN Booking_Status='Cancelled' THEN 1 ELSE 0 END) AS Cancelled,
           SUM(CASE WHEN Booking_Status='Incomplete' THEN 1 ELSE 0 END) AS Incomplete
    FROM bookings_dedup
    GROUP BY Vehicle_Type
)
SELECT Vehicle_Type,
       CAST(Completed AS FLOAT) / NULLIF((Completed+Cancelled+Incomplete),0) AS Completion_Rate
FROM StatusCount
ORDER BY Completion_Rate DESC;

-- 2. Top 10 Routes by Booking Value
SELECT TOP 10 
       Route,
       SUM(Booking_Value) AS TotalVal,
       AVG(Booking_Value) AS AvgVal,
       COUNT(*) AS RideCount
FROM bookings_dedup
GROUP BY Route
ORDER BY TotalVal DESC;

-- 3. Top 5 Cancel Reasons
-- Cancelation reasons
SELECT 
    'Customer' AS CancelType,
    Reason_for_cancelling_by_Customer AS CancelReason,
    COUNT(*) AS NumberOfCancellations
FROM bookings_dedup
WHERE Booking_Status = 'Cancelled'
  AND Reason_for_cancelling_by_Customer IS NOT NULL
  AND LTRIM(RTRIM(Reason_for_cancelling_by_Customer)) <> ''
GROUP BY Reason_for_cancelling_by_Customer

UNION ALL

SELECT 
    'Driver' AS CancelType,
    Driver_Cancellation_Reason AS CancelReason,
    COUNT(*) AS NumberOfCancellations
FROM bookings_dedup
WHERE Booking_Status = 'Cancelled'
  AND Driver_Cancellation_Reason IS NOT NULL
  AND LTRIM(RTRIM(Driver_Cancellation_Reason)) <> ''
GROUP BY Driver_Cancellation_Reason

UNION ALL

SELECT 
    'Incomplete' AS CancelType,
    Incomplete_Rides_Reason AS CancelReason,
    COUNT(*) AS NumberOfCancellations
FROM bookings_dedup
WHERE Booking_Status = 'Incomplete'
  AND Incomplete_Rides_Reason IS NOT NULL
  AND LTRIM(RTRIM(Incomplete_Rides_Reason)) <> ''
GROUP BY Incomplete_Rides_Reason

ORDER BY NumberOfCancellations DESC;

-- 4. Service Levels by Hour of Day
SELECT TOP 4 
       Hour_Of_Day,
       COUNT(*) AS RideCount,
       AVG(Avg_VTAT) AS Avg_VTAT,
       AVG(Avg_CTAT) AS Avg_CTAT
FROM bookings_dedup
GROUP BY Hour_Of_Day
ORDER BY RideCount DESC;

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

-- Churned Customers (2023 only, not in 2024)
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
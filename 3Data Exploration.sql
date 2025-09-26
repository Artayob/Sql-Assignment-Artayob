-- ===========================================
-- PHASE 3: DATA EXPLORATION
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB;
GO

-- 1. Fare Distribution
SELECT
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END AS Fare_Bucket,
    COUNT(*) AS Ride_Count,
    100.0 * COUNT(*) / (SELECT COUNT(*) FROM bookings_dedup) AS Percentage
FROM bookings_dedup
GROUP BY
    CASE 
        WHEN Booking_Value < 100 THEN '<100'
        WHEN Booking_Value BETWEEN 100 AND 199.99 THEN '100-199.99'
        WHEN Booking_Value BETWEEN 200 AND 299.99 THEN '200-299.99'
        ELSE '>=300'
    END
ORDER BY Ride_Count DESC;

-- 2. Vehicle Type × Booking Status
WITH Counts AS (
    SELECT 
        Vehicle_Type,
        Booking_Status,
        COUNT(*) AS Count_Rides
    FROM bookings_dedup
    GROUP BY Vehicle_Type, Booking_Status
)
SELECT TOP 10
    Vehicle_Type,
    Booking_Status,
    Count_Rides,
    100.0 * Count_Rides / SUM(Count_Rides) OVER(PARTITION BY Vehicle_Type) AS Row_Percent,
    100.0 * Count_Rides / SUM(Count_Rides) OVER(PARTITION BY Booking_Status) AS Col_Percent
FROM Counts
ORDER BY Count_Rides DESC;

-- 3. Correlation Components
SELECT 
    COUNT(*) AS n,
    SUM(Ride_Distance) AS sum_x,
    SUM(Booking_Value) AS sum_y,
    SUM(Ride_Distance * Booking_Value) AS sum_xy,
    SUM(Ride_Distance * Ride_Distance) AS sum_x2,
    SUM(Booking_Value * Booking_Value) AS sum_y2
FROM bookings_dedup;

-- 4. Booking Value by Payment Method (Quantiles)
WITH Stats AS (
    SELECT 
        Payment_Method_Norm,
        MIN(Booking_Value) OVER(PARTITION BY Payment_Method_Norm) AS MinVal,
        MAX(Booking_Value) OVER(PARTITION BY Payment_Method_Norm) AS MaxVal,
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) 
            OVER (PARTITION BY Payment_Method_Norm) AS Q1,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Booking_Value) 
            OVER (PARTITION BY Payment_Method_Norm) AS Median,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) 
            OVER (PARTITION BY Payment_Method_Norm) AS Q3
    FROM bookings_dedup
)
SELECT DISTINCT
    Payment_Method_Norm,
    MinVal,
    MaxVal,
    Q1,
    Median,
    Q3
FROM Stats
ORDER BY Payment_Method_Norm;


SELECT Vehicle_Type, Booking_Status, COUNT(*) AS Ride_Count
FROM bookings_dedup
GROUP BY Vehicle_Type, Booking_Status;

SELECT TOP 20 Customer_ID, Booking_ID, Booking_Status, Vehicle_Type, Booking_Value
FROM bookings_dedup;
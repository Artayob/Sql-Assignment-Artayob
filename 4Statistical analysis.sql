-- ===========================================
-- PHASE 4: STATISTICAL ANALYSIS
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB
Go

SELECT 
    AVG(Booking_Value) AS MeanVal,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS MedianVal,
    STDEV(Booking_Value) AS StdDevVal,
    MIN(Booking_Value) AS MinVal,
    MAX(Booking_Value) AS MaxVal
FROM bookings_dedup
Group by Booking_Value;

-- Median
WITH Ordered AS (
    SELECT Booking_Value,
           ROW_NUMBER() OVER(ORDER BY Booking_Value) AS rn,
           COUNT(*) OVER() AS total_rows
    FROM bookings_dedup
)
SELECT AVG(Booking_Value) AS MedianVal
FROM Ordered
WHERE rn IN (total_rows/2, total_rows/2 + 1);

--correlation
SELECT 
    (COUNT(*)*SUM(Ride_Distance*Booking_Value) - SUM(Ride_Distance)*SUM(Booking_Value)) /
    SQRT( (COUNT(*)*SUM(Ride_Distance*Ride_Distance) - POWER(SUM(Ride_Distance),2)) *
          (COUNT(*)*SUM(Booking_Value*Booking_Value) - POWER(SUM(Booking_Value),2)) ) AS CorrVal
FROM bookings_dedup
WHERE Ride_Distance IS NOT NULL AND Booking_Value IS NOT NULL;

-- 2. Outlier Detection (IQR)
WITH Quartiles AS (
    SELECT 
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q1,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY Booking_Value) OVER() AS Q3
    FROM bookings_dedup
)
SELECT TOP 20 Booking_ID, Route, Booking_Value
FROM bookings_dedup, Quartiles
WHERE Booking_Value > Q3 + 1.5 * (Q3 - Q1)
ORDER BY Booking_Value DESC;

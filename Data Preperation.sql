-- ===========================================
-- PHASE 2: DATA PREPARATION
-- ===========================================
USE SQL_CHALLENGE_ARTAYOB
Go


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

-- 1. Remove Duplicates (Keep Earliest)
IF OBJECT_ID('bookings_dedup', 'U') IS NOT NULL DROP TABLE bookings_dedup;
WITH Ranked AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY Booking_ID
            ORDER BY [Date], [Time]
        ) AS rn
    FROM bookings_clean
)
SELECT *
INTO bookings_dedup
FROM Ranked
WHERE rn = 1;

-- 2. Feature Engineering
ALTER TABLE bookings_dedup
ADD pickup_ts DATETIME,
    Day_Of_Week VARCHAR(20),
    Hour_Of_Day INT,
    Route VARCHAR(255),
    Payment_Method_Norm VARCHAR(50);

-- Then populate them
UPDATE bookings_dedup
SET pickup_ts = CAST([Date] AS DATETIME) + CAST([Time] AS DATETIME),
    Day_Of_Week = DATENAME(WEEKDAY, [Date]),
    Hour_Of_Day = DATEPART(HOUR, [Time]),
    Route = Pickup_Location + ' -> ' + Drop_Location,
    Payment_Method_Norm = UPPER(LTRIM(RTRIM(Payment_Method)));
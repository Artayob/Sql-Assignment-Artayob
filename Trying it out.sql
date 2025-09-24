SELECT TOP 5
    [Reason_for_cancelling_by_Customer] AS CancelReason,
    COUNT(*) AS NumberOfCancellations
FROM bookings_dedup
WHERE [Reason_for_cancelling_by_Customer] IS NOT NULL
    AND LTRIM(RTRIM([Reason_for_cancelling_by_Customer])) <> ''
GROUP BY [Reason_for_cancelling_by_Customer]
ORDER BY COUNT(*) DESC;
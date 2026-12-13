-- Group each location's readings by the time the sensor recorded them.
WITH WindowReadings AS (
    SELECT
        location,
        System.Timestamp() AS windowEnd,
        AVG(iceThickness) AS avgIceThickness,
        MIN(iceThickness) AS minIceThickness,
        MAX(iceThickness) AS maxIceThickness,
        AVG(surfaceTemperature) AS avgSurfaceTemperature,
        MIN(surfaceTemperature) AS minSurfaceTemperature,
        MAX(surfaceTemperature) AS maxSurfaceTemperature,
        MAX(snowAccumulation) AS maxSnowAccumulation,
        AVG(externalTemperature) AS avgExternalTemperature,
        COUNT(*) AS readingCount
    FROM [sensor-input] TIMESTAMP BY [timestamp]
    GROUP BY location, TumblingWindow(minute, 5)
),
Results AS (
    SELECT
        CONCAT(location, '-', CAST(windowEnd AS nvarchar(max))) AS id,
        windowEnd AS [timestamp],
        location, avgIceThickness, minIceThickness, maxIceThickness,
        avgSurfaceTemperature, minSurfaceTemperature, maxSurfaceTemperature,
        maxSnowAccumulation, avgExternalTemperature, readingCount,
        -- Check Safe first because it also meets the Caution thresholds.
        CASE
            WHEN avgIceThickness >= 30 AND avgSurfaceTemperature <= -2 THEN 'Safe'
            WHEN avgIceThickness >= 25 AND avgSurfaceTemperature <= 0 THEN 'Caution'
            ELSE 'Unsafe'
        END AS safetyStatus
    FROM WindowReadings
)
SELECT * INTO [cosmos-output] FROM Results
SELECT * INTO [blob-output] FROM Results

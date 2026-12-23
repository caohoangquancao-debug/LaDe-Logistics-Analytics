BULK INSERT dbo.stg_pickup
FROM '/tmp/logistics/pickup_five_cities.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    TABLOCK
);

BULK INSERT dbo.stg_delivery
FROM '/tmp/logistics/delivery_five_cities.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    TABLOCK
);

SELECT 'Pickup' AS dataset, COUNT(*) AS total_rows
FROM dbo.stg_pickup

UNION ALL

SELECT 'Delivery' AS dataset, COUNT(*) AS total_rows
FROM dbo.stg_delivery;
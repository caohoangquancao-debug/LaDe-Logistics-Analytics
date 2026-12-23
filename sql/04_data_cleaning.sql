USE LaDe_Logistics;
GO

-- =====================================================
-- 4.1. CHUAN HOA TEN THANH PHO
-- =====================================================

;WITH city_map AS (
    SELECT *
    FROM (
        VALUES
            (N'Σ╕èµ╡╖σ╕é', 'Shanghai'),
            (N'µ¥¡σ╖₧σ╕é', 'Hangzhou'),
            (N'Θçìσ║åσ╕é', 'Chongqing'),
            (N'σÉëµ₧ùσ╕é', 'Jilin'),
            (N'τâƒσÅ░σ╕é', 'Yantai')
    ) AS m(raw_city, city_name)
),

city_data AS (
    SELECT
        'Pickup' AS dataset,
        from_city_name
    FROM dbo.stg_pickup

    UNION ALL

    SELECT
        'Delivery' AS dataset,
        from_city_name
    FROM dbo.stg_delivery
)

SELECT
    d.dataset,
    d.from_city_name AS original_city,
    COALESCE(m.city_name, 'Unmapped') AS clean_city,
    COUNT(*) AS total_orders
FROM city_data AS d
LEFT JOIN city_map AS m
    ON CONVERT(VARBINARY(100), d.from_city_name)
     = CONVERT(VARBINARY(100), m.raw_city)
GROUP BY
    d.dataset,
    d.from_city_name,
    m.city_name
ORDER BY
    d.dataset,
    total_orders DESC;


-- 4.1.2: Tao bang anh xa ten thanh pho

CREATE TABLE dbo.city_name_map (
    raw_city NVARCHAR(50)
        COLLATE Latin1_General_100_BIN2 PRIMARY KEY,
    city_name VARCHAR(30) NOT NULL
);

INSERT INTO dbo.city_name_map (raw_city, city_name)
VALUES
    (N'Σ╕èµ╡╖σ╕é', 'Shanghai'),
    (N'µ¥¡σ╖₧σ╕é', 'Hangzhou'),
    (N'Θçìσ║åσ╕é', 'Chongqing'),
    (N'σÉëµ₧ùσ╕é', 'Jilin'),
    (N'τâƒσÅ░σ╕é', 'Yantai');

SELECT *
FROM dbo.city_name_map;

-- =====================================================
-- 4.2.1: KIEM TRA PHAM VI THOI GIAN DU LIEU
-- =====================================================

;WITH date_data AS (
    SELECT
        'Pickup' AS dataset,
        TRY_CONVERT(
            DATE,
            '2000-' + STUFF(TRIM(ds), 3, 0, '-'),
            23
        ) AS service_date
    FROM dbo.stg_pickup

    UNION ALL

    SELECT
        'Delivery' AS dataset,
        TRY_CONVERT(
            DATE,
            '2000-' + STUFF(TRIM(ds), 3, 0, '-'),
            23
        ) AS service_date
    FROM dbo.stg_delivery
)

SELECT
    dataset,
    MIN(service_date) AS start_date,
    MAX(service_date) AS end_date,
    COUNT(DISTINCT service_date) AS active_days,
    COUNT(*) - COUNT(service_date) AS invalid_dates
FROM date_data
GROUP BY dataset;
-- Ket qua:
-- Pickup va Delivery cung co 15 ngay ghi nhan du lieu.
-- Pham vi ngay: 18/03 - 01/04.
-- Khong co gia tri ds khong hop le.


-- 4.2.2: CHUAN HOA DU LIEU PICKUP

SELECT TOP 20
    TRIM(p.order_id) AS order_id,
    TRIM(p.from_dipan_id) AS region_id,
    m.city_name,
    TRIM(p.delivery_user_id) AS courier_id,
    p.aoi_id,
    p.typecode,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(p.accept_time),
        120
    ) AS accept_dt,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(p.book_start_time),
        120
    ) AS book_start_dt,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(p.expect_got_time),
        120
    ) AS expect_got_dt,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(p.got_time),
        120
    ) AS got_dt,

    TRY_CONVERT(
        DATE,
        '2000-' + STUFF(TRIM(p.ds), 3, 0, '-'),
        23
    ) AS service_date

FROM dbo.stg_pickup AS p
LEFT JOIN dbo.city_name_map AS m
    ON CONVERT(VARBINARY(100), p.from_city_name)
     = CONVERT(VARBINARY(100), m.raw_city);



-- 4.2.3: CHUAN HOA DU LIEU DELIVERY

SELECT TOP 20
    TRIM(d.order_id) AS order_id,
    TRIM(d.from_dipan_id) AS region_id,
    m.city_name,
    TRIM(d.delivery_user_id) AS courier_id,
    d.aoi_id,
    d.typecode,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(d.receipt_time),
        120
    ) AS receipt_dt,

    TRY_CONVERT(
        DATETIME2(0),
        '2000-' + TRIM(d.sign_time),
        120
    ) AS sign_dt,

    TRY_CONVERT(
        DATE,
        '2000-' + STUFF(TRIM(d.ds), 3, 0, '-'),
        23
    ) AS service_date

FROM dbo.stg_delivery AS d
LEFT JOIN dbo.city_name_map AS m
    ON CONVERT(VARBINARY(100), d.from_city_name)
     = CONVERT(VARBINARY(100), m.raw_city);



-- 4.3.1: XU LY MISSING VALUES CUA TYPECODE

SELECT
    COALESCE(NULLIF(TRIM(typecode), ''), 'Unknown')
        AS typecode_clean,
    COUNT(*) AS total_orders
FROM dbo.stg_delivery
GROUP BY COALESCE(NULLIF(TRIM(typecode), ''), 'Unknown')
ORDER BY total_orders DESC;



-- 4.3.2: XU LY THOI GIAN DELIVERY KHONG HOP LE

;WITH delivery_duration AS (
    SELECT
        order_id,
        DATEDIFF(
            SECOND,
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(receipt_time), 120),
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(sign_time), 120)
        ) / 60.0 AS raw_duration
    FROM dbo.stg_delivery
),

delivery_cleaned AS (
    SELECT
        order_id,

        CASE
            WHEN raw_duration < 0 THEN NULL
            ELSE raw_duration
        END AS duration_minutes,

        CASE
            WHEN raw_duration IS NULL THEN 'Missing Duration'
            WHEN raw_duration < 0 THEN 'Negative Duration'
            WHEN raw_duration = 0 THEN 'Zero Duration'
            ELSE 'Valid'
        END AS duration_status

    FROM delivery_duration
)

SELECT
    duration_status,
    COUNT(*) AS total_orders
FROM delivery_cleaned
GROUP BY duration_status;



-- 4.4.1: TAO CAC COT PHUC VU KPI PICKUP

;WITH pickup_base AS (
    SELECT
        order_id,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(accept_time), 120) AS accept_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(book_start_time), 120) AS book_start_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(expect_got_time), 120) AS expect_got_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(got_time), 120) AS got_dt

    FROM dbo.stg_pickup
)

SELECT TOP 20
    order_id,
    accept_dt,
    book_start_dt,
    expect_got_dt,
    got_dt,

    CAST(
        DATEDIFF(SECOND, accept_dt, got_dt) / 60.0
        AS DECIMAL(18,2)
    ) AS pickup_duration_minutes,

    CASE
        WHEN got_dt < book_start_dt THEN 'Early'
        WHEN got_dt > expect_got_dt THEN 'Late'
        ELSE 'Within Window'
    END AS pickup_status,

    CASE
        WHEN got_dt > expect_got_dt
        THEN CAST(
            DATEDIFF(SECOND, expect_got_dt, got_dt) / 60.0
            AS DECIMAL(18,2)
        )
        ELSE 0
    END AS late_minutes

FROM pickup_base;


-- 4.5.1: TAO BANG CLEAN_PICKUP

;WITH pickup_base AS (
    SELECT
        TRIM(p.order_id) AS order_id,
        TRIM(p.from_dipan_id) AS region_id,
        COALESCE(m.city_name, 'Unmapped') AS city_name,
        TRIM(p.delivery_user_id) AS courier_id,
        p.aoi_id,
        COALESCE(NULLIF(TRIM(p.typecode), ''), 'Unknown')
            AS typecode,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(p.accept_time), 120) AS accept_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(p.book_start_time), 120) AS book_start_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(p.expect_got_time), 120) AS expect_got_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(p.got_time), 120) AS got_dt,

        TRY_CONVERT(DATE,
            '2000-' + STUFF(TRIM(p.ds), 3, 0, '-'), 23)
            AS service_date

    FROM dbo.stg_pickup AS p
    LEFT JOIN dbo.city_name_map AS m
        ON CONVERT(VARBINARY(100), p.from_city_name)
         = CONVERT(VARBINARY(100), m.raw_city)
),

pickup_features AS (
    SELECT
        *,

        CASE
            WHEN got_dt >= accept_dt
            THEN CAST(
                DATEDIFF(SECOND, accept_dt, got_dt) / 60.0
                AS DECIMAL(18,2)
            )
            ELSE NULL
        END AS pickup_duration_minutes,

        CASE
            WHEN accept_dt IS NULL
              OR got_dt IS NULL
              OR book_start_dt IS NULL
              OR expect_got_dt IS NULL
              OR got_dt < accept_dt
              OR expect_got_dt < book_start_dt
                THEN 'Invalid'
            WHEN got_dt < book_start_dt THEN 'Early'
            WHEN got_dt > expect_got_dt THEN 'Late'
            ELSE 'Within Window'
        END AS pickup_status

    FROM pickup_base
)

SELECT
    *,

    CASE
        WHEN pickup_status = 'Invalid' THEN NULL
        WHEN pickup_status = 'Late'
        THEN CAST(
            DATEDIFF(SECOND, expect_got_dt, got_dt) / 60.0
            AS DECIMAL(18,2)
        )
        ELSE 0
    END AS late_minutes

INTO dbo.clean_pickup
FROM pickup_features;


-- 4.5.2: TAO BANG CLEAN_DELIVERY

;WITH delivery_base AS (
    SELECT
        TRIM(d.order_id) AS order_id,
        TRIM(d.from_dipan_id) AS region_id,
        COALESCE(m.city_name, 'Unmapped') AS city_name,
        TRIM(d.delivery_user_id) AS courier_id,
        d.aoi_id,

        COALESCE(NULLIF(TRIM(d.typecode), ''), 'Unknown')
            AS typecode,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(d.receipt_time), 120) AS receipt_dt,

        TRY_CONVERT(DATETIME2(0),
            '2000-' + TRIM(d.sign_time), 120) AS sign_dt,

        TRY_CONVERT(DATE,
            '2000-' + STUFF(TRIM(d.ds), 3, 0, '-'), 23)
            AS service_date

    FROM dbo.stg_delivery AS d
    LEFT JOIN dbo.city_name_map AS m
        ON CONVERT(VARBINARY(100), d.from_city_name)
         = CONVERT(VARBINARY(100), m.raw_city)
),

delivery_features AS (
    SELECT
        *,

        DATEDIFF(
            SECOND, receipt_dt, sign_dt
        ) / 60.0 AS raw_duration

    FROM delivery_base
)

SELECT
    order_id,
    region_id,
    city_name,
    courier_id,
    aoi_id,
    typecode,
    receipt_dt,
    sign_dt,
    service_date,

    CASE
        WHEN raw_duration < 0 THEN NULL
        ELSE CAST(raw_duration AS DECIMAL(18,2))
    END AS duration_minutes,

    CASE
        WHEN raw_duration IS NULL THEN 'Missing Duration'
        WHEN raw_duration < 0 THEN 'Negative Duration'
        WHEN raw_duration = 0 THEN 'Zero Duration'
        ELSE 'Valid'
    END AS duration_status

INTO dbo.clean_delivery
FROM delivery_features;


SELECT COUNT(*) AS total_rows
FROM dbo.clean_delivery;

SELECT TOP 10 *
FROM dbo.clean_delivery;


-- 4.6.1: KIEM TRA DU LIEU SAU KHI LAM SACH

SELECT
    'stg_pickup' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders
FROM dbo.stg_pickup

UNION ALL

SELECT
    'clean_pickup',
    COUNT(*),
    COUNT(DISTINCT order_id)
FROM dbo.clean_pickup

UNION ALL

SELECT
    'stg_delivery',
    COUNT(*),
    COUNT(DISTINCT order_id)
FROM dbo.stg_delivery

UNION ALL

SELECT
    'clean_delivery',
    COUNT(*),
    COUNT(DISTINCT order_id)
FROM dbo.clean_delivery;
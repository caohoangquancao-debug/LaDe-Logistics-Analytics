--Kiểm tra cấu trúc và kiểu dữ liệu
SELECT
    TABLE_NAME,
    ORDINAL_POSITION,
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
    AND TABLE_NAME IN ('stg_pickup', 'stg_delivery')
ORDER BY TABLE_NAME, ORDINAL_POSITION;

--Kiểm tra dữ liệu bị thiếu
-- 3.2.1: Kiểm tra Missing Values của bảng Pickup

SELECT
    v.column_name,
    COUNT(*) AS total_rows,
    SUM(CASE
        WHEN v.column_value IS NULL
          OR TRIM(v.column_value) = ''
        THEN 1 ELSE 0
    END) AS missing_count,
    CAST(
        100.0 * SUM(CASE
            WHEN v.column_value IS NULL
              OR TRIM(v.column_value) = ''
            THEN 1 ELSE 0
        END) / COUNT(*)
        AS DECIMAL(10,4)
    ) AS missing_pct
FROM dbo.stg_pickup
CROSS APPLY (
    VALUES
        ('order_id', order_id),
        ('from_dipan_id', from_dipan_id),
        ('from_city_name', from_city_name),
        ('delivery_user_id', delivery_user_id),
        ('accept_time', accept_time),
        ('book_start_time', book_start_time),
        ('expect_got_time', expect_got_time),
        ('poi_lng', poi_lng),
        ('poi_lat', poi_lat),
        ('aoi_id', aoi_id),
        ('typecode', typecode),
        ('got_time', got_time),
        ('got_gps_time', got_gps_time),
        ('got_gps_lng', got_gps_lng),
        ('got_gps_lat', got_gps_lat),
        ('accept_gps_time', accept_gps_time),
        ('accept_gps_lng', accept_gps_lng),
        ('accept_gps_lat', accept_gps_lat),
        ('ds', ds)
) AS v(column_name, column_value)
GROUP BY v.column_name
ORDER BY missing_pct DESC;

--3.2.2 – Kiểm tra Missing Values bảng Delivery

SELECT
    v.column_name,
    COUNT(*) AS total_rows,
    SUM(CASE
        WHEN v.column_value IS NULL
          OR TRIM(v.column_value) = ''
        THEN 1 ELSE 0
    END) AS missing_count,
    CAST(
        100.0 * SUM(CASE
            WHEN v.column_value IS NULL
              OR TRIM(v.column_value) = ''
            THEN 1 ELSE 0
        END) / COUNT(*)
        AS DECIMAL(10,4)
    ) AS missing_pct
FROM dbo.stg_delivery
CROSS APPLY (
    VALUES
        ('order_id', order_id),
        ('from_dipan_id', from_dipan_id),
        ('from_city_name', from_city_name),
        ('delivery_user_id', delivery_user_id),
        ('poi_lng', poi_lng),
        ('poi_lat', poi_lat),
        ('aoi_id', aoi_id),
        ('typecode', typecode),
        ('receipt_time', receipt_time),
        ('receipt_lng', receipt_lng),
        ('receipt_lat', receipt_lat),
        ('sign_time', sign_time),
        ('sign_lng', sign_lng),
        ('sign_lat', sign_lat),
        ('ds', ds)
) AS v(column_name, column_value)
GROUP BY v.column_name
ORDER BY missing_pct DESC;

-- 3.3.1: Kiểm tra trùng lặp order_id

SELECT
    'Pickup' AS dataset,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) - COUNT(DISTINCT order_id) AS excess_rows
FROM dbo.stg_pickup

UNION ALL

SELECT
    'Delivery' AS dataset,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) - COUNT(DISTINCT order_id) AS excess_rows
FROM dbo.stg_delivery;

-- 3.4.1: Kiểm tra định dạng thời gian Pickup

SELECT TOP 20
    order_id,
    accept_time,
    book_start_time,
    expect_got_time,
    got_time,
    ds
FROM dbo.stg_pickup;

-- 3.4.2: Kiểm tra tính hợp lệ của thời gian Pickup

SELECT
    v.column_name,
    COUNT(*) AS total_rows,
    SUM(CASE
        WHEN TRY_CONVERT(
            DATETIME2, '2000-' + TRIM(v.time_value), 120
        ) IS NULL
        THEN 1 ELSE 0
    END) AS invalid_count
FROM dbo.stg_pickup
CROSS APPLY (
    VALUES
        ('accept_time', accept_time),
        ('book_start_time', book_start_time),
        ('expect_got_time', expect_got_time),
        ('got_time', got_time)
) AS v(column_name, time_value)
GROUP BY v.column_name;

--3.4.3: Kiểm tra thời gian bảng Delivery
SELECT TOP 20
    order_id,
    receipt_time,
    sign_time,
    ds
FROM dbo.stg_delivery;

-- 3.4.3: Kiểm tra tính hợp lệ của thời gian Delivery

SELECT
    v.column_name,
    COUNT(*) AS total_rows,
    SUM(CASE
        WHEN TRY_CONVERT(
            DATETIME2, '2000-' + TRIM(v.time_value), 120
        ) IS NULL
        THEN 1 ELSE 0
    END) AS invalid_count
FROM dbo.stg_delivery
CROSS APPLY (
    VALUES
        ('receipt_time', receipt_time),
        ('sign_time', sign_time)
) AS v(column_name, time_value)
GROUP BY v.column_name;

-- 3.4.4. KIỂM TRA TÍNH HỢP LỆ CỦA TỌA ĐỘ PICKUP

-- Mục đích:
-- Kiểm tra khả năng chuyển đổi tọa độ sang kiểu số
-- và đối chiếu với phạm vi tọa độ địa lý thông thường.

SELECT
    COUNT(*) AS total_rows,

    SUM(CASE
        WHEN TRY_CONVERT(FLOAT, poi_lng) IS NULL
          OR TRY_CONVERT(FLOAT, poi_lng)
             NOT BETWEEN -180 AND 180
        THEN 1 ELSE 0
    END) AS invalid_longitude,

    SUM(CASE
        WHEN TRY_CONVERT(FLOAT, poi_lat) IS NULL
          OR TRY_CONVERT(FLOAT, poi_lat)
             NOT BETWEEN -90 AND 90
        THEN 1 ELSE 0
    END) AS invalid_latitude

FROM dbo.stg_pickup;

-- Kết quả:
-- Tổng số bản ghi: 531115
-- Kinh độ không đạt quy tắc kiểm tra: 531115 (100%)
-- Vĩ độ không đạt quy tắc kiểm tra: 531115 (100%)
-- Cần kiểm tra giá trị thực tế trước khi kết luận.


-- 3.4.5. KIỂM TRA CHI TIẾT GIÁ TRỊ TỌA ĐỘ

-- Mục đích:
-- Xác định nguyên nhân không đạt quy tắc kiểm tra
-- do lỗi chuyển đổi kiểu dữ liệu hay phạm vi giá trị.

SELECT TOP 20
    from_city_name,
    poi_lng,
    poi_lat,
    TRY_CONVERT(FLOAT, poi_lng) AS lng_converted,
    TRY_CONVERT(FLOAT, poi_lat) AS lat_converted
FROM dbo.stg_pickup;

-- Kết quả:
-- Các tọa độ trong mẫu kiểm tra chuyển đổi thành công sang kiểu FLOAT nhưng vượt phạm vi địa lý thông thường.

-- Nhận xét:
-- Đối chiếu cho thấy các giá trị này đã tồn tại trong CSV gốc.
-- Chưa xác định được hệ tọa độ của dữ liệu nguồn.

-- Hướng xử lý:
-- Giữ nguyên dữ liệu tọa độ trong bảng staging.
-- Không sử dụng tọa độ trong phân tích chính.
-- Không tính khoảng cách hoặc tối ưu tuyến đường khi chưa xác minh được hệ tọa độ.


-- 3.4.6. KIỂM TRA PHÂN BỔ ĐƠN HÀNG THEO THÀNH PHỐ

-- Mục đích:
-- Kiểm tra tên thành phố, phạm vi dữ liệu
-- và số lượng đơn hàng của từng thành phố.

SELECT
    'Pickup' AS dataset,
    from_city_name,
    COUNT(*) AS total_orders
FROM dbo.stg_pickup
GROUP BY from_city_name

UNION ALL

SELECT
    'Delivery' AS dataset,
    from_city_name,
    COUNT(*) AS total_orders
FROM dbo.stg_delivery
GROUP BY from_city_name;

-- Kết quả:
-- Pickup: 5 nhóm thành phố, 531115 đơn hàng.
-- Delivery: 3 nhóm thành phố, 472419 đơn hàng.

-- Vấn đề phát hiện:
-- Tên thành phố bị lỗi mã hóa trong quá trình import.
-- Phạm vi thành phố giữa Pickup và Delivery khác nhau.

-- Hướng xử lý:
-- Xác minh bảng ánh xạ với dữ liệu CSV gốc.
-- Chuẩn hóa tên thành phố sang tiếng Anh trong giai đoạn Data Cleaning.


-- 3.5.1. KIỂM TRA LOGIC THỜI GIAN PICKUP

WITH pickup_time AS (
    SELECT
        order_id,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(accept_time), 120)
            AS accept_dt,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(book_start_time), 120)
            AS book_start_dt,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(expect_got_time), 120)
            AS expect_got_dt,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(got_time), 120)
            AS got_dt
    FROM dbo.stg_pickup
)

SELECT
    COUNT(*) AS total_rows,

    SUM(CASE
        WHEN got_dt < accept_dt
        THEN 1 ELSE 0
    END) AS pickup_before_accept,

    SUM(CASE
        WHEN expect_got_dt < book_start_dt
        THEN 1 ELSE 0
    END) AS invalid_time_window,

    SUM(CASE
        WHEN got_dt < book_start_dt
        THEN 1 ELSE 0
    END) AS early_pickup,

    SUM(CASE
        WHEN got_dt > expect_got_dt
        THEN 1 ELSE 0
    END) AS late_pickup

FROM pickup_time;


-- 3.5.2: Kiem tra logic thoi gian Delivery

WITH delivery_time AS (
    SELECT
        order_id,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(receipt_time), 120)
            AS receipt_dt,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(sign_time), 120)
            AS sign_dt
    FROM dbo.stg_delivery
)

SELECT
    COUNT(*) AS total_rows,

    SUM(CASE
        WHEN sign_dt < receipt_dt
        THEN 1 ELSE 0
    END) AS delivery_before_receipt,

    SUM(CASE
        WHEN sign_dt = receipt_dt
        THEN 1 ELSE 0
    END) AS zero_delivery_duration

FROM delivery_time;

-- Kiem tra chi tiet cac don co thoi gian xu ly am

WITH delivery_time AS (
    SELECT
        order_id,
        ds,
        receipt_time,
        sign_time,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(receipt_time), 120)
            AS receipt_dt,
        TRY_CONVERT(DATETIME2, '2000-' + TRIM(sign_time), 120)
            AS sign_dt
    FROM dbo.stg_delivery
)

SELECT
    order_id,
    ds,
    receipt_time,
    sign_time,
    DATEDIFF(SECOND, receipt_dt, sign_dt) AS duration_seconds
FROM delivery_time
WHERE sign_dt < receipt_dt
ORDER BY duration_seconds;

-- Nhan xet sau khi kiem tra chi tiet:
-- 66 don co receipt_time xay ra sau sign_time.
-- Chua xac dinh duoc moc thoi gian nao bi sai.

-- Huong xu ly:
-- Khong xoa 66 ban ghi khoi dataset.
-- Loai cac gia tri thoi gian am khoi KPI thoi gian xu ly.
-- Giu lai cac don nay trong KPI san luong.
-- Danh dau 3026 don co thoi gian xu ly bang 0.



-- 3.6. KIEM TRA PHAN PHOI THOI GIAN XU LY


-- Muc dich:
-- Danh gia phan phoi thoi gian xu ly Pickup va Delivery.
-- Phat hien cac gia tri thoi gian bat thuong.
-- Khong dua gia tri thoi gian am vao thong ke.

;WITH duration_data AS (
    SELECT
        'Pickup' AS dataset,
        DATEDIFF(
            SECOND,
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(accept_time), 120),
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(got_time), 120)
        ) / 60.0 AS duration_minutes
    FROM dbo.stg_pickup

    UNION ALL

    SELECT
        'Delivery' AS dataset,
        DATEDIFF(
            SECOND,
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(receipt_time), 120),
            TRY_CONVERT(DATETIME2, '2000-' + TRIM(sign_time), 120)
        ) / 60.0 AS duration_minutes
    FROM dbo.stg_delivery
),

duration_stats AS (
    SELECT
        dataset,
        duration_minutes,

        PERCENTILE_CONT(0.50) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY dataset) AS median_minutes,

        PERCENTILE_CONT(0.95) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY dataset) AS p95_minutes,

        PERCENTILE_CONT(0.99) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY dataset) AS p99_minutes

    FROM duration_data
    WHERE duration_minutes >= 0
)

SELECT
    dataset,
    COUNT(*) AS valid_orders,
    CAST(MIN(duration_minutes) AS DECIMAL(18,2)) AS min_minutes,
    CAST(MAX(duration_minutes) AS DECIMAL(18,2)) AS max_minutes,
    CAST(AVG(duration_minutes) AS DECIMAL(18,2)) AS avg_minutes,
    CAST(MAX(median_minutes) AS DECIMAL(18,2)) AS median_minutes,
    CAST(MAX(p95_minutes) AS DECIMAL(18,2)) AS p95_minutes,
    CAST(MAX(p99_minutes) AS DECIMAL(18,2)) AS p99_minutes
FROM duration_stats
GROUP BY dataset
ORDER BY dataset;

-- Ket qua Pickup:
-- Mean: 269.19 phut
-- Median: 128 phut
-- P95: 1336 phut
-- P99: 2601 phut
-- Max: 12062 phut

-- Ket qua Delivery:
-- Mean: 176.76 phut
-- Median: 93 phut
-- P95: 486 phut
-- P99: 1788.48 phut
-- Max: 31830 phut

-- Nhan xet:
-- Du lieu co dau hieu phan phoi lech phai.
-- Mot so don hang co thoi gian xu ly rat dai.

-- Huong xu ly:
-- Khong tu dong loai bo outlier.
-- Su dung Mean, Median va cac percentile de danh gia.
-- Loai thoi gian am khoi KPI thoi gian xu ly.
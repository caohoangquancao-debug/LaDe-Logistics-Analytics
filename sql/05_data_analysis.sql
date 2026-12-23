USE LaDe_Logistics;
GO

-- MODULE 1: VOLUME & DEMAND ANALYSIS
-- 5.1.1: PHAN TICH SAN LUONG THEO NGAY

SELECT
    service_date,
    'Pickup' AS activity_type,
    COUNT(*) AS total_orders
FROM dbo.clean_pickup
GROUP BY service_date

UNION ALL

SELECT
    service_date,
    'Delivery' AS activity_type,
    COUNT(*) AS total_orders
FROM dbo.clean_delivery
GROUP BY service_date

ORDER BY service_date, activity_type;


-- 5.1.2: Xac dinh san luong cao diem va thap diem

;WITH daily_volume AS (
    SELECT
        service_date,
        'Pickup' AS activity_type,
        COUNT(*) AS total_orders
    FROM dbo.clean_pickup
    GROUP BY service_date

    UNION ALL

    SELECT
        service_date,
        'Delivery' AS activity_type,
        COUNT(*) AS total_orders
    FROM dbo.clean_delivery
    GROUP BY service_date
),

ranked_volume AS (
    SELECT
        *,
        RANK() OVER (
            PARTITION BY activity_type
            ORDER BY total_orders DESC
        ) AS peak_rank,

        RANK() OVER (
            PARTITION BY activity_type
            ORDER BY total_orders ASC
        ) AS low_rank
    FROM daily_volume
)

SELECT
    activity_type,
    service_date,
    total_orders,
    CASE
        WHEN peak_rank = 1 THEN 'Peak Day'
        WHEN low_rank = 1 THEN 'Low Day'
    END AS volume_status
FROM ranked_volume
WHERE peak_rank = 1 OR low_rank = 1
ORDER BY activity_type, total_orders DESC;


-- Business Insight
-- Sản lượng Pickup ngày cao điểm cao hơn ngày thấp điểm 22,76%, tương đương 7.140 đơn.
-- Sản lượng Delivery ngày cao điểm cao hơn ngày thấp điểm 12,31%, tương đương 3.606 đơn.
-- Trong 15 ngày quan sát, Pickup có mức chênh lệch giữa ngày cao nhất và thấp nhất lớn hơn Delivery.
--Đề xuất: Doanh nghiệp nên theo dõi sản lượng theo ngày, kết hợp với năng suất và số lượng nhân viên hoạt động để 
	--điều chỉnh kế hoạch phân bổ nhân sự.



-- MODULE 2: PICKUP PERFORMANCE ANALYSIS
-- 5.2.1: PHAN TICH HIEU SUAT LAY HANG

SELECT
    pickup_status,
    COUNT(*) AS total_orders,

    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(10,2)
    ) AS order_pct,

    CAST(
        AVG(pickup_duration_minutes)
        AS DECIMAL(18,2)
    ) AS avg_duration_minutes,

    CAST(
        AVG(late_minutes)
        AS DECIMAL(18,2)
    ) AS avg_late_minutes

FROM dbo.clean_pickup
GROUP BY pickup_status
ORDER BY total_orders DESC;
--Mặc dù chỉ có 2,15% đơn hàng lấy muộn, con số này tương đương 11.407 đơn trong 15 ngày quan sát.
--Nhóm lấy muộn có thời gian xử lý trung bình cao gấp khoảng 1,91 lần nhóm lấy trong khung giờ hẹn.
--Đề xuất: Doanh nghiệp nên xác định những ngày, khu vực và nhóm nhân viên tập trung nhiều đơn lấy muộn để tìm hiểu nguyên nhân chậm trễ.

-- 5.2.2: PHAN TICH TY LE LAY HANG MUON THEO NGAY

SELECT
    service_date,
    COUNT(*) AS total_orders,

    SUM(CASE
        WHEN pickup_status = 'Late'
        THEN 1 ELSE 0
    END) AS late_orders,

    CAST(
        100.0 * SUM(CASE
            WHEN pickup_status = 'Late'
            THEN 1 ELSE 0
        END) / COUNT(*)
        AS DECIMAL(10,2)
    ) AS late_rate_pct,

    CAST(
        AVG(CASE
            WHEN pickup_status = 'Late'
            THEN late_minutes
        END)
        AS DECIMAL(18,2)
    ) AS avg_late_minutes

FROM dbo.clean_pickup
WHERE pickup_status IN ('Early', 'Within Window', 'Late')
GROUP BY service_date
ORDER BY late_rate_pct DESC;

--Business Insight
-- Ngày 23/03 vừa là ngày có sản lượng Pickup cao nhất, vừa có tỷ lệ lấy hàng muộn cao nhất.
-- Tỷ lệ lấy muộn ngày 23/03 cao gấp khoảng 2,25 lần ngày 18/03.
-- Riêng ngày 23/03 chiếm khoảng 10,39% tổng số đơn lấy muộn trong toàn bộ giai đoạn.
--Giả thuyết: Khối lượng đơn hàng tăng có thể tạo áp lực lên năng lực xử lý của đội ngũ giao nhận.


-- MODULE 3: DELIVERY PERFORMANCE ANALYSIS
-- 5.3.1: PHAN TICH HIEU SUAT GIAO HANG THEO NGAY
;WITH daily_delivery AS (
    SELECT
        service_date,
        duration_minutes,

        PERCENTILE_CONT(0.50) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY service_date) AS median_minutes,

        PERCENTILE_CONT(0.95) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY service_date) AS p95_minutes

    FROM dbo.clean_delivery
)

SELECT
    service_date,
    COUNT(*) AS total_orders,
    COUNT(duration_minutes) AS valid_orders,

    CAST(AVG(duration_minutes)
        AS DECIMAL(18,2)) AS avg_duration_minutes,

    CAST(MAX(median_minutes)
        AS DECIMAL(18,2)) AS median_minutes,

    CAST(MAX(p95_minutes)
        AS DECIMAL(18,2)) AS p95_minutes

FROM daily_delivery
GROUP BY service_date
ORDER BY avg_duration_minutes DESC;

-- Nhận xét:
-- Ngày 01/04 có thời gian xử lý TB cao nhất: 187,46 phút.
-- Ngày 31/03 có thời gian xử lý TB thấp nhất: 163,99 phút.
-- Trung vị tương đối ổn định, dao động 91–97 phút.
-- Ngày cao điểm không phải ngày có thời gian xử lý lâu nhất.

-- Đề xuất:
-- Theo dõi đồng thời Mean, Median và P95.
-- Tìm hiểu nguyên nhân các đơn hàng xử lý kéo dài.



-- MODULE 4: COURIER PRODUCTIVITY ANALYSIS
-- 5.4.1: PHAN TICH NANG SUAT TONG THE

;WITH activity_data AS (
    SELECT
        'Pickup' AS activity_type,
        courier_id,
        service_date
    FROM dbo.clean_pickup

    UNION ALL

    SELECT
        'Delivery' AS activity_type,
        courier_id,
        service_date
    FROM dbo.clean_delivery
),

courier_daily AS (
    SELECT
        activity_type,
        courier_id,
        service_date,
        COUNT(*) AS total_orders
    FROM activity_data
    GROUP BY
        activity_type,
        courier_id,
        service_date
)

SELECT
    activity_type,
    COUNT(DISTINCT courier_id) AS total_couriers,
    COUNT(*) AS active_courier_days,
    SUM(total_orders) AS total_orders,

    CAST(
        AVG(CAST(total_orders AS DECIMAL(18,2)))
        AS DECIMAL(18,2)
    ) AS orders_per_courier_day

FROM courier_daily
GROUP BY activity_type;
-- Nhận xét:
-- Pickup: 8,61 đơn/nhân viên/ngày hoạt động.
-- Delivery: 23,69 đơn/nhân viên/ngày hoạt động.
-- Chênh lệch có thể do đặc thù công việc.

-- Hạn chế:
-- Không có dữ liệu giờ làm việc để so sánh năng suất theo giờ.


-- 5.4.2: Phân tích khối lượng công việc theo ngày

;WITH activity_data AS (
    SELECT
        'Pickup' AS activity_type,
        service_date,
        courier_id
    FROM dbo.clean_pickup

    UNION ALL

    SELECT
        'Delivery' AS activity_type,
        service_date,
        courier_id
    FROM dbo.clean_delivery
)

SELECT
    activity_type,
    service_date,
    COUNT(*) AS total_orders,

    COUNT(DISTINCT courier_id) AS active_couriers,

    CAST(
        1.0 * COUNT(*) / NULLIF(COUNT(DISTINCT courier_id), 0)
        AS DECIMAL(18,2)
    ) AS orders_per_courier

FROM activity_data
GROUP BY activity_type, service_date
ORDER BY activity_type, orders_per_courier DESC;

-- Nhận xét:
-- Ngày 23/03 so với ngày 18/03:
-- Sản lượng tăng 22,76%, nhân viên hoạt động tăng 2,59%.
-- Khối lượng trên mỗi nhân viên tăng khoảng 19,72%.
-- Tỷ lệ lấy muộn tăng từ 1,37% lên 3,08%.

-- Đề xuất:
-- Điều chỉnh phân bổ nhân viên theo sản lượng dự kiến.
-- Theo dõi khối lượng công việc trên mỗi nhân viên.


-- =====================================================
-- MODULE 5: REGIONAL PERFORMANCE ANALYSIS
-- 5.5.1: So sánh hiệu suất Pickup theo thành phố
-- =====================================================

SELECT
    city_name,
    COUNT(*) AS total_orders,
    COUNT(DISTINCT courier_id) AS total_couriers,

    SUM(CASE
        WHEN pickup_status = 'Late'
        THEN 1 ELSE 0
    END) AS late_orders,

    CAST(
        100.0 * SUM(CASE
            WHEN pickup_status = 'Late'
            THEN 1 ELSE 0
        END) / COUNT(*)
        AS DECIMAL(10,2)
    ) AS late_rate_pct,

    CAST(
        AVG(pickup_duration_minutes)
        AS DECIMAL(18,2)
    ) AS avg_duration_minutes,

    CAST(
        AVG(CASE
            WHEN pickup_status = 'Late'
            THEN late_minutes
        END)
        AS DECIMAL(18,2)
    ) AS avg_late_minutes

FROM dbo.clean_pickup
WHERE pickup_status IN ('Early', 'Within Window', 'Late')
GROUP BY city_name
ORDER BY late_rate_pct DESC;

-- Nhận xét:
-- Hangzhou có tỷ lệ lấy muộn cao nhất: 3,11%.
-- Chiếm 35,40% sản lượng nhưng 51,26% số đơn lấy muộn.
-- Thời gian trễ trung bình cao nhất: 103,79 phút.

-- Đề xuất:
-- Ưu tiên nghiên cứu nguyên nhân chậm trễ tại Hangzhou.
-- Tham khảo quy trình vận hành tại Shanghai do có tỷ lệ lấy muộn thấp nhất (1,44%).

-- 5.5.2: So sánh hiệu suất Delivery theo thành phố

;WITH regional_delivery AS (
    SELECT
        city_name,
        courier_id,
        duration_minutes,

        PERCENTILE_CONT(0.50) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY city_name) AS median_minutes,

        PERCENTILE_CONT(0.95) WITHIN GROUP
            (ORDER BY duration_minutes)
            OVER (PARTITION BY city_name) AS p95_minutes

    FROM dbo.clean_delivery
)

SELECT
    city_name,
    COUNT(*) AS total_orders,
    COUNT(duration_minutes) AS valid_orders,
    COUNT(DISTINCT courier_id) AS total_couriers,

    CAST(AVG(duration_minutes)
        AS DECIMAL(18,2)) AS avg_duration_minutes,

    CAST(MAX(median_minutes)
        AS DECIMAL(18,2)) AS median_minutes,

    CAST(MAX(p95_minutes)
        AS DECIMAL(18,2)) AS p95_minutes

FROM regional_delivery
GROUP BY city_name
ORDER BY avg_duration_minutes DESC;

-- Nhận xét:
-- Chongqing có thời gian xử lý TB cao nhất: 319,79 phút.
-- Cao gấp khoảng 3,02 lần Shanghai.
-- P95 tại Chongqing đạt 1.033 phút.
-- Shanghai có Mean, Median và P95 thấp nhất.

-- Đề xuất:
-- Nghiên cứu nguyên nhân xử lý kéo dài tại Chongqing.
-- Đối chiếu quy trình vận hành với Shanghai.
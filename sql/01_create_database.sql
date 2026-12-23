CREATE DATABASE LaDe_Logistics;
GO

USE LaDe_Logistics;
GO

CREATE TABLE dbo.stg_pickup (
    order_id          VARCHAR(64),
    from_dipan_id     VARCHAR(64),
    from_city_name    NVARCHAR(50),
    delivery_user_id  VARCHAR(64),
    accept_time       VARCHAR(30),
    book_start_time   VARCHAR(30),
    expect_got_time   VARCHAR(30),
    poi_lng           VARCHAR(50),
    poi_lat           VARCHAR(50),
    aoi_id            VARCHAR(64),
    typecode          VARCHAR(64),
    got_time          VARCHAR(30),
    got_gps_time      VARCHAR(30),
    got_gps_lng       VARCHAR(50),
    got_gps_lat       VARCHAR(50),
    accept_gps_time   VARCHAR(30),
    accept_gps_lng    VARCHAR(50),
    accept_gps_lat    VARCHAR(50),
    ds                VARCHAR(10)
);

CREATE TABLE dbo.stg_delivery (
    order_id          VARCHAR(64),
    from_dipan_id     VARCHAR(64),
    from_city_name    NVARCHAR(50),
    delivery_user_id  VARCHAR(64),
    poi_lng           VARCHAR(50),
    poi_lat           VARCHAR(50),
    aoi_id            VARCHAR(64),
    typecode          VARCHAR(64),
    receipt_time      VARCHAR(30),
    receipt_lng       VARCHAR(50),
    receipt_lat       VARCHAR(50),
    sign_time         VARCHAR(30),
    sign_lng          VARCHAR(50),
    sign_lat          VARCHAR(50),
    ds                VARCHAR(10)
);

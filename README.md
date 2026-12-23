# Phân tích vận hành Logistics chặng cuối | SQL Server & Power BI

Dự án phân tích dữ liệu lấy hàng và giao hàng chặng cuối (Pickup & Delivery) từ bộ dữ liệu LaDe. Mục tiêu là đánh giá khối lượng hoạt động, chất lượng lấy hàng, thời gian giao hàng, năng suất nhân viên giao nhận và sự khác biệt giữa các thành phố, từ đó đề xuất các hướng cải thiện vận hành dựa trên dữ liệu.

**Tác giả:** Cao Hoàng Quân  
**Công cụ:** SQL Server, SQL Server Management Studio (SSMS), Docker, Power BI Desktop, Power Query, DAX

## 1. Mục tiêu nghiệp vụ

Dự án tiếp cận bài toán dưới góc nhìn của một chuyên viên phân tích dữ liệu vận hành logistics, tập trung vào 5 câu hỏi:

1. Khối lượng đơn lấy hàng và giao hàng biến động như thế nào theo ngày? Ngày nào là cao điểm?
2. Hoạt động lấy hàng có đáp ứng khung giờ đã hẹn không? Tỷ lệ trễ biến động ra sao?
3. Thời gian giao hàng điển hình là bao lâu? Nhóm đơn có thời gian xử lý dài phân bố như thế nào?
4. Năng suất nhân viên giao nhận thay đổi như thế nào theo ngày?
5. Khu vực nào cần ưu tiên khảo sát và cải thiện hiệu suất vận hành?

## 2. Tổng quan dữ liệu

**Nguồn:** LaDe — Bộ dữ liệu giao hàng chặng cuối được công bố bởi nhóm nghiên cứu Wu và cộng sự (2023).

- [Tải bộ dữ liệu LaDe](https://huggingface.co/datasets/Cainiao-AI/LaDe/tree/main)
- [Trang tài liệu bộ dữ liệu](https://cainiaotechai.github.io/LaDe-website/)
- [Bài báo nghiên cứu](https://arxiv.org/abs/2306.10675)

Dự án sử dụng hai tệp CSV trích xuất từ LaDe, không sử dụng toàn bộ bộ dữ liệu gốc.

| Loại hoạt động | Số bản ghi | Thành phố |
| --- | ---: | --- |
| Lấy hàng (Pickup) | 531.115 | Hangzhou, Shanghai, Chongqing, Yantai, Jilin |
| Giao hàng (Delivery) | 472.419 | Hangzhou, Shanghai, Chongqing |
| **Tổng hoạt động** | **1.003.534** | **5 thành phố khác nhau** |

**Phạm vi:** 15 ngày, từ 18/03 đến 01/04. Dữ liệu trích xuất không cung cấp năm, vì vậy năm 2000 chỉ được dùng để chuẩn hóa và tính toán ngày tháng.

Tổng hoạt động là tổng số bản ghi Pickup và Delivery, không phải số đơn hàng duy nhất sau khi đối chiếu hai bảng.

## 3. Quy trình xử lý và phân tích dữ liệu

```mermaid
flowchart LR
    A[Raw CSV files] --> B[SQL Server staging tables]
    B --> C[Data quality checks and cleaning]
    C --> D[Clean pickup and delivery tables]
    D --> E[SQL exploratory analysis]
    D --> F[Power BI data model]
    F --> G[DAX measures]
    G --> H[Interactive dashboards]
```

### Kiểm tra và làm sạch dữ liệu

- Nhập hai tệp CSV vào SQL Server và giữ nguyên dữ liệu tại các bảng staging.
- Kiểm tra trùng mã đơn, dữ liệu thiếu, tính hợp lệ của ngày tháng và thứ tự các mốc thời gian.
- Khắc phục lỗi mã hóa tên thành phố thông qua bảng ánh xạ `city_name_map`.
- Chuẩn hóa ngày giờ và tính thời lượng xử lý theo phút, bao gồm các bản ghi qua ngày.
- Phân loại trạng thái lấy hàng theo khung giờ hẹn: sớm (Early), trong khung giờ (Within Window) và trễ (Late).
- Gán NULL cho thời lượng giao hàng âm ở 66 bản ghi, đồng thời giữ nguyên bản ghi gốc để truy vết.
- Giữ lại và đánh dấu 3.026 bản ghi giao hàng có thời lượng bằng 0.
- Không sử dụng các trường GPS trong phân tích chính vì tỷ lệ thiếu cao và hạn chế về định dạng tọa độ.

Hai bảng dữ liệu sạch giữ nguyên số lượng bản ghi ban đầu.

## 4. Phân tích dữ liệu bằng SQL

Sử dụng phép tổng hợp, biểu thức điều kiện, CTE, Window Functions và hàm phân vị để triển khai 5 module phân tích.

| Module | Nội dung phân tích |
| --- | --- |
| 1. Khối lượng hoạt động | Số bản ghi theo ngày, ngày cao điểm và thấp điểm |
| 2. Hiệu suất lấy hàng | Phân bố trạng thái, tỷ lệ lấy hàng trễ và xu hướng theo ngày |
| 3. Hiệu suất giao hàng | Thời gian giao trung bình, trung vị và P95 |
| 4. Năng suất nhân viên | Số nhân viên, ngày hoạt động của nhân viên và khối lượng xử lý bình quân |
| 5. Hiệu suất khu vực | Tỷ lệ lấy hàng trễ và thời gian giao hàng theo thành phố |

## 5. Mô hình dữ liệu và DAX

Mô hình gồm hai bảng dữ kiện (`clean_pickup`, `clean_delivery`) và hai bảng chiều (`DimDate`, `DimCity`), liên kết một-nhiều với hướng lọc đơn từ bảng chiều sang bảng dữ kiện. Hai bảng dữ kiện không liên kết trực tiếp với nhau.

```mermaid
flowchart TB
    DT["DimDate"] -->|"1 : many"| P["clean_pickup"]
    DT -->|"1 : many"| D["clean_delivery"]
    CT["DimCity"] -->|"1 : many"| P
    CT -->|"1 : many"| D
```

Xây dựng 19 Measure DAX phục vụ thống kê và tính toán động theo bộ lọc ngày và thành phố.

### Định nghĩa các KPI chính

| KPI | Cách tính | Đơn vị |
| --- | --- | --- |
| Total Activities | Tổng số bản ghi Pickup và Delivery | Bản ghi |
| Within Window Rate | Số đơn lấy trong khung giờ hẹn / tổng đơn Pickup | % |
| Late Pickup Rate | Số đơn lấy sau thời điểm hẹn muộn nhất / tổng đơn Pickup | % |
| Avg Late Minutes | Thời gian trễ bình quân của các đơn Pickup trễ | Phút |
| Avg Delivery Duration | Thời gian bình quân từ lúc nhận đến lúc giao hoàn tất, loại thời lượng âm | Phút |
| Median Delivery Duration | Phân vị thứ 50 của thời lượng giao hàng hợp lệ | Phút |
| P95 Delivery Duration | Phân vị thứ 95 của thời lượng giao hàng hợp lệ | Phút |
| Courier Productivity | Tổng số bản ghi hoạt động / số cặp nhân viên-ngày có hoạt động | Đơn/người/ngày hoạt động |

Thời lượng giao hàng hợp lệ trong dự án bao gồm thời lượng bằng 0 và loại trừ thời lượng âm. Năng suất được tính theo ngày hoạt động, không phải theo giờ làm việc.

## 6. Dashboard Power BI

### Trang 1 — Executive Overview (Tổng quan vận hành)

- Tổng số hoạt động Pickup, Delivery và tổng kết hợp.
- Xu hướng khối lượng theo ngày.
- So sánh khối lượng theo thành phố.
- Bộ lọc ngày và thành phố tương tác.

![Trang tổng quan vận hành](images/Executive_Overview.png)

### Trang 2 — Operational Performance (Hiệu suất vận hành)

- Tỷ lệ lấy hàng trong khung giờ và tỷ lệ trễ.
- Thời gian giao hàng trung bình và P95.
- Phân bố trạng thái Pickup, xu hướng tỷ lệ trễ theo ngày.
- So sánh thời gian giao hàng trung bình, trung vị và P95 theo ngày.

![Trang hiệu suất vận hành](images/Operational_Performance.png)

### Trang 3 — Courier & Regional Performance (Năng suất nhân viên và hiệu suất khu vực)

- Số nhân viên Pickup và Delivery riêng biệt.
- Năng suất theo ngày hoạt động của nhân viên.
- Xu hướng năng suất hằng ngày.
- So sánh tỷ lệ Pickup trễ và thời gian giao hàng giữa các thành phố.

![Trang năng suất và hiệu suất theo khu vực](images/Courier_Regional_Performance.png)

## 7. Kết quả phân tích và đề xuất

### 7.1. Nhu cầu lấy hàng cao điểm đi kèm tỷ lệ trễ cao hơn

Ngày 23/03 ghi nhận **38.516 đơn Pickup**, tăng 22,76% so với ngày 18/03 (31.376 đơn). Tỷ lệ lấy hàng trễ tăng từ 1,37% lên 3,08%, trong khi số nhân viên lấy hàng hoạt động chỉ tăng từ 4.015 lên 4.119 người (+2,59%).

**Đề xuất:** Rà soát sự cân đối giữa nhu cầu và nguồn lực; thử nghiệm phân bổ nhân viên linh hoạt vào ngày có nhu cầu cao. Mối liên hệ quan sát được chưa chứng minh quan hệ nhân quả.

### 7.2. Tỷ lệ lấy hàng trễ thấp nhưng thời gian trễ đáng chú ý

| Trạng thái lấy hàng | Số đơn | Tỷ trọng |
| --- | ---: | ---: |
| Trong khung giờ hẹn | 376.830 | 70,95% |
| Sớm | 142.878 | 26,90% |
| Trễ | 11.407 | 2,15% |

Nhóm đơn trễ có thời gian vượt khung giờ hẹn trung bình **95,88 phút**.

**Đề xuất:** Xây dựng cơ chế cảnh báo sớm cho các đơn sắp quá hạn và khảo sát nguyên nhân trễ lặp lại. Cần đánh giá đơn lấy sớm riêng với đơn lấy trong khung giờ.

### 7.3. Một nhóm đơn có thời gian giao hàng kéo dài

Kết quả trên 472.353 bản ghi có thời lượng giao hàng hợp lệ:

| Chỉ tiêu | Thời gian (phút) |
| --- | ---: |
| Trung bình | 176,76 |
| Trung vị | 93 |
| P95 | 486 |

Trung bình cao hơn trung vị đáng kể, kết hợp P95 ở mức 486 phút cho thấy có nhóm đơn giao hàng mất nhiều thời gian.

**Đề xuất:** Theo dõi trung vị và P95 song song với trung bình; khảo sát nhóm đơn có thời lượng đặc biệt dài. P95 là chỉ tiêu mô tả, không phải ngưỡng SLA cam kết.

### 7.4. Hangzhou tập trung tỷ trọng lớn các đơn Pickup trễ

Hangzhou có 188.035 đơn Pickup (35,40% tổng số đơn Pickup) và 5.847 đơn trễ (51,26% tổng số đơn Pickup trễ). Tỷ lệ trễ tại đây đạt **3,11%**, cao hơn mức chung 2,15%.

**Đề xuất:** Ưu tiên phân tích chi tiết Hangzhou theo khu vực, khối lượng công việc của nhân viên và khung giờ hẹn nhằm xác định điểm nghẽn.

### 7.5. Chongqing có thời gian giao hàng dài nhất trong ba thành phố có dữ liệu Delivery

| Thành phố | Trung bình (phút) | P95 (phút) |
| --- | ---: | ---: |
| Chongqing | 319,79 | 1.033 |
| Hangzhou | 146,43 | 386 |
| Shanghai | 106,00 | 237 |

Thời gian giao trung bình tại Chongqing cao gấp khoảng **3,02 lần** Shanghai.

**Đề xuất:** Thu thập thêm thông tin về phân công đơn, đặc điểm tuyến đường và điều kiện vận hành trước khi quyết định cải thiện quy trình tại Chongqing.

### Tổng hợp năng suất nhân viên

| Loại hoạt động | Số nhân viên riêng biệt | Tổng ngày hoạt động của nhân viên | Đơn/người/ngày hoạt động |
| --- | ---: | ---: | ---: |
| Pickup | 8.933 | 61.699 | 8,61 |
| Delivery | 1.870 | 19.945 | 23,69 |

Chênh lệch năng suất không đủ để kết luận nhân viên Delivery hiệu quả hơn Pickup, do tính chất công việc và phạm vi địa lý khác nhau, đồng thời thiếu dữ liệu giờ làm việc.

## 8. Cấu trúc thư mục dự án

Cấu trúc đề xuất khi đưa toàn bộ dự án lên GitHub; cần đối chiếu tên các tệp SQL và Power BI thực tế trước khi đăng.

```text
LaDe_Logistics_Analytics/
├── README.md
├── data/
├── sql/
│   ├── 01_create_database.sql
│   ├── 02_import_data.sql
│   ├── 03_data_quality.sql
│   ├── 04_data_cleaning.sql
│   └── 05_data_analysis.sql
├── powerbi/
│   └── LaDe_Logistics_Dashboard.pbix
├── images/
│   ├── Executive_Overview.png
│   ├── Operational_Performance.png
│   └── Courier_Regional_Performance.png
└── report/
```

## 9. Hướng dẫn tái thực hiện dự án

1. Chuẩn bị hai tệp dữ liệu trích xuất `pickup_five_cities.csv` và `delivery_five_cities.csv`. Nếu dùng dữ liệu LaDe khác, cần tái tạo phạm vi phân tích tương ứng; kết quả có thể khác nếu các bản ghi trích xuất khác nhau.
2. Khởi động SQL Server (qua Docker nếu dùng môi trường tương tự) và kết nối bằng SSMS.
3. Điều chỉnh đường dẫn nhập CSV theo môi trường thực tế và chạy lần lượt các tệp SQL từ 01 đến 05.
4. Mở báo cáo Power BI, điều chỉnh kết nối đến SQL Server nếu cần. Môi trường dự án sử dụng `localhost,1434` và cơ sở dữ liệu `LaDe_Logistics`.
5. Làm mới dữ liệu nếu cần, đối chiếu số bản ghi và KPI với SQL, kiểm tra bộ lọc ngày và thành phố.

Báo cáo sử dụng chế độ Import; có thể xem và phân tích dữ liệu đã nhập mà không cần SQL Server đang chạy. Khi làm mới dữ liệu từ nguồn, cần kết nối SQL Server hoạt động.

## 10. Giới hạn dữ liệu và phân tích

- Phạm vi chỉ gồm 15 ngày từ hai tệp trích xuất, chưa đại diện cho toàn bộ LaDe.
- Năm 2000 là năm quy ước, không phải năm vận hành thực tế.
- Tổng hoạt động không đồng nghĩa số đơn hàng duy nhất giữa hai tập dữ liệu.
- Pickup có dữ liệu của 5 thành phố, trong khi Delivery chỉ có 3 thành phố trong phạm vi này.
- Các trường GPS bị thiếu hoặc có hạn chế về tọa độ, nên chưa phân tích tuyến đường và khoảng cách.
- Các trường hợp giao trong 0 phút vẫn được giữ lại; kết quả có thể nhạy với cách xử lý nhóm này.
- Không có thời hạn SLA giao hàng đã xác minh để tính tỷ lệ giao hàng đúng hạn.
- Năng suất chưa phản ánh số giờ làm việc thực tế hay độ phức tạp từng đơn.
- Kết quả mang tính mô tả; các đề xuất chưa được triển khai hay đánh giá hiệu quả thực tế.

## 11. Tài liệu tham khảo

Wu và cộng sự (2023), *LaDe: The First Comprehensive Last-mile Delivery Dataset from Industry*. [Bài báo nghiên cứu](https://arxiv.org/abs/2306.10675).

Tài liệu bộ dữ liệu ghi nhận giấy phép Apache-2.0. Cần kiểm tra các điều khoản áp dụng trước khi phân phối lại dữ liệu thô.

Dự án portfolio cá nhân nhằm thể hiện kỹ năng SQL, xử lý dữ liệu, phân tích nghiệp vụ, xây dựng mô hình dữ liệu, DAX và trực quan hóa bằng Power BI.

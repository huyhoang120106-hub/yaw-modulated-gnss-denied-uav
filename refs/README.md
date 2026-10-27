# Tài liệu tham khảo

Mã nguồn tham số (`config/params_default.m`) trích theo các tài liệu dưới đây.
File PDF giữ ở máy (bản quyền của nhà xuất bản); ở đây chỉ ghi trích dẫn.

| Mã | Tài liệu | Dùng cho |
|---|---|---|
| CB | Hao Chen, He Bai, "Model-Based Invariant Filters for Quadcopter Wind Estimation", IEEE Trans. Aerospace and Electronic Systems 62 (2026) 528–537, doi:10.1109/TAES.2025.3623086 | baseline: SK8 (Table II), mô hình lực cản eq. (5) và Sec. IV-B, lực đẩy eq. (30), gió Table III, ma trận quan sát Sec. III.C |
| ICM | TDK InvenSense, ICM-20689 datasheet, DS-000114 rev. 2.2, 2018-03-14 (file người dùng: `ICM-20689-v2_2-002.pdf`; bản công khai: https://cdn.sparkfun.com/assets/7/5/4/3/1/ICM-20689-v2.2-002.pdf) | IMU: Table 1 gyro, Table 2 gia tốc kế (nhiễu, dung sai bias, hệ số nhiệt, hệ số tỉ lệ, cross-axis) |
| vB | Floris van Breugel, "A Nonlinear Observability Analysis of Ambient Wind Estimation with Uncalibrated Sensors, Inspired by Insect Neural Encoding", arXiv:2106.03974 (CDC 2021) | cách chọn điểm đánh giá trong phân tích quan sát |
| MIL | MIL-F-8785C, mô hình nhiễu động Dryden độ cao thấp | gió (Phase 2) |
| TM | T-Motor, MN505-S KV320 test data, https://store.tmotor.com/goods.php?id=698 (đọc 2026-10-27): 24 V, môi trường 9,5 °C, cánh P20*6 và P22*6.6; ga 40–100 %; lực đẩy, mô-men, dòng, RPM. Không có hàng MF2009 (cánh của CB, 20,4 in × 7,3 in) → dùng P20*6, cánh 20 inch gần nhất | Phase 3D: rotor SK8 (lực đẩy, mô-men yaw, dòng cho nhiễu từ kế, tốc độ) |
| UBX | u-blox, NEO-M8 data sheet, UBX-15031086 R14, 30-Sep-2025, Table 1 (https://content.u-blox.com/sites/default/files/NEO-M8-FW3_DataSheet_UBX-15031086.pdf) | Phase 3D: GNSS ngang 2,5 m CEP (GPS & GLONASS), 2,0 m có SBAS; 5 Hz (NEO-M8N) |

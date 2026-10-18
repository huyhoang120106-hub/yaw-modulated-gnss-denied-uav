# Tài liệu tham khảo

Mã nguồn tham số (`config/params_default.m`) trích theo các tài liệu dưới đây.
File PDF giữ ở máy (bản quyền của nhà xuất bản); ở đây chỉ ghi trích dẫn.

| Mã | Tài liệu | Dùng cho |
|---|---|---|
| CB | Hao Chen, He Bai, "Model-Based Invariant Filters for Quadcopter Wind Estimation", IEEE Trans. Aerospace and Electronic Systems 62 (2026) 528–537, doi:10.1109/TAES.2025.3623086 | baseline: SK8 (Table II), mô hình lực cản eq. (5) và Sec. IV-B, lực đẩy eq. (30), gió Table III, ma trận quan sát Sec. III.C |
| ICM | TDK InvenSense, ICM-20689 datasheet, DS-000114 rev. 2.2, 2018-03-14 (file người dùng: `ICM-20689-v2_2-002.pdf`; bản công khai: https://cdn.sparkfun.com/assets/7/5/4/3/1/ICM-20689-v2.2-002.pdf) | IMU: Table 1 gyro, Table 2 gia tốc kế (nhiễu, dung sai bias, hệ số nhiệt, hệ số tỉ lệ, cross-axis) |
| vB | Floris van Breugel, "A Nonlinear Observability Analysis of Ambient Wind Estimation with Uncalibrated Sensors, Inspired by Insect Neural Encoding", arXiv:2106.03974 (CDC 2021) | cách chọn điểm đánh giá trong phân tích quan sát |
| MIL | MIL-F-8785C, mô hình nhiễu động Dryden độ cao thấp | gió (Phase 2) |

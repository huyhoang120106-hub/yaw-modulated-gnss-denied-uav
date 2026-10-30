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
| MPU | InvenSense, MPU-6000/MPU-6050 Product Specification, PS-MPU-6000A-00 rev. 3.1 (https://cdn.sparkfun.com/datasheets/Components/General%20IC/PS-MPU-6000A.pdf) | IMU chính của Pixhawk 1 (Iris+); độ nhạy g của gyro 0,1 °/s/g (tuỳ chọn rung); `analysis/platform_params.md` |
| RSi, RSc | ethz-asl/rotors_simulator (master, đọc 2026-10-29): `rotors_description/urdf/iris.xacro`, `component_snippets.xacro` | nền tảng tham chiếu đề xuất: khối lượng, J, rotor, IMU ADIS16448, GPS, từ kế |
| X5 | PX4/PX4-gazebo-models (main, đọc 2026-10-29): `models/x500_base/model.sdf`, `models/x500/model.sdf` | so sánh nền tảng PX4 x500 |
| IRIS | Adafruit product 2199, "3DR Iris+" specifications | khối lượng 1282 g, tải 400 g, pin 3S 5,1 Ah |
| APv, APp | ArduPilot docs: "Measuring Vibration", "Pixhawk overview" | mức rung (VIBE) của IRIS; cảm biến Pixhawk 1 |
| PAR | Parrot Drones SAS, US 10,191,080 B2 (2019-01-29), "Drone including advance means for compensating the bias of the inertial unit as a function of the temperature" (Google Patents, đọc 2026-10-30) | nhiệt độ IMU của quadricopter "between +30° C. and +60° C during a same use" (không có tốc độ) |
| SM | M. Silic, K. Mohseni, "Correcting Current-Induced Magnetometer Errors on UAVs: An Online Model-Based Approach", IEEE Sensors J. (2019), doi:10.1109/JSEN.2019.2945201 | sai số yaw do dòng động cơ: 17,2–18,6° (chưa sửa), 1,3–3,7° (đã sửa), Table III; cánh bằng, đo trên bàn; lý do chọn heading 1° |

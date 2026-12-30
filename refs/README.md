# Tài liệu tham khảo

Mọi nguồn mà repo đã dùng hoặc nhắc tới, gom về một chỗ (2026-11-24). Trước đây chúng nằm rải rác trong `config/`, `experiments/`, `analysis/` và `analysis/staged/env/LIT_competitors.md`.

- File PDF giữ ở máy (bản quyền của nhà xuất bản); ở đây chỉ ghi trích dẫn.
- Mã trong cột đầu là mã mà code và tài liệu đang dùng, ví dụ `[CB]`, `[ICM]` trong `config/*.m`.
- Bản BibTeX: `refs/references.bib`. Nó chỉ chứa thông tin đã có trong repo; mục nào thiếu tên bài, trang hay tác giả thì có ghi chú `note`. **Không trích một mục chưa kiểm** cho tới khi bổ sung và đọc nó.

**Kiểm trích dẫn (2026-11-29, research kit `rk-verify`; kết quả `refs/CITATION_CHECK.txt`):**
- Cả 52 mục của `references.bib` (40 cũ + 12 thêm mục H) và mọi DOI / mã arXiv trong bảng dưới đều tồn tại và đúng bài; không có trích dẫn bịa. 36 xác minh tự động, 15 không có cơ sở dữ liệu (kiểm tay bằng link / git), 1 lỗi định dạng của arXiv (kiểm tay).
- 14 mục sai hoặc thiếu thông tin đã được sửa từ Crossref / DataCite / arXiv / trang tiêu đề PDF.
- Các mục không có cơ sở dữ liệu (datasheet, phần mềm, tiêu chuẩn, bằng sáng chế) được kiểm bằng đường link hoặc git.
- Chưa kiểm lại được: crocoll2015 (trang KIT không vào được), IST8310 và MS5611 (không có link).

**Quy tắc chất lượng nguồn cho bài báo (user, 2026-12-06):** bài báo nhắm Q1, chỉ trích tạp chí chất lượng. Không trích
tạp chí Q3 trở xuống (SCImago SJR), không trích nguồn không uy tín, preprint chưa bình duyệt hay hội nghị yếu. Được trích:
tạp chí Q1–Q2 không thuộc MDPI, có tên tuổi trong ngành (danh sách bên dưới); nơi đăng nào chưa xác nhận được hạng thì không trích; hội nghị lớn có bình duyệt của ngành (IEEE CDC, ICRA, ION GNSS/ITM, ISPRS, IFAC World Congress);
nguồn số liệu gốc không phải bài báo (datasheet, tiêu chuẩn MIL, dữ liệu gió, phần mềm, bằng sáng chế, luận án tiến sĩ)
khi chúng là nơi duy nhất có giá trị đó. Nguồn bị loại chuyển sang `refs/excluded.bib` (giữ để truy vết, không trích).
Hạng tra ngày 2026-12-06 (nguồn thứ cấp, vì scimagojr.com chặn máy; cần kiểm lại trên SCImago trước khi nộp):

| nơi đăng | hạng SJR tốt nhất | SJR 2024 | quyết định |
|---|---|---|---|
| IEEE TAES, IEEE TAC, Automatica, IEEE TIM, IEEE Sensors J., IEEE RA-L, J. Geodesy, RAS, IJRR, NAVIGATION, IEEE RAM, Found. Trends ML | Q1 | 0,98–3,80 (FTML 22,8) | giữ |
| Sensors, Remote Sensing, Drones (MDPI) | Q1 (Drones: CiteScore Q1, SJR chưa đọc được) | 0,76 / 1,02 / 0,96 | **loại: không trích bất kỳ tạp chí MDPI nào** (user 2026-12-06) (RU, TI26, RLAKF) |
| Int. J. Micro Air Vehicles | Q2 theo CiteScore (SJR quartile chưa xác nhận) | 0,37 | **loại** (HA22): không chắc uy tín |
| IMAV 2018, CCDC 2019, ISITIA 2026 | hội nghị yếu | — | **loại** (HA18, QU19, AL26) |
| arXiv chưa đăng (gallo2021, sarkka2013vb) | không bình duyệt | — | **loại** (GA, SH13) |
| arXiv đã đăng (vanbreugel2021, tagliabue2021, zhang2021vid, semiaero2023) | — | — | trích bản đã đăng (CDC, ICRA, ICRA, IEEE Sensors J.) |
| ICAR 2023 (scheiber2023) | hạng hội nghị chưa xác nhận | — | **loại** (SC23) |

Loại khỏi danh mục trích dẫn không đổi kiểm tra tính mới: QU19, AL26, GA vẫn được tính khi so hướng E2 (người phản biện vẫn có thể biết chúng).

**Danh sách tạp chí được trích** (đã có trong danh mục, hạng tra 2026-12-06): IEEE TAES, IEEE TAC, Automatica, IEEE TIM,
IEEE Sensors J., IEEE RA-L, IEEE RAM, IJRR, Robotics and Autonomous Systems, J. Geodesy, NAVIGATION, Found. Trends ML.
Được nhắm khi tìm bài mới (phải tra hạng trước khi thêm): IEEE TCST, IEEE T-RO, J. Guidance Control Dynamics (AIAA),
J. Aircraft (AIAA), Aerospace Sci. Technol., Control Eng. Practice, GPS Solutions, J. Field Robotics, IEEE/ASME TMech,
Atmos. Meas. Tech., J. Atmos. Oceanic Technol., Boundary-Layer Meteorol. Không trích: MDPI, Hindawi, tạp chí trong
danh sách predatory, hội nghị khu vực / chưa rõ hạng, preprint chưa đăng.

**Trạng thái đọc:**

| ký hiệu | nghĩa |
|---|---|
| **Đọc** | đã đọc toàn văn, hoặc đọc đúng phần được dùng (bảng, chương) |
| **Tóm tắt** | chỉ đọc abstract |
| **Snippet** | chỉ thấy qua kết quả tìm kiếm; phải đọc trước khi trích |
| **Nhắc tên** | chỉ nhắc tên trong kế hoạch; chưa đọc, thông tin chưa đủ |
| **Người dùng** | giá trị do người dùng đưa, nguồn chưa đọc lại |

**Số lượng:** 82 dòng (một số dòng gộp vài nguồn cùng loại, ví dụ nhiều file của cùng một repo). Đọc: 43; tóm tắt: 3; snippet: 21; nhắc tên: 13; người dùng: 1; đã bỏ: 1.

## A. Nền tảng, cảm biến và tham số

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| CB | Hao Chen, He Bai, "Model-Based Invariant Filters for Quadcopter Wind Estimation", IEEE Trans. Aerospace and Electronic Systems 62 (2026) 528–537, doi:10.1109/TAES.2025.3623086 | Đọc toàn văn; **đối chiếu từng số với PDF ngày 2026-12-02** (`refs/pdf/`, không đưa lên git): Table II (7,910 kg; 1,0414 m; MN505-S 320 kV; MF2009; GPS 5 Hz; IMU 200 Hz), eq. (30), Sec. IV-B (D tuyến tính 2,74/1,44/2,67; bậc hai 0,36/0,28/0,35), Table III (7,0039; thử 6,13–8,49), Tables VI/VIII đều khớp. Lưu ý: CB dùng Pixhawk Orange Cube + ArduPilot; dự án dùng bộ cảm biến Pixhawk 4 (lựa chọn của người dùng) | baseline: SK8 (Table II), mô hình lực cản eq. (5) và Sec. IV-B, lực đẩy eq. (30), gió Table III, ma trận quan sát Sec. III.C |
| ICM | TDK InvenSense, ICM-20689 datasheet, DS-000114 rev. 2.2, 2018-03-14 (file người dùng: `ICM-20689-v2_2-002.pdf`; bản công khai: https://cdn.sparkfun.com/assets/7/5/4/3/1/ICM-20689-v2.2-002.pdf) | Đọc | IMU: Table 1 gyro, Table 2 gia tốc kế (nhiễu, dung sai bias, hệ số nhiệt, hệ số tỉ lệ, cross-axis) |
| MPU | InvenSense, MPU-6000/MPU-6050 Product Specification, PS-MPU-6000A-00 rev. 3.1 (https://cdn.sparkfun.com/datasheets/Components/General%20IC/PS-MPU-6000A.pdf) | Đọc | IMU chính của Pixhawk 1 (Iris+); độ nhạy g của gyro 0,1 °/s/g (tuỳ chọn rung); `analysis/platform_params.md` |
| ADIS | ADIS16448 Rev. H, bảng thông số (bản sao trên radiolocman.com, datasheet di=449187) | Đọc | cấp IMU công nghiệp (`experiments/wpn/wpn_params.m`, `analysis/criterion_escape_v2.md`) |
| IST | iSentek IST8310 datasheet v1.5, Sec. 4.4 | Đọc | từ kế Pixhawk 4 (`config/p3_params.m`, `config/sk8_px4_params.m`) |
| MS | TE MS5611-01BA03 data sheet 06/2017 | Đọc | khí áp kế Pixhawk 4 |
| UBX | u-blox, NEO-M8 data sheet, UBX-15031086 R14, 30-Sep-2025, Table 1 (https://content.u-blox.com/sites/default/files/NEO-M8-FW3_DataSheet_UBX-15031086.pdf) | Đọc | GNSS ngang 2,5 m CEP (GPS & GLONASS), 2,0 m có SBAS; 5 Hz (NEO-M8N) |
| TM | T-Motor, MN505-S KV320 test data, https://store.tmotor.com/goods.php?id=698 (đọc 2026-10-27): 24 V, môi trường 9,5 °C, cánh P20\*6 và P22\*6.6; ga 40–100 %; lực đẩy, mô-men, dòng, RPM. Không có hàng MF2009 (cánh của CB, 20,4 in × 7,3 in) → dùng P20\*6, cánh 20 inch gần nhất | Đọc | Phase 3D: rotor SK8 (lực đẩy, mô-men yaw, dòng cho nhiễu từ kế, tốc độ) |
| RU | Rudyk et al., Sensors 20(17) (2020) 4841, doi:10.3390/s20174841 | Đọc (Allan deviation của MPU-6050) | độ ổn định bias gyro cấp G1 (`config/p3_params.m`, `analysis/wp1bs_params.m`) (**đã loại khỏi trích dẫn 2026-12-06: MDPI**, `excluded.bib`) |
| HA18 | Hattenberger, "Precision Landing for Fixed-wing UAV using Ultra-Wide-Band Ranging", IMAV 2018, paper 30 | Đọc | UWB DW1000M: độ chính xác, tầm, tần số (`analysis/wp1bs_params.m`) (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| HA22 | Hattenberger, Bronz, Condomines, "Evaluation of drag coefficient for a quadrotor model", IMAV 2022, paper 4; bản mở rộng IJMAV 15 (2023), doi:10.1177/17568293221148378 | Đọc | lực cản tuyến tính \|D\| = k Va, Fig. 6 (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| SM | M. Silic, K. Mohseni, "Correcting Current-Induced Magnetometer Errors on UAVs: An Online Model-Based Approach", IEEE Sensors J. (2019), doi:10.1109/JSEN.2019.2945201 | Đọc | sai số yaw do dòng động cơ: 17,2–18,6° (chưa sửa), 1,3–3,7° (đã sửa), Table III; lý do chọn heading 1° |
| PAR | Parrot Drones SAS, US 10,191,080 B2 (2019-01-29), "Drone including advance means for compensating the bias of the inertial unit as a function of the temperature" (Google Patents, đọc 2026-10-30) | Đọc | nhiệt độ IMU "between +30° C. and +60° C during a same use" (không có tốc độ) |
| IRIS | Adafruit product 2199, "3DR Iris+" specifications | Đọc | khối lượng 1282 g, tải 400 g, pin 3S 5,1 Ah |
| PX4p | PX4 docs, "Pixhawk 4" | Đọc | tên bộ cảm biến: ICM-20689 (+ BMI055), IST8310, MS5611, NEO-M8N |
| APv, APp | ArduPilot Copter docs: "Measuring Vibration" (đọc 2026-10-29), "Pixhawk overview" | Đọc | mức rung (VIBE) của IRIS; cảm biến Pixhawk 1 |
| APd, APc | ArduPilot docs "Advanced Compass Setup"; ArduPilot master: `ArduCopter/compassmot.cpp`, `AP_Compass/CompassCalibrator.cpp`, `AP_Compass/AP_Compass.cpp` (đọc 2026-10-26) | Đọc | hiệu chỉnh từ kế, ngưỡng chấp nhận |
| RS, RSi, RSc | ethz-asl/rotors_simulator @ cd813b7a (`gazebo_imu_plugin.h`, `.cpp`); master, đọc 2026-10-29: `rotors_description/urdf/iris.xacro`, `component_snippets.xacro` | Đọc | mặc định IMU ADIS16448; nền tảng tham chiếu Iris: khối lượng, J, rotor, GPS, từ kế |
| PXo, PXh, PXi, PXs | PX4/PX4-SITL_gazebo-classic: @ 75781141 (`include/gazebo_imu_plugin.h`); @ 807b67bb (head 2026-07-15) và main (đọc 2026-10-26): `models/iris/iris.sdf.jinja`, `src/gazebo_motor_model.cpp`, `src/gazebo_gps_plugin` | Đọc | nhiễu IMU mô phỏng của PX4; khối lượng, quán tính, hằng số động cơ, rotor drag; GPS |
| X5 | PX4/PX4-gazebo-models (main, đọc 2026-10-29): `models/x500_base/model.sdf`, `models/x500/model.sdf` | Đọc | so sánh nền tảng PX4 x500 |
| WMM | NOAA NCEI World Magnetic Model | Đọc | cường độ từ trường 25 000–65 000 nT |
| ISA | ISO 2533, khí quyển tiêu chuẩn | Đọc | mật độ không khí, áp suất |
| vB | Floris van Breugel, "A Nonlinear Observability Analysis of Ambient Wind Estimation with Uncalibrated Sensors, Inspired by Insect Neural Encoding", arXiv:2106.03974 (CDC 2021) | Đọc | cách chọn điểm đánh giá trong phân tích quan sát |

## B. Gió: mô hình và dữ liệu đo

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| MIL | MIL-F-8785C, mô hình nhiễu động Dryden độ cao thấp | Đọc (công thức thang độ dài, cường độ) | gió truth (Phase 2 trở đi), `wind/mil_low_altitude.m` |
| IEC | IEC 61400-1 Ed. 3, Annex B (mô hình Kaimal), hệ số tương quan không gian | Người dùng (tiêu chuẩn không công khai) | `analysis/wp1bs_params.m` |
| TAY | Taylor (1921), khuếch tán rối | Nhắc tên | phương sai của tích phân vận tốc dừng (`analysis/staged/A0.md`) |
| KS | Wiener / Kolmogorov–Szegő, sai số dự báo tối ưu | Nhắc tên | sàn dự báo gió, claim C1 (`analysis/staged/A0.md`) |
| MoTUS | MoTUS, EPFL, đo gió 20 Hz (Gill WindMaster), Zenodo, doi:10.5281/zenodo.1033386, CC BY 4.0 (https://zenodo.org/records/1033386) | Đọc (dùng làm gió nhẹ) | `experiments/wpn/wpn_wind_data.m`, `config/sk8_px4_params.m` |
| WFIP2 | WFIP2, `wfip2/met.z21` (sonic R.M. Young 81000 ở 21 m; mức 00 20 Hz và b0 15 phút), https://a2e.energy.gov, https://wdh.energy.gov | Đọc (dùng làm gió vừa và mạnh) | `experiments/p1/wfip2_*.py`, `data/README_wind.md` |
| M5 | NREL NWTC M5 tower | Đã bỏ (không tải được, thay bằng WFIP2) | `analysis/staged/P1.md` |

## C. Bộ lọc thích nghi và thuật toán đối thủ

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| MS99 | Mohamed, Schwarz, "Adaptive Kalman filtering for INS/GPS", J. Geodesy 73(4) (1999) 193–203, doi:10.1007/s001900050236 | Đọc toàn văn 2026-12-13 (PDF từ user, `refs/pdf/`, không commit) | đối thủ IAE-R; bài báo chọn cửa sổ 100 epoch (tr. 200), luận án 20 epoch |
| MO99 | Mohamed, luận án tiến sĩ, Univ. Calgary 1999, UCGE 20127 (ucalgary.ca/engo_webdocs/KPS/99.20127.AMohamed.pdf) | Đọc (ch. 4–5, 9) | IAE-R: eq. 4.17, cửa sổ 20 epoch (`estimator/akf_ekf_step.m`, `experiments/p2/akf_params.m`) |
| SN09 | Särkkä, Nummenmaa, "Recursive noise adaptive Kalman filtering by variational Bayesian approximations", IEEE TAC 54(3) (2009) 596–600, doi:10.1109/TAC.2008.2008348 | Đọc toàn văn 2026-12-13 (bản preprint tác giả 5 trang, `refs/pdf/`; chưa đối chiếu bản đăng) | đối thủ VB-AKF (Algorithm 1) |
| SH13 | Särkkä, Hartikainen, "Variational Bayesian adaptation of noise covariances in non-linear Kalman filtering", arXiv:1302.0681 (2013) | Đọc | dạng EKF của VB-AKF (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| SAG | Sage–Husa (1969), ước lượng hiệp phương sai thích nghi | Nhắc tên | xét và không chọn (`LIT_competitors.md`) |
| MAG | Magill (1965), ước lượng thích nghi nhiều mô hình | Nhắc tên | trọng số MMAE (`ENV1c_criteria.md`) |
| MAY | Maybeck (1982), MMAE / IMM | Nhắc tên | xét và không chọn |
| PX4e | PX4-Autopilot `main`, EKF2 drag fusion: `src/modules/ekf2/EKF/aid_sources/drag/drag_fusion.cpp`, `params_drag.yaml`, `params_wind.yaml`, `module.yaml` (đọc 2026-11-17) | Đọc | E0 (cách cài của PX4): EKF2_BCOEF_X/Y, EKF2_MCOEF, EKF2_DRAG_NOISE |
| PX4d | PX4 docs: "Using PX4's Navigation Filter (EKF2)"; tham số EKF2_ACC_NOISE, EKF2_WIND_NSD, EKF2_NOAID_TOUT, EKF2_REQ_EPH, COM_POS_FS_EPH, MPC_TILTMAX_AIR | Đọc | cài đặt E0p; nghiêng tối đa 45° |
| AP3 | ArduPilot EKF3 drag fusion | Snippet | họ "drag fusion với trạng thái gió" |

## D. Điều hướng nhờ mô hình động lực / lực cản (công trình gần nhất)

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| KS18 | Khaghani, Skaloud, "Assessment of VDM-based autonomous navigation of a UAV under operational conditions", Robotics and Autonomous Systems 106 (2018) 152–164, doi:10.1016/j.robot.2018.05.007 | Đọc | đối thủ kdall (VDM) |
| KS16a | Khaghani, Skaloud, ISPRS Archives XL-3/W4 (2016) | Đọc | VDM |
| KS16b | Khaghani, Skaloud, NAVIGATION (2016), doi:10.1002/navi.140 | Đọc toàn văn 2026-12-13 (PDF ở refs/pdf/) | VDM cánh bằng; gió = random walk, Q đặt tay (σ 0,1 m/s², tr. 354); không nhận dạng luật gió |
| KS-EPFL | EPFL infoscience 221060, "Evaluation of wind effects on UAV autonomous navigation based on vehicle dynamic model" | Snippet | ảnh hưởng của gió lên VDM |
| CR15 | Crocoll, *Modellbasierte Quadrokopter-Navigation mit Laserstützung*, luận án KIT 2015 (tên kiểm theo trang bìa PDF, 2026-11-30), publikationen.bibliothek.kit.edu/1000047229 | Đọc (ch. 6) | VDM cho quadrotor (§6.3, eq. 6.56–6.58) |
| CR13 | Crocoll, Görcke, Trommer, Holzapfel, "Unified Model Technique for Inertial Navigation Aided by Vehicle Dynamics Model", NAVIGATION 60(3) (2013) 179–193, doi:10.1002/navi.39 (Crossref 2026-11-30) | Đọc toàn văn 2026-12-13 (PDF từ user, `refs/pdf/`, không commit) | nền tảng ghép INS+VDM (Unified Model); mô phỏng máy bay DA42, gió là trạng thái Gauss–Markov bậc 1 (p. 191); không nhận dạng tham số gió |
| CR14 | Crocoll, Seibold, Scholz, Trommer, "Model-Aided Navigation for a Quadrotor Helicopter…", NAVIGATION 61(4) (2014) 253–271, doi:10.1002/navi.68 (Crossref 2026-11-30) | Đọc toàn văn 2026-12-13 (PDF từ user, `refs/pdf/`, không commit) | VDM tịnh tiến cho quadrotor, bay thật trong nhà/ngoài trời, gió lặng (p. 264); không có gió trong mô hình (p. 259) |
| CT14 | Crocoll, Trommer, "Quadrotor Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation" (2014), KIT 1000045391 | Snippet | VDM cho quadrotor |
| AB13 | Abeywardena et al., IEEE RAM 20(4) (2013); arXiv:1509.03388 | Đọc | đối thủ A2: lực cản tuyến tính, không khí đứng yên |
| AB14 | Abeywardena et al., IROS 2014, ước lượng trạng thái theo mô hình khi có gió | Đọc | xét và không chọn (cần camera) |
| LE14 | Leishman et al., IEEE CSM (2014) | Snippet | A2: mô hình lực cản tuyến tính |
| MU16 | Mueller et al. (2016), quadrotor có hệ số lực cản và gió trong trạng thái | Snippet | VDM |
| SV19 | Svacha et al., IEEE RA-L (2019) | Nhắc tên | cần đọc trước khi trích |
| BO21 | Böhm, Scheiber, Weiss, RSS 2021, nhận dạng hệ trực tuyến | Đọc | không phải điều hướng mất GNSS |
| CI23 | Cioffi et al., IEEE RA-L (2023), odometry quán tính học máy | Tóm tắt | xét và không chọn |
| DIDO, TLIO | DIDO (2022); TLIO | Nhắc tên | xét và không chọn |
| LY19 | Lyu et al., Sensors (2019) | Snippet | không chọn (cần LiDAR) |
| ALL | Allibert et al.; Paparazzi `dragspeed` | Snippet | vận tốc nhờ lực cản |
| GA | Gallo, arXiv:2102.00883, arXiv:2205.13242, arXiv:2303.03804 | Snippet | cánh bằng mất GNSS, gió giữ ở giá trị cuối (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| SAI | Ye, Song, Zhang, Zhang, Zeng, "Semi-Aerodynamic Model-Aided Invariant Kalman Filtering for UAV Full-State Estimation", IEEE Sensors J. 24(16):25920–25939 (2024), doi:10.1109/JSEN.2024.3414995 (Crossref 2026-12-13); arXiv:2310.01844 | Đọc toàn văn 2026-12-13 (bản arXiv v1, `refs/pdf/semiaero2023.pdf`; chưa đối chiếu bản đăng) | hỗ trợ bằng mô hình khí động |
| ASF | Airspeed-aided fixed-wing navigation, Sensors 22(9) (2022) 3156 | Snippet | hỗ trợ bằng tốc độ khí |
| TA21 | Tagliabue, How, "Airflow-Inertial Odometry for Resilient State Estimation on Multirotors", ICRA 2021, pp. 5736–5743, doi:10.1109/ICRA48506.2021.9561907 (Crossref 2026-12-13); arXiv:2105.13506 | Đọc toàn văn 2026-12-13 (bản arXiv, `refs/pdf/`; chưa đối chiếu bản đăng) | cần cảm biến luồng khí |
| MW21 | Mwenegoha et al., J. Navigation (2021) | Snippet | đặc tính sai số điều hướng theo mô hình |
| US125 | Patent US 12625507, dead reckoning theo độ nghiêng | Snippet | lưu gió trước khi mất GNSS |
| QU19 | Qu, Wang, Wu, "Wind Estimation with UAVs Using Improved Adaptive Kalman Filter", CCDC 2019, doi:10.1109/CCDC.2019.8832809 | Toàn văn (2026-12-02, PDF từ user, `refs/pdf/`, không commit) | khối 2 không bị trùng: σ, L của Dryden đặt trước theo công thức kinh nghiệm; chỉ thích nghi R, Q (Sage–Husa) + cổng phân kỳ; cần GPS + pitot; xem `LIT_competitors.md` (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| TI26 | Tian, Song, Fu, Zhu, Zhang, "Local Three-Dimensional Wind Estimation for Fixed-Wing UAVs via a Physics-Informed GRU with Measurement-Noise-Adaptive Kalman Smoothing", Drones 10 (2026) 712, doi:10.3390/drones10090712 | Đọc | gần với khối 2; cánh bằng, cần GPS + pitot (**đã loại khỏi trích dẫn 2026-12-06: MDPI**, `excluded.bib`) |
| UKF26 | UKF ước lượng gió thử với Dryden, arXiv:2604.00343, arXiv:2604.20290 | Snippet | gần với khối 2 |
| GP25 | UKF ước lượng gió với mô hình lực cản GP cho quadcopter (2025) | Snippet (chưa có định danh) | gần với khối 2 |

## E. An toàn, conformal và luật quay về

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| VGS05 | Vovk, Gammerman, Shafer, *Algorithmic Learning in a Random World*, Springer 2005 | Nhắc tên | conformal theo nhóm (Mondrian), hiệu chỉnh (+1)/(n+1) (`G4b_criteria.md`, `CS2_criteria.md`) |
| AB23 | Angelopoulos, Bates (2023), conformal prediction | Nhắc tên | hiệu chỉnh split-conformal |
| FP25 | Khảo sát conformal cho khoảng sai số định vị GNSS (RAIM), Frontiers in Physics 2025 | Snippet (chưa có định danh) | gần với khối an toàn |
| ION26 | Conformal prediction cho nhận thức trên không, tóm tắt ION GNSS+ 2026 | Snippet | gần với khối an toàn |
| MITRE | MITRE, protection level và thời gian coasting GPS/INS ("lee_analysis") | Snippet | luật quay về |
| ICUAS15 | Time-to-Caution trong integrity của UAS, ICUAS 2015 | Snippet | luật quay về |
| UMN | Univ. of Minnesota, dead reckoning bằng air data đưa UAV nhỏ về nhà | Snippet | luật quay về |

## F. Log bay thật và bộ dữ liệu

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| PX4FR | PX4 Flight Review, log công khai (https://review.px4.io; https://docs.px4.io/main/en/dev_log/flight_log_analysis_statistical) | Đọc (đã tải và phân tích) | rung thật RV1b/RV1c/RV2, log bay P5 |
| PYU | pyulog (đọc log ULog của PX4) | Đọc | `experiments/rv1/*.py`, `experiments/p1/px4_survey.py` |
| INS | INSANE dataset, Brommer et al., IJRR 43(8) (2024), arXiv:2210.09114 (https://sst.aau.at/cns/datasets/insane-dataset/) | Đọc (mô tả) | ứng viên log thật (`analysis/staged/P1.md`) |
| SC23 | Scheiber et al., arXiv:2310.10597 | Đọc (phần dùng INSANE) | cách chọn đoạn ngoài trời (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| VID | VID dataset, Zhang et al., arXiv:2103.11152 (GitHub ZJU-FAST-Lab/VID-Dataset) | Đọc (mô tả) | ứng viên log thật |

## G. Nhắc tên trong kế hoạch gốc, thiếu thông tin

| Mã | Tài liệu | Trạng thái | Ghi chú |
|---|---|---|---|
| YO19 | Yoon, Wan, Kim, Hovakimyan, Sha, Voulgaris, "Towards Resilient UAV: Escape Time in GPS Denied Environment with Sensor Drift", IFAC-PapersOnLine (2019), doi:10.1016/j.ifacol.2019.11.280, arXiv 1906.05348 | Toàn văn (arXiv v1, 2026-12-30) | thời gian an toàn sau khi mất GPS tính từ hiệp phương sai của bộ lọc; chỉ mô phỏng 2D, 10 quỹ đạo, không gió, không lực cản, không lệch cảm biến; `analysis/staged/env/LIT_claim.md` |
| CE25 | Cellini et al. (2025) | Nhắc tên | `PLAN.md`: cần camera và cảm biến luồng khí |
| WU26 | Wu et al., Ocean Engineering (2026) | Nhắc tên | `PLAN.md`: RTS ~0,03 ms mỗi bước |
| BL26 | BLENDS (2026) | Nhắc tên | `PLAN.md`: sửa quá khứ khi có phép đo ngoài |

## Còn thiếu cho bài báo

Đây mới là những gì repo đã dùng. Bài báo còn cần các mảng sau, và mỗi bài phải được tìm, kiểm DOI và đọc trước khi trích:
- ước lượng trạng thái quadrotor nhờ lực cản rotor (đọc toàn văn LE14, SV19, MU16, CT14);
- đo gió bằng drone đa cánh;
- Kalman thích nghi: các bài gốc và các biến thể VB gần đây;
- định vị khi mất GNSS bằng học máy;
- quan sát được của hệ phi tuyến;
- giới hạn an toàn: protection level, conformal prediction, failsafe và luật quay về.

## H. Thêm sau khi tra tài liệu cho E2 (2026-11-29; `analysis/staged/env/LIT_E2.md`; đã kiểm bằng `verify_citations.py`)

| Mã | Tài liệu | Trạng thái | Dùng cho |
|---|---|---|---|
| GO09 | Christopher L. Goodall, "Improving usability of low cost INS/GPS navigation systems using intelligent techniques", PhD thesis, Univ. Calgary, UCGE 20276, 2009, doi:10.11575/PRISM/2690 | Đọc một phần (agent phụ) | công trình gần nhất: chỉnh Q trực tuyến từ mất tín hiệu giả (ô tô, không có gió); ranh giới cái mới của E2 |
| GO07 | C. Goodall, N. El-Sheimy, "Intelligent Tuning of a Kalman Filter Using Low-Cost MEMS Inertial Sensors", ISPRS (MMT) | Đọc | như trên (`LIT_goodall.md`) |
| GO08 | Goodall, El-Sheimy, Syed, "On-line Tuning of an Extended Kalman Filter for INS/GPS Navigation Applications", ION GNSS 2008 | Tóm tắt | như trên |
| RLAKF | Gao et al., "RL-AKF…", Remote Sensing 12(11):1704 (2020), doi:10.3390/rs12111704 | Tóm tắt | Q học trực tuyến bằng DDPG (xe mặt đất) (**đã loại khỏi trích dẫn 2026-12-06: MDPI**, `excluded.bib`) |
| OD06 | Odelson, Rajamani, Rawlings, Automatica 42(2):303–308 (2006), doi:10.1016/j.automatica.2005.09.006 | Đọc toàn văn 2026-12-13 (bản báo cáo kỹ thuật TWMCC 2003-04, `refs/pdf/`; chưa đối chiếu bản đăng Automatica) | nhận dạng hiệp phương sai nhiễu trắng Q, R của bộ lọc tuyến tính bất biến (ALS, tự hiệp phương sai của L-innovation, lag 0..N−1; trang 4); không nhận dạng luật gió |
| DU08 | Duník, Šimandl, IFAC PV 41(2):3689–3694 (2008), doi:10.3182/20080706-5-KR-1001.00623 | Đọc toàn văn 2026-12-13 | nhận dạng Q, R trắng ngoại tuyến từ sai số dự báo nhiều bước khi biết điều kiện đầu p(x0) (tóm tắt tr. 3689, mục 3.1 tr. 3690); không nhận dạng luật gió |
| DU17 | Duník, Straka, Šimandl, "On Autocovariance Least-Squares Method…", IEEE TAC 62(2):967–972 (2017), doi:10.1109/TAC.2016.2571899 | Nhắc tên | như trên |
| MU16 | Mueller, Crocoll, Trommer, ION ITM 2016, pp. 689–696, doi:10.33012/2016.13466 | Tóm tắt | điều hướng có mô hình + ước lượng gió (drone 4 cánh) |
| ES08 | El-Sheimy, Hou, Niu, IEEE TIM 57(1):140–149 (2008), doi:10.1109/TIM.2007.908635 | Đọc toàn văn 2026-12-13 | phép khớp kiểu Allan variance (σ²(T) cụm trung bình, công thức (6), tr. 141; E2 tương tự) |
| AL26 | Allam, Agustinah, Nugraha, ISITIA 2026, pp. 660–665, doi:10.1109/ISITIA71267.2026.11642326 | Tóm tắt | IMM-UKF theo chế độ nhiễu loạn (cánh cố định) (**đã loại khỏi trích dẫn 2026-12-06**, `excluded.bib`) |
| LI23 | Lindemann, Cleaveland, Shim, Pappas, IEEE RA-L 8(8):5116–5123 (2023), doi:10.1109/LRA.2023.3292071 (Crossref 2026-12-13) | Đọc toàn văn 2026-12-13 (bản arXiv 2210.10254v2, `refs/pdf/`; chưa đối chiếu bản đăng) | vùng an toàn bằng conformal (bản đồ an toàn) |
| AB23 | Angelopoulos, Bates, FnT ML 16(4):494–591 (2023), doi:10.1561/2200000101 | Đọc toàn văn 2026-12-13 (bản arXiv 2107.07511v6, 7/12/2022, tựa "A Gentle Introduction to Conformal Prediction and Distribution-Free Uncertainty Quantification"; chưa đối chiếu bản FnT) | hướng dẫn conformal: lượng tử ⌈(n+1)(1−α)⌉/n (tr. 4), hiệu chỉnh theo lớp (mục 4.2, tr. 17–18) |
| RH25 | Rhudy, Longenberger, "Identifying Stochastic Wind Speed Model Parameters Using Autocovariance", AIAA AVIATION 2025, doi:10.2514/6.2025-3099 | Tóm tắt (OpenAlex, 2026-12-04) | gần E2 nhất ở bước nhận dạng: tham số AR1 của gió từ tự hiệp phương sai, offline, gió đo bằng trạm; ranh giới cái mới (`LIT_E2.md` mục 3) |
| RH17 | Rhudy, Gross, Gu, "Determination of Stochastic Wind Speed Model Parameters Using Allan Deviation Approach", AIAA MST 2017, doi:10.2514/6.2017-4153 | Nhắc tên (không có tóm tắt) | như trên, bằng Allan deviation |
| RH19 | Rhudy, Gross, Gu, "Stochastic Wind Modeling and Estimation for Unmanned Aircraft Systems", AIAA AVIATION 2019, doi:10.2514/6.2019-3111 | Nhắc tên | chọn mô hình gió RW / GM trong KF |
| KO19 | Ko, Choi, Song, Youn, "Three-Dimensional Dynamic-Model-Aided Navigation of Multirotor Unmanned Aerial Vehicles", IEEE Access 7:170715–170732 (2019), doi:10.1109/ACCESS.2019.2955756 | Tóm tắt | điều hướng có mô hình 3D cho drone nhiều cánh khi mất GNSS (port 3D) |
| GA21 | Gao, Wang, Xiang, Wang, "Flight Data-Based Wind Disturbance and Air Data Estimation", Atmosphere 12(4):470 (2021), doi:10.3390/atmos12040470 | Tóm tắt | gió nền tương quan mũ + von Karman, lọc tiến–lùi sau chuyến bay (cánh cố định) |
| TAY12 | B. R. Taylor, "A Full-Envelope Air Data Calibration and Three-Dimensional Wind Estimation Method Using Global Output-Error Optimization and Flight-Test Techniques", NASA Dryden (NTRS 20120016235) | Toàn văn (2026-12-02, pdftotext) | giả định gió không đổi khi hiệu chuẩn: "the steady-state component of wind is constant throughout the maneuver" (tóm tắt; nhắc lại ở phần phương pháp và kết luận); bài toán đồng thời tham số + gió, có thiết kế "a two-minute maneuver ... to excite the aircraft ... and de-correlate"; dùng cho stage CF (V6/V7) |
| HAT22 | G. Hattenberger, M. Bronz, J.-P. Condomines, "Evaluation of drag coefficient for a quadrotor model", IMAV 2022 (imav.2022.4) | Toàn văn (2026-12-02, pdftotext) | quadrotor: "The wind speed is supposed to be constant or slowly varying" (mục mô hình, phương trình 3); kết luận: "the validity of assumption of constant wind during the complete procedure" là điểm yếu chính với dữ liệu bay thật; dùng cho stage CF |


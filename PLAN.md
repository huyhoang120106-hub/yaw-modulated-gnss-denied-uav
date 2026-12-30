> **Superseded on 2026-11-28 by `analysis/PLAN_v5.md` (the user: "bỏ hết plan đi, viết lại plan mới"). Kept as history only; it governs nothing.**

# Kế hoạch & Pipeline nghiên cứu ERR: Quadrotor mất GNSS và camera trong gió giật

Oct 13, 2026 · @Huyhoang

## Tóm tắt và định vị

Bài báo đề xuất khung **ERR (Excite – Retrodict – Return)**. Khi quadrotor mất cả GNSS lẫn camera và bay trong gió giật, khung này làm ba việc: quay yaw qua lại để tách bias gia tốc kế; truy ngược sửa đoạn đã trôi ngay trong lúc bay, không cần GNSS quay lại; rồi đưa UAV về quỹ đạo với một giới hạn sai số thật tính trước được.

Khoảng trống đã xác nhận qua rà soát:

- Chen & Bai (IEEE TAES 2026) cần GPS, và khi hover thì không tách được bias.

- van Breugel (CDC 2021) và Cellini et al. (2025) cần camera và cảm biến luồng khí.

- RTS cổ điển, Wu et al. (Ocean Eng. 2026) và BLENDS (2026) chỉ sửa được quá khứ khi có phép đo bên ngoài quay lại.

Tạp chí mục tiêu: IEEE TAES; dự phòng Aerospace Science and Technology, ISA Transactions.

> *Existing estimators separate IMU bias from wind only with a ground-velocity reference, and existing smoothers correct past states only after external measurements return. We show that deliberate alternating yaw excitation generates the information needed to separate body-frame accelerometer bias from rotor-drag-sensed airspeed during a GNSS and vision outage, enabling online retrodiction of the drift accumulated since signal loss, a return-to-track maneuver, and an analytical bound on the true tracking error.*

## Bài toán và phạm vi

Quadrotor bay theo quỹ đạo ngoài trời. Tại thời điểm t_loss, nó mất GNSS (bị gây nhiễu hoặc bị che), đồng thời camera không dùng được (ban đêm, khói, bay trên mặt nước). Mất tín hiệu kéo dài 30–180 s.

**Cảm biến còn lại:** IMU MEMS 6 trục, từ kế, baro, tốc độ động cơ hoặc lệnh lực đẩy (để dùng mô hình lực cản và lực đẩy). Trước t_loss có ít nhất 60 s bay có GNSS để khởi tạo bias và ước lượng gió ban đầu.

**Gió:** gió trung bình biến đổi chậm, cộng gió giật Dryden 3 trục (MIL-F-8785C, độ cao thấp).

**Ràng buộc vật lý phải nói rõ trong bài:** với IMU và lực cản, quay yaw tách được bias khỏi *vận tốc so với không khí*, nhưng gió tuyệt đối vẫn không quan sát được. Gió tuyệt đối được neo vào ước lượng có trước t_loss. Vì vậy:

- Phần trôi do bias → **sửa được** bằng truy ngược.

- Phần trôi do gió lệch so với ước lượng trước t_loss → **chỉ giới hạn được**.

**Giả định:**

- Mô hình lực cản và lực đẩy đã hiệu chuẩn trước, nhưng có sai số ±10–20% để kiểm tra độ bền.

- Từ kế cho hướng với sai số bị chặn.

- Quadrotor đối xứng, không mang tải treo, bay ở độ cao gần không đổi.

**Ngoài phạm vi:** bay thử thật, phát hiện giả mạo GNSS, gió dọc, bay cơ động mạnh, ước lượng hướng khi không có từ kế.

## Giả thuyết và đóng góp

Bài có bốn đóng góp. Cả bốn đều phụ thuộc vào giả thuyết H1, nên H1 phải được kiểm chứng trước tiên.

| \#      | Giả thuyết                                                                                                                                               | Đóng góp                                                                                                                      | Cách chứng minh                                                    | Khác với                                                                 |
|---------|----------------------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------|--------------------------------------------------------------------------|
| H1 → C1 | Khi giữ yaw cố định, bias gia tốc kế bị lẫn với vận tốc so với không khí và gió giật. Khi quay yaw qua lại, bias quan sát được; gió tuyệt đối vẫn không. | Định lý quan sát, kèm điều kiện: trung bình ma trận quay trên một chu kỳ quét bằng 0, và góc quay ròng bằng 0.                | Ma trận quan sát symbolic (Lie, hạng), Gramian chu kỳ              | Chen & Bai: không tách được khi hover. van Breugel: mô hình chỉ đo góc.  |
| H2 → C2 | Chỉ cần quay khi độ bất định của bias còn lớn. Quay một chiều thì hỏng vì sai số hệ số tỉ lệ của gyro.                                                   | Luật quay yaw xen kẽ, kích hoạt theo sự kiện: thiết kế biên độ Ψ và tốc độ ω; quay khi tr(P_ba) vượt ngưỡng.                  | Bổ đề về sai số hệ số tỉ lệ, biểu đồ thiết kế từ Monte Carlo       | INS quay (bàn xoay), Hausman/Preiss (có GPS)                             |
| H3 → C3 | Khi bias đã tách được, thông tin mới đủ để sửa ngược đoạn đã bay từ t_loss, không cần phép đo bên ngoài nào.                                             | Truy ngược online (RTS trên \[t_loss, t_now\]) kích hoạt khi bias hội tụ, rồi lập lại đường về quỹ đạo.                       | So với "oracle" RTS có GNSS ở cuối; Monte Carlo                    | RTS cổ điển, Wu et al. 2026, BLENDS 2026 (đều cần tín hiệu quay lại)     |
| H4 → C4 | Sai số thật bị chặn theo thời gian. Cận này phụ thuộc mức độ dễ đoán của gió.                                                                            | Cận TSE(t) = NSE + FTE, trước và sau truy ngược, theo chỉ số dễ đoán (σ_u, τ_u = L_u/V). Suy ra thời gian bay an toàn T_safe. | Lyapunov/ISS cho vòng kín; kiểm tra tỉ lệ bao phủ bằng Monte Carlo | Gallo & Barrientos (cánh bằng, chỉ Monte Carlo), Yoon/Wan (không có gió) |

Bộ điều khiển bám quỹ đạo dùng loại tiêu chuẩn (SE(3) geometric hoặc PID phân tầng). Nó không phải đóng góp của bài.

## Mô hình hệ thống cần cài đặt

Mô phỏng "thật" (truth) dùng mô hình 6-DoF phi tuyến. Bộ ước lượng dùng mô hình **cố ý lệch** so với truth (hệ số lực cản, tham số Dryden) để tránh lỗi "inverse crime". Quy ước hệ trục NED; R là ma trận quay từ hệ thân sang hệ đất.

**Động lực học và lực cản cánh quạt:**

\dot p = v,\quad \dot v = g e_3 - \frac{T}{m} R e_3 + \frac{1}{m} R\\ f_d(v_r),\quad \dot R = R\\S(\omega)

v_r = R^\top (v - w),\qquad f_d(v_r) = -D_1 v_r - D_2 \lVert v_r \rVert v_r,\qquad T = k_T \textstyle\sum_i \Omega_i^2

**Gió** = gió trung bình biến đổi chậm + gió giật Dryden 3 trục. Với trục dọc (các trục còn lại theo chuẩn MIL-F-8785C; cần chọn một phiên bản chuẩn và ghi rõ trong bài):

w = \bar w + w_g,\qquad H_u(s) = \sigma_u \sqrt{\frac{2 L_u}{\pi V}}\\\frac{1}{1 + \frac{L_u}{V} s},\qquad V = \max(\lVert v_r \rVert, V\_{\min})

Nếu không đặt sàn V_min thì bộ lọc Dryden chia cho 0 khi hover.

**Cảm biến:**

\tilde a = -\frac{T}{m} e_3 + \frac{1}{m} f_d(v_r) + b_a + n_a,\qquad \tilde\omega = (I + S_g)\\\omega + b_g + n_g

\dot b_a = n\_{ba},\quad \dot b_g = n\_{bg},\quad \tilde m = R^\top B + \delta_m + n_m,\quad \tilde h = h + n_h

- Gia tốc kế đo lực đẩy cộng lực cản trong hệ thân, cộng bias. Đây chính là nơi bias và gió bị lẫn vào nhau.

- S_g là sai số hệ số tỉ lệ của gyro, bắt buộc phải có để kiểm chứng lý do phải quay qua lại.

- δ_m là nhiễu từ kế bị chặn, dùng cho phân tích độ nhạy.

**GNSS và kịch bản mất tín hiệu:** trước t_loss, GNSS đo vị trí ở 5 Hz với sai số Gauss–Markov bậc một cộng nhiễu trắng. Sau t_loss thì tắt hẳn. Tốc độ động cơ Ω_i coi là biết, nhưng hệ số k_T có sai số ±5%.

## Kiến trúc thuật toán

<img src="docs/plan-media/media/image1.png" style="width:6in;height:5.36607in" alt="kiến trúc ERR · 8 khối, 3 đóng góp C2–C4 đọc hiệp phương sai của EKF" />

kiến trúc ERR · 8 khối, 3 đóng góp C2–C4 đọc hiệp phương sai của EKF

Bộ ước lượng chạy liên tục. Ba khối C2–C4 đọc hiệp phương sai của nó để quyết định khi nào quay yaw, khi nào truy ngược, và UAV còn bay an toàn bao lâu.

Trình tự một lần mất tín hiệu:

1.  **t \< t_loss:** có GNSS, EKF hội tụ bias và ước lượng gió ban đầu.

2.  **t_loss:** mất GNSS. EKF chạy bằng IMU cộng mô hình lực cản; bộ đệm bắt đầu lưu Φ, P⁻, ΔX.

3.  **Excite:** khi √tr(P_ba) vượt γ_on, UAV quay yaw qua lại ±Ψ trong lúc vẫn bám quỹ đạo.

4.  **Retrodict:** khi √tr(P_ba) xuống dưới γ_off, chạy RTS ngược trên \[t_loss, t_now\] và sửa trạng thái hiện tại.

5.  **Return:** nối lại quỹ đạo bằng min-jerk. C4 cập nhật T_safe; nếu cận sắp vượt hành lang thì quay về hoặc hạ cánh.

Chi phí tính toán của truy ngược thấp: Wu et al. (Ocean Eng. 2026) đo được khoảng 0,03 ms cho mỗi bước RTS.

## Lộ trình theo pha và cổng go/no-go

<img src="docs/plan-media/media/image2.png" style="width:6in;height:4.24107in" alt="lộ trình 10 pha · 4 cổng go/no-go · 22 tuần" />

lộ trình 10 pha · 4 cổng go/no-go · 22 tuần

Tổng thời gian khoảng 22 tuần. Không pha nào bắt đầu khi pha trước chưa PASS. Các ngưỡng đánh dấu "đề xuất" có thể chỉnh khi chốt với anh hướng dẫn, nhưng phải chốt trước khi chạy, không sửa sau khi đã thấy kết quả.

1.  **P0 Khởi tạo (tuần 0–1).** Tạo repo, cây thư mục, params_default.m, khung tests/ và checks/, CLAUDE.md. PASS: check_phase0 chạy không lỗi.

2.  **P1 Phân tích quan sát (tuần 1–3).** Dựng ma trận quan sát symbolic O = \[H0; H1; H2\] cho ba trường hợp: (a) có GPS, yaw cố định; (b) không GPS, yaw cố định; (c) không GPS, có quay yaw. Tính null space và Gramian thực nghiệm trên một chu kỳ quét.

    - **Gate 1 PASS:** (a) thiếu hạng, tái tạo đúng kết quả Chen & Bai. (c) b_a nằm ngoài null space. Null space còn lại chỉ gồm hướng và gió cùng lệch một hằng số (gió tuyệt đối), đúng như dự đoán.

    - FAIL → dừng, xử lý theo rủi ro R1.

3.  **P2 Nguyên mẫu 2D (tuần 3–4).** Mô hình ngang tuyến tính hóa, gió giật dạng Ornstein–Uhlenbeck, bias và sai số nghiêng, sai số hệ số tỉ lệ gyro. So sánh yaw cố định, quay một chiều, quay qua lại; 200 lần Monte Carlo. Mục đích phụ: tái lập kết quả nháp trước đây (giảm trôi khoảng 2,5 lần).

    - **Gate 2 PASS:** quay qua lại giảm TSE từ 1,5 lần trở lên so với yaw cố định, tại 60 s. Quay một chiều với S_g = 0,5% kém hơn quay qua lại. NEES nằm trong dải.

4.  **P3 Môi trường 6-DoF (tuần 4–7).** Mô hình truth, Dryden 3 trục, cảm biến, kịch bản mất GNSS, bộ điều khiển SE(3), ba loại quỹ đạo. PASS (đề xuất): hover cân bằng đúng; phổ công suất của gió Dryden khớp lý thuyết trong ±10%; khi có GNSS, lỗi bám quỹ đạo dưới 0,3 m RMS.

5.  **P4 Bộ ước lượng và baseline (tuần 7–10).** ES-EKF có gió trung bình và trạng thái Dryden; các baseline B0–B3; kiểm tra NEES và NIS.

    - **Gate 3 PASS:** khi có GNSS, NEES nằm trong dải χ² 95% ít nhất 90% thời gian. Sau t_loss với yaw cố định, tái tạo được hiện tượng trôi (TSE trong gió giật lớn rõ so với không khí tĩnh).

6.  **P5 Luật quay yaw, C2 (tuần 10–12).** Tham số hóa quét qua lại; chọn ngưỡng kích hoạt; vẽ biểu đồ thiết kế theo Ψ và ω; độ nhạy theo S_g. PASS (đề xuất): tìm được vùng (Ψ, ω) cho TSE thấp nhất; FTE tăng thêm khi đang quay dưới 0,2 m.

7.  **P6 Truy ngược và quay về, C3 (tuần 12–15).** Bộ đệm, điều kiện kích hoạt, RTS ngược, sửa trạng thái, nối lại quỹ đạo min-jerk; so với oracle B7.

    - **Gate 4 PASS (đề xuất):** ERR giảm TSE từ 1,5 lần trở lên so với B2 và B3 trong S1, S2. Truy ngược giảm NSE từ 30% trở lên so với B5. Lúc sửa không làm FTE vượt ngưỡng.

8.  **P7 Lý thuyết (tuần 4–17, song song).** Định lý C1 (điều kiện quan sát: trung bình R(ψ) bằng 0, góc ròng bằng 0); bổ đề về sai số hệ số tỉ lệ; định lý C4 (cận TSE theo σ_u, τ_u và thời gian); ISS cho vòng kín. PASS: cận bao phủ từ 95% số lần chạy Monte Carlo trở lên.

9.  **P8 Thí nghiệm (tuần 15–18).** S1–S4 × 3 quỹ đạo × mọi baseline; phân tích độ nhạy; tùy chọn kiểm chứng trên INSANE. Đầu ra: mọi bảng và hình của bài, sinh từ results/.

10. **P9 Viết bài (tuần 18–22).** Theo cấu trúc IEEE TAES; nộp vào tuần 22.

## Baseline, chỉ số và kịch bản thí nghiệm

Mọi so sánh đều dùng **sai số thật**, không dùng sai số ước lượng. Truth, nhiễu và gió giữ cùng seed giữa các phương pháp, và chạy ít nhất 200 lần Monte Carlo cho mỗi cấu hình.

**Baseline và ablation:**

| Mã      | Phương pháp                                                  | Vai trò                      |
|---------|--------------------------------------------------------------|------------------------------|
| B0      | INS thuần, không dùng lực cản                                | Sàn dưới                     |
| B1      | EKF dựa lực cản, giả định không khí tĩnh                     | Kiểu model-aided cổ điển     |
| B2      | ES-EKF có gió random-walk và bias, yaw cố định               | Kiểu Parrot / Mueller 2016   |
| B3      | IEKF của Chen & Bai, bỏ cập nhật GPS sau t_loss, yaw cố định | Bài gần nhất                 |
| B4      | Bộ ước lượng đề xuất + quay yaw một chiều                    | Chứng minh phải quay qua lại |
| B5      | ERR không truy ngược (chỉ quay yaw)                          | Ablation C3                  |
| B6      | ERR quay yaw liên tục, không theo sự kiện                    | Ablation C2                  |
| B7      | Oracle: RTS có GNSS ở cuối đoạn mất tín hiệu                 | Cận tham chiếu               |
| **ERR** | **Đầy đủ C1–C4**                                             | **Phương pháp đề xuất**      |

**Chỉ số:**

| Chỉ số                                                               | Đơn vị        | Ghi chú                              |
|----------------------------------------------------------------------|---------------|--------------------------------------|
| TSE, NSE, FTE (RMS và cuối) tại 30 / 60 / 120 / 180 s sau t_loss     | m             | TSE = NSE + FTE                      |
| Tỉ lệ sửa của truy ngược: NSE trước / sau                            | %             | Chỉ số chính của C3                  |
| Tính nhất quán NEES                                                  | —             | Nằm trong dải χ² 95%                 |
| Tỉ lệ bao phủ của cận: sai số thật ≤ cận                             | % số lần chạy | Mục tiêu ≥ 95%                       |
| Thời gian bay an toàn T_safe                                         | s             | Thời điểm cận vượt bề rộng hành lang |
| Sai số và thời gian hội tụ của bias                                  | m/s², s       |                                      |
| Chi phí: năng lượng thêm, FTE khi đang quay, thời gian tính mỗi bước | %, m, ms      |                                      |

**Kịch bản:**

| Mã  | Mô tả                                            | Gió                                        | Mất tín hiệu |
|-----|--------------------------------------------------|--------------------------------------------|--------------|
| S1  | Bay trên biển ban đêm                            | Trung bình 6 m/s, giật vừa (σ_u ≈ 1,5 m/s) | 120 s        |
| S2  | Vùng bị gây nhiễu, địa hình trống                | Trung bình 4 m/s, giật nhẹ                 | 180 s        |
| S3  | Gió đổi hướng và cường độ trong lúc mất tín hiệu | Khó đoán                                   | 120 s        |
| S4  | Gần công trình: từ kế nhiễu, gió giật mạnh       | σ_u ≈ 3 m/s                                | 60 s         |

Mỗi kịch bản chạy với ba quỹ đạo: giữ điểm, đường thẳng, hình số 8. S3 được thiết kế để cho thấy truy ngược thất bại ở đâu, đúng với phạm vi anh đã đặt.

**Phân tích độ nhạy:** σ_u 0,5–3 m/s; τ_u; cấp IMU; sai số mô hình lực cản ±20%; sai số hệ số tỉ lệ gyro 0,1–1%; nhiễu từ kế 0–5°; thời gian mất tín hiệu 30–300 s; biên độ quét Ψ từ ±45° đến ±180°; tốc độ quét ω 10–90°/s.

**Tùy chọn:** kiểm chứng phụ trên bộ dữ liệu thật INSANE (quadrotor Pixhawk4) cho phần ước lượng bias khi có thay đổi hướng tự nhiên.

## Tham số mặc định

Đây là giá trị **khởi đầu**, dựa trên mức điển hình của quadrotor nhỏ và MEMS phổ thông (ghi theo hiểu biết chung, chưa đối chiếu nguồn). Phase 3 phải hiệu chỉnh lại theo datasheet hoặc Allan variance của một IMU cụ thể và ghi nguồn vào bài. Tất cả nằm trong một file params_default.m.

| Nhóm         | Tham số                          | Mặc định                                 | Dải quét             |
|--------------|----------------------------------|------------------------------------------|----------------------|
| UAV          | Khối lượng m                     | 1,5 kg                                   | —                    |
| UAV          | Quán tính J                      | diag(0,015; 0,015; 0,03) kg·m²           | —                    |
| Lực cản      | D₁ tuyến tính (ngang)            | 0,6 N·s/m (D₁/m ≈ 0,4 1/s)               | sai số mô hình ±20%  |
| Lực cản      | D₂ bậc hai                       | 0,05 N·s²/m²                             | 0–0,1                |
| Gió          | Gió trung bình                   | 5 m/s                                    | 0–8 m/s              |
| Gió          | Dryden σ_u                       | 1,5 m/s                                  | 0,5–3 m/s            |
| Gió          | Độ cao bay h                     | 20 m (L_u tính theo công thức chuẩn)     | 10–50 m              |
| Gió          | Sàn vận tốc V_min                | 2 m/s                                    | —                    |
| IMU          | Tần số                           | 200 Hz                                   | —                    |
| IMU          | Bias gia tốc kế còn sót lại (1σ) | 0,05 m/s²                                | 0,01–0,1             |
| IMU          | Random walk của bias gia tốc kế  | 0,003 m/s²/√s                            | ×0,1 – ×10           |
| IMU          | Nhiễu gyro                       | 0,01 °/s/√Hz                             | —                    |
| IMU          | Hệ số tỉ lệ gyro S_g             | 0,5%                                     | 0,1–1%               |
| Từ kế        | Nhiễu hướng / nhiễu từ           | 0,5° / 0°                                | 0–5°                 |
| Baro         | Nhiễu                            | 0,3 m @ 20 Hz                            | —                    |
| GNSS         | Trước t_loss                     | 1,5 m ngang, Gauss–Markov τ = 60 s, 5 Hz | —                    |
| Mất tín hiệu | Thời gian                        | 120 s                                    | 30–300 s             |
| Quay yaw     | Biên độ Ψ / tốc độ ω             | ±180° / 30 °/s                           | ±45–180° / 10–90 °/s |
| Quay yaw     | Ngưỡng bật / tắt theo √tr(P_ba)  | Chốt ở Phase 5                           | —                    |
| Mô phỏng     | Bước truth / bước bộ lọc         | 1 ms / 5 ms                              | —                    |
| Mô phỏng     | Số lần Monte Carlo               | 200                                      | 100–500              |

Tham khảo thực nghiệm: Chen & Bai đo được hệ số lực cản tuyến tính D = diag(2,74; 1,44; 2,67) cho UAV SK8 nặng 7,9 kg. Con số này dùng để kiểm tra độ lớn khi quy đổi theo khối lượng.

## Cấu trúc repo và quy tắc cho Claude Code

Code lõi viết bằng **hàm MATLAB thuần** để chạy Monte Carlo nhanh và vector hóa được. Simulink chỉ dùng để demo hoặc trực quan hóa, nếu cần. Repo: yaw-modulated-gnss-denied-uav (private).

yaw-modulated-gnss-denied-uav/  
├── CLAUDE.md quy tắc cho Claude Code (rút từ mục này)  
├── PLAN.md bản xuất Markdown của tài liệu này  
├── config/ params_default.m, scenarios/S1..S4  
├── model/ 6-DoF, lực đẩy, lực cản  
├── wind/ gió trung bình + Dryden 3 trục  
├── sensors/ IMU (bias, hệ số tỉ lệ), từ kế, baro, GNSS + mất tín hiệu  
├── control/ bám quỹ đạo SE(3), sinh quỹ đạo, nối lại min-jerk  
├── estimator/ ES-EKF đề xuất, baseline B0–B3  
├── excitation/ luật quay yaw xen kẽ, kích hoạt theo sự kiện  
├── retrodiction/ bộ đệm Φ, P, ΔX; RTS online; quay về  
├── bound/ cận TSE, T_safe  
├── analysis/ kiểm tra quan sát symbolic, Gramian  
├── experiments/ script Monte Carlo theo kịch bản  
├── checks/ check_phase0.m … check_phase8.m → PASS/FAIL  
├── tests/ matlab.unittest cho từng module  
├── figures/ script vẽ hình từ results/  
├── results/ file .mat kết quả (không đưa lên git)  
└── paper/ LaTeX

**Quy tắc bắt buộc (đưa vào CLAUDE.md):**

1.  **Phiên bản:** MATLAB R2022b, có Symbolic Math Toolbox. Không dùng hàm ra đời sau R2022b. Không phụ thuộc Aerospace Blockset: tự viết bộ lọc Dryden. Không dùng toolbox khác nếu chưa được duyệt.

2.  **Quy ước:** đơn vị SI; hệ trục NED; quaternion Hamilton, phần vô hướng đứng đầu \[w x y z\]; R quay từ hệ thân sang NED; góc tính bằng radian bên trong code.

3.  **Tham số:** truyền bằng struct p. Không dùng biến global. Không viết cứng con số trong hàm.

4.  **Ngẫu nhiên:** mỗi lần chạy dùng RandStream với seed riêng, và seed được lưu vào kết quả. Các phương pháp so sánh dùng chung seed.

5.  **Tách biệt truth và bộ ước lượng:** bộ ước lượng không bao giờ đọc truth. Truth chỉ dùng để tính sai số khi ghi log.

6.  **Kiểm thử:** module nào cũng có unit test. Pha nào cũng có checks/check_phaseN.m in ra PASS/FAIL theo ngưỡng số cụ thể. Không tự ý sửa ngưỡng.

7.  **Kết quả:** lưu dạng struct gồm t, x_true, x_hat, P_diag, events, params, seed. Trong events ghi t_loss, các thời điểm kích hoạt quay yaw, thời điểm truy ngược.

8.  **Hình vẽ:** chỉ sinh từ file trong results/, để ai cũng tái tạo được.

9.  **Git:** commit sau mỗi check PASS, gắn tag phaseN-pass. Không commit thư mục results/.

10. **Khi gặp mâu thuẫn với PLAN.md:** dừng lại và hỏi, không tự thay đổi phương pháp.

## Rủi ro và phương án dự phòng

Rủi ro lớn nhất là R1. Nó được kiểm tra ngay ở Gate 1, sau khoảng hai tuần, trước khi bỏ công sức vào mô phỏng đầy đủ.

| \#  | Rủi ro                                             | Dấu hiệu sớm                           | Xử lý / dự phòng                                                                                                                                  |
|-----|----------------------------------------------------|----------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------|
| R1  | Quay yaw không tách được bias trong mô hình đầy đủ | Gate 1: hạng vẫn thiếu khi đã quay yaw | Thu nhỏ bài: có GPS và đang hover, quay yaw khôi phục khả năng quan sát (đúng chỗ Chen & Bai bỏ ngỏ). Hoặc chuyển trọng tâm sang cận sai số thật. |
| R2  | Lợi ích nhỏ trong 6-DoF (trôi giảm dưới 1,5 lần)   | Gate 2 hoặc Gate 4                     | Chỉnh lại Ψ, ω và cách kích hoạt. Nếu vẫn thấp, đóng khung bài là phân tích giới hạn cộng cận sai số.                                             |
| R3  | Sai số hướng (yaw) lấn át mọi thứ                  | NSE tăng theo δ_m của từ kế            | Giữ giả định có từ kế; phân tích độ nhạy theo δ_m; nêu rõ là giới hạn.                                                                            |
| R4  | Truy ngược làm tệ hơn khi gió đổi                  | Kịch bản S3                            | Chỉ sửa phần do bias; có điều kiện kích hoạt theo chỉ số dễ đoán; báo cáo trung thực vùng thất bại.                                               |
| R5  | Ước lượng "nhảy" khi sửa, làm bộ điều khiển giật   | FTE tăng vọt lúc truy ngược            | Nối lại quỹ đạo bằng min-jerk; giới hạn tốc độ sửa.                                                                                               |
| R6  | Reviewer cho là "ghép ý cũ"                        | —                                      | Câu định vị, bảng so sánh, định lý C1 và C4 làm trụ cột.                                                                                          |
| R7  | Bị chê "chỉ mô phỏng"                              | —                                      | Tham số cảm biến theo Allan variance, Dryden đúng chuẩn, mô hình truth cố ý lệch, kiểm chứng phụ trên INSANE, công bố code.                       |
| R8  | Có bài mới công bố trùng trong lúc làm             | Theo dõi arXiv mỗi tháng               | Điều chỉnh phạm vi: kịch bản, cảm biến, hoặc phần lý thuyết.                                                                                      |
| R9  | Trễ tiến độ                                        | Pha kéo dài quá 150% kế hoạch          | C1, C3, C4 là lõi. C2 (kích hoạt theo sự kiện) có thể để sang bài sau.                                                                            |

## Bàn giao sang Claude Code

Mỗi phiên Claude Code chỉ làm một pha. Pha kết thúc khi check_phaseN.m in PASS và bạn đã xem số liệu.

1.  Xuất tài liệu này sang Markdown, lưu thành PLAN.md ở gốc repo.

2.  Tạo CLAUDE.md từ mục "Cấu trúc repo và quy tắc cho Claude Code" (cây thư mục cộng 10 quy tắc).

3.  Mở Claude Code trong thư mục repo, dán prompt khởi động bên dưới.

4.  Sau mỗi pha: chạy check, đọc số liệu, commit và gắn tag phaseN-pass, rồi mới giao pha tiếp theo.

5.  Nếu một gate không đạt: dừng lại, đối chiếu bảng rủi ro, và báo anh hướng dẫn trước khi đổi hướng.

**Prompt khởi động (Phase 0 và Phase 1):**

Đọc PLAN.md và CLAUDE.md trước. Chỉ làm Phase 0 và Phase 1, không viết code cho các pha sau.  
  
Phase 0: tạo cây thư mục theo PLAN.md, config/params_default.m với các giá trị  
trong bảng tham số, khung tests/ (matlab.unittest), checks/check_phase0.m,  
.gitignore (bỏ qua results/). check_phase0 PASS khi mọi thư mục tồn tại và  
params_default chạy không lỗi.  
  
Phase 1 (trong analysis/): dựng ma trận quan sát symbolic O = \[H0; H1; H2\]  
(đạo hàm Lie bậc 0, 1, 2 của phép đo) theo cách của Chen & Bai, IEEE TAES 2026,  
mục III.C, cho mô hình trong PLAN.md (state gồm p, v, q, b_a, b_g, w). Để tránh  
trùng hợp số học, thay các biến bằng số nguyên tố khác nhau (cách của  
van Breugel, CDC 2021). Tính hạng tại điểm hover cho 3 trường hợp:  
(a) có đo vị trí GPS, tốc độ yaw = 0  
(b) không GPS, tốc độ yaw = 0  
(c) không GPS, tốc độ yaw khác 0  
Với mỗi trường hợp: in hạng, cơ sở của không gian không quan sát được  
(null space), và diễn giải bằng lời state nào bị lẫn với state nào.  
Bổ sung: Gramian quan sát thực nghiệm trên một chu kỳ quét yaw ±180° so với  
yaw cố định.  
  
check_phase1 PASS khi: (a) hạng thiếu (tái tạo đúng kết quả của Chen & Bai), và  
(c) b_a nằm ngoài không gian không quan sát được. Nếu (c) không đạt, báo  
cáo FAIL kèm null space, không tự sửa mô hình để cho PASS.

## Các điểm cần chốt với anh hướng dẫn

Nên chốt trước khi bắt đầu Phase 3. Phase 0–2 có thể chạy ngay vì không phụ thuộc các quyết định này.

- [ ] Có chấp nhận giả định dùng từ kế để biết hướng không?

- [x] Đóng góp nằm ở bộ ước lượng, luật quay yaw, truy ngược và cận sai số; bộ điều khiển bám quỹ đạo dùng loại tiêu chuẩn. Anh có đồng ý không?

- [x] Giữ C2 (quay yaw theo sự kiện) trong bài này, hay để sang bài sau?

- [ ] Tạp chí đầu tiên: IEEE TAES?

- [x] Chuẩn gió: MIL-F-8785C hay MIL-HDBK-1797?

- [x] Có cần kiểm chứng phụ trên dữ liệu thật INSANE không?

- [ ] Mốc thời gian nộp bài mong muốn?

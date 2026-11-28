> **Superseded on 2026-11-28 by `analysis/PLAN_v5.md` (the user: "bỏ hết plan đi, viết lại plan mới"). Kept as history only; it governs nothing.**

# Kế hoạch nghiên cứu v3: thời gian bay an toàn của UAV mất GNSS trong gió

Ngày: 2026-11-01 · Tác giả: Huyhoang

> Kế hoạch này thay thế PLAN.md (13/10) về hướng đi. Nó được soạn và duyệt ngoài repo (trao đổi với Claude chat + thầy hướng dẫn), dựa trên kết quả WP-N, escape v1, Stage 0–5.

**Câu hỏi của bài:** UAV đang bay thì mất GNSS (không biết trước lúc nào, không biết vùng mất rộng bao nhiêu), trong gió. Nó còn bay an toàn được bao lâu, và làm gì để bay được xa hơn? Bài trả lời bằng ba lớp gắn chặt với nhau: lý thuyết (giới hạn), phương pháp (quy trình bay), và kiểm chứng trên dữ liệu thật (gió đo thật + log bay thật).

## 1. Đóng góp

Một công thức toán riêng lẻ không đủ mới. Bài chỉ đủ mạnh khi giới hạn lý thuyết, phương pháp và dữ liệu thật cùng chứng minh một câu chuyện.

| Lớp | Nội dung | Cái mới | Bằng chứng |
| --- | --- | --- | --- |
| Lý thuyết (A) | Giới hạn thời gian bay an toàn sau khi mất GNSS, theo cấp IMU và cường độ gió; gồm phần ghép drag, nghiêng, bias và hướng không quan sát được | Chưa thấy ai làm (đã kiểm 21 bài trích dẫn Yoon 2019) | Toán + Monte Carlo + log bay thật |
| Phương pháp (C) | Mất GNSS → tính escape time → quay về vùng có GNSS → quay yaw ước lượng gió/bias → bay vào lại (+ NN theo mức gió nếu còn dư địa) | Cách ghép và đánh giá; chứng minh đạt gần giới hạn (A) | Mô phỏng với gió đo thật |
| Ứng dụng | Bản đồ chế độ: với mỗi mức gió, IMU rẻ nhất đạt yêu cầu là loại nào | Câu trả lời thiết kế cụ thể, IMU thật theo datasheet | Lý thuyết + mô phỏng + log thật |
| Kiểm chứng thật | Cắt GNSS trên log bay thật, so độ trôi thật với escape time dự đoán và với giới hạn (A) | Nâng bài từ "chỉ mô phỏng" lên "có dữ liệu thật" | Log PX4 công khai + dataset có RTK |
| Phát hiện phụ | χ² cần nhân hệ số k; EKF quá tự tin theo hướng nghiêng/bias không quan sát được; NN kiểu cũ thất bại và (A) giải thích vì sao | Phụ | Đã có số liệu |

**Câu chốt (mục tiêu):** quy trình (C) đạt khoảng X% giới hạn (A), đúng cả trong mô phỏng lẫn trên log bay thật.

**Đã đóng:** NN hiệu chỉnh điều khiển (WP-N), conformal escape time (B: dev cho M1/M2 ≤ 0,98 × M0b), FEJ (trùng E0-std ở 200 Hz), quay yaw định kỳ, DOB, dự đoán gió giật.

## 2. Dữ liệu

| Nguồn | Loại | Cho gì | Dùng để | Trạng thái |
| --- | --- | --- | --- | --- |
| MoTUS (EPFL), https://zenodo.org/records/1033386 | Gió đo, 20 Hz, đô thị | Gió nhẹ 2–2,7 m/s | Mức gió nhẹ; calibration + test | Đang dùng |
| WFIP2 (A2e, Columbia Basin), Wind Data Hub, https://a2e.energy.gov: `met.z21` (sonic 3/10/21 m), dự phòng `met.z19` (3/10/17 m) | Gió đo, siêu âm 20 Hz, gần mặt đất | Gió vừa và mạnh | Mức gió vừa/mạnh, phổ nhiễu loạn cho (A) | CC-BY 4.0; user tải tay (mức b0 để phân loại ngày, mức 00 cho chuỗi 20 Hz) |
| PX4 Flight Review, https://docs.px4.io/main/en/dev_log/flight_log_analysis_statistical | Log bay thật, nhiều loại UAV | IMU, GNSS, baro, từ kế, lệnh động cơ | Kiểm chứng escape time + (A) | Công khai, CC-BY, có download_logs.py, đọc bằng pyulog |
| VID dataset, https://arxiv.org/pdf/2103.11152 | Log multirotor có RTK | IMU 400 Hz, lệnh điều khiển, RTK ngoài trời | Kiểm chứng chính xác hơn | Cần kiểm tra |
| INSANE dataset, https://arxiv.org/pdf/2310.10597 | Log UAV ngoài trời | Nhiều cảm biến, 2 GNSS, RTK (một số chuyến) | Kiểm chứng bổ sung | Cần kiểm tra |
| Log bay của lab (nếu có) | Log bay thật | Biết rõ UAV, bay thêm được | Tốt nhất | Hỏi thầy |

- Log không đo gió nhưng không cần: vị trí GNSS/RTK trong log là đáp án để chấm escape time.
- Dùng sonic 21 m (hoặc 17 m với `met.z19`) của WFIP2: không quy đổi độ cao. NREL M5 không còn (NREL đổi tên NLR, kho M5 bị gỡ); thay bằng WFIP2 ngày 2026-11-01, xem `analysis/decisions.md`.
- Mỗi nguồn gió/log chia calibration/dev và test **trước khi** chạy, không dùng lẫn.

## 3. Lộ trình tổng thể

1. **P0. Chốt hướng, dọn dẹp** (không bay). Cổng: thầy đồng ý hướng.
2. **P1. Thu thập dữ liệu** (gió + log bay, khảo sát và tải). Cổng: ≥ 1 nguồn gió vừa/mạnh và ≥ 1 nguồn log bay dùng được.
3. **P2. Test quy trình (C), mô phỏng 2D**, seed dev. Cổng: PASS(C); đo dư địa (oracle) để quyết định P3.
4. **P3. NN theo mức gió** (chỉ khi P2 cho dư địa lớn). Cổng: quay yaw + NN > quay yaw thuần.
5. **P4. Lý thuyết (A) + bản đồ IMU** (song song từ sau P1). Cổng: giới hạn không bị vi phạm; tìm được điểm gãy IMU.
6. **P5. Kiểm chứng trên log bay thật.** Cổng: escape time phủ đủ, (A) không bị vi phạm.
7. **P6. Test chính thức** (2D rồi 3D), seed + ngày gió chưa dùng, N = 200.
8. **P7. Viết bài.**

Nếu P2 FAIL và oracle cũng cho dư địa nhỏ: bỏ (C); bài còn (A) + bản đồ IMU + kiểm chứng log thật, mục tiêu Q2.

**Stage 5b cũ (bản quay yaw trước t_loss) bị hủy**, thay bằng P2.

## 4. Chi tiết từng giai đoạn (prompt cho Claude Code)

### P0. Chốt hướng, dọn dẹp (không bay)

```
Stage P0 (no flights).
1) analysis/PLAN_v3.md is provided by the user: commit it unchanged, use it as the plan.
2) analysis/decisions.md: (B)-conformal closed (dev: M1/M2 <= 0.98 x M0b), its test NOT run;
   FEJ = E0-std at 200 Hz; WP-N NN negative; old Stage 5b cancelled (6/150 S0 flights moved
   to results/superseded/). Keep criterion_escape_v2.md frozen as record.
3) Update CLAUDE.md: direction (A)+(C)+real-data validation; E0-std 87b4e69 frozen;
   platform SK8 + Pixhawk 4; seed + data policy from PLAN_v3.md section 5.
4) Remind user to push tag e0-std from local machine. STOP.
```

### P1. Thu thập dữ liệu (không bay)

```
Stage P1 (no flights, survey + conversion only).
WIND:
1) Wind classes light/moderate/strong from the Beaufort scale (cite). Convert to 20 m flight
   altitude with a sourced profile law, or mark DESIGN.
2) Classify all MoTUS days by 10-min means.
3) NREL NWTC M5 20 Hz sonic data: if not reachable, write data/README_wind.md telling the user
   exactly which files/months/heights to download. Converter to the same format as MoTUS.
4) Split days per source into calibration / test by wind stats ONLY, commit the list before use.
FLIGHT LOGS:
5) PX4 Flight Review: use download_logs.py filters (multirotor, outdoor, GPS present) on a
   small sample (<= 200 logs). Report: IMU logging rate, GPS rate, flight length, segments of
   >= 60 s steady flight, airframe types. If unreachable, tell the user the exact command.
6) VID and INSANE datasets: number of outdoor flights with RTK, IMU rate, duration, license.
7) Recommend which log source(s) to use and why. Write analysis/staged/P1.md. STOP.
```

### P2. Test quy trình (C), mô phỏng 2D, seed dev

```
Stage P2: full mission (C), 2D, dev seeds 92101-92150. Commit criterion_c.md + scripts first.
Zone: start position and length UNKNOWN to UAV, length U[200,1500] m.
Wind: light = MoTUS calibration days; moderate = NREL M5 calibration days (or Dryden if P1 failed).
W in {20,50} m. On first loss: T_esc = chi2 x k (k from Stage 5 M0b). Turn back no later
than when remaining budget = return need (return leg is dead-reckoned too).
On re-entry the zone edge is known (learned from the first loss).
S0 continue blind; S1 return + GPS reconverge T_cal, no yaw; S2 return + yaw sweep ±180 deg
with GPS for T_cal; T_cal in {20,40} s.
Oracles at re-entry: O1 perfect wind, O2 perfect tilt+b_a, O3 perfect all.
Metrics: crossing success, corridor violations, total time, returns, d_max,
wind/tilt/b_a error at re-entry.
PASS(C) = S2 crossings > S1 (paired, 95% CI excludes 0) AND zero violations on "go".
Headroom: O3 vs S2 per wind class and W (paired gain + CI).
Write analysis/staged/P2.md. STOP.
```

### P3. NN theo mức gió (chỉ khi P2 cho dư địa lớn)

```
Stage P3a (design only): analysis/nn_design.md. Small NN (<= few thousand params), one per
class (light, moderate). Inputs: only onboard signals available after loss (IMU, E0-std state
+ covariance at re-entry, class from GPS-phase wind estimate). Output: correction of E0-std
wind/tilt/b_a at re-entry (NOT a control command). Training: that class's Dryden +
calibration days only. STOP.
Stage P3b: train, offline check, then closed loop on dev seeds (P2 mission).
PASS = S2+NN crossings and d_max > S2 (paired, 95% CI excludes 0), both classes. STOP.
```

### P4. Lý thuyết (A) + bản đồ IMU (song song)

```
Stage P4a (theory, no flights): analysis/bound_derivation.md. Lower bound on post-loss position
error covariance for drag-aided dead reckoning: wind-process optimal (Wiener) prediction error
+ IMU term + tilt/b_a unobservable-split term (depends on heading history before loss).
Closed form for first-order Dryden; numerical for measured spectra (MoTUS, NREL M5).
All assumptions stated; unit tests for formulas. STOP.
Stage P4b: validate on dev data: bound <= MC error of EKF and of oracle O3, every seed, every time.
Report efficiency = bound/actual for E0-std, S1, S2. STOP.
Stage P4c: IMU axis with real named parts, datasheet values only (ICM-20689; ADIS16470 or
ADIS16448 from Analog Devices datasheet; STIM300 marked hypothetical). Record bias instability,
ARW, VRW, turn-on bias, price, mass, power + source. Regime map: escape time vs IMU x wind class,
W in {20,50}. Report the knee: cheapest grade reaching a target escape time per class. STOP.
```

### P5. Kiểm chứng trên log bay thật

```
Stage P5a (pipeline, dev logs only): parse logs (pyulog / dataset tools). Select steady segments
>= 60 s after the cut. Identify drag coefficient per vehicle from its own GPS phase (method +
uncertainty documented). Adapt E0-std to the vehicle (IMU rates, noise from its own Allan data
or datasheet if the board is known). Split logs dev / test BEFORE running; freeze test list.
Stage P5b (dev logs): cut GNSS at random times; compute T_esc (chi2 x k), T_true from GNSS/RTK,
coverage; check bound (A) <= actual drift. Opportunistic (C) evidence: segments with heading
changes before the cut vs straight segments. STOP.
Stage P5c (test logs, frozen criterion): same metrics. Write analysis/real_logs.md. STOP.
```

### P6. Test chính thức: 2D rồi 3D

```
Stage P6a: write and freeze analysis/criterion_final_2d.md (A, C, NN if P3 passed).
Calibration seeds 94001-94200 on calibration days; test seeds 93201-93400 on frozen test days
(MoTUS 069bf6c + NREL test days). N=200. Estimate runtime, wait for user OK, then run.
Stage P6b: port E0-std + mission to 3D; light staged validation (Stages 1-4 equivalents);
then the P6a protocol on 3D with its own frozen criterion. STOP after each sub-stage.
```

### P7. Viết bài

Related work → định lý (A) → quy trình (C) → kết quả mô phỏng (gió đo thật) → kiểm chứng log bay thật → bản đồ IMU → phát hiện phụ (χ² × k, hướng không quan sát được) → đoạn ngắn về NN kiểu cũ thất bại.

## 5. Quy tắc làm việc

**Prompt chung, dán đầu mọi phiên:**

```
Plan v3 (analysis/PLAN_v3.md). Do ONLY the stage named below.
E0-std (87b4e69) frozen unless the stage says otherwise. Dev seeds 92101-92200 and dev logs
only, except P5c/P6. Commit criterion + scripts BEFORE any flight or evaluation.
Never loosen a threshold after seeing results. Report PASS/FAIL with numbers in
analysis/staged/<stage>.md, then STOP. If a check FAILs: cause hypotheses only, no fix, no proceed.
Data you cannot download (network policy): write exact instructions for the user, do not guess.
```

| Loại | Phạm vi | Khi nào dùng |
| --- | --- | --- |
| Seed dev | 92101–92200 | Mọi giai đoạn phát triển |
| Seed calibration | 94001–94200 | Calibrate trước test chính thức |
| Seed test | 93201–93400 | Chỉ P6 |
| Ngày gió test | MoTUS (commit 069bf6c) + ngày NREL chọn ở P1 | Chỉ P6 |
| Log bay test | Danh sách đóng băng ở P5a | Chỉ P5c |

Nguyên tắc: tiêu chí commit trước khi chạy; không nới ngưỡng sau khi xem kết quả; hướng nào FAIL thì ghi trung thực và đổi hướng, không sửa mãi.

## 6. Rủi ro và phương án

| Rủi ro | Dấu hiệu sớm | Phương án |
| --- | --- | --- |
| (C) không giúp vượt vùng | P2: S2 không hơn S1 | Oracle: dư địa nhỏ → bỏ (C); dư địa lớn → thiết kế lại thao tác quay yaw |
| (A) bị chê tầm thường | Định lý chỉ còn "tích phân sai số gió" | Giữ phần ghép drag–nghiêng–bias và hướng không quan sát được; chứng minh (C) đạt X% giới hạn |
| Không tải được NREL / log PX4 | P1 báo chặn mạng | User tải tay theo hướng dẫn; dùng VID/INSANE hoặc log lab |
| Log thật không khớp mô hình | P5b: độ phủ kém, drag nhận dạng không ổn | Báo cáo trung thực; dùng log có RTK và khung biết rõ; ablation |
| NN theo mức gió lại thất bại | P3b không PASS | Ghi kết quả âm, không làm tiếp |
| Thời gian chạy lớn | P6 ≈ 26 giờ trở lên mỗi lượt | Ước tính trước, chỉ chạy ô cần cho claim |
| Kết quả 3D khác 2D | P6b ngược chiều 2D | 3D là kết quả chính, 2D làm phân tích |

## 7. Điểm cần thầy quyết định

- [ ] Đồng ý hướng: (A) + (C) + kiểm chứng log bay thật.
- [ ] Lab có log bay thật hoặc có thể bay thêm vài chuyến theo kịch bản không?
- [ ] Đồng ý dùng NREL M5 cho gió vừa/mạnh; có nguồn gió đo gần độ cao bay (10–30 m) hơn không?
- [ ] NN theo mức gió: chỉ làm khi P2 cho thấy còn dư địa sau quay yaw?
- [ ] Tạp chí mục tiêu cụ thể.

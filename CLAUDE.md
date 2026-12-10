# yaw-modulated-gnss-denied-uav — ERR (Excite – Retrodict – Return)

Quadrotor mất GNSS và camera trong gió giật.

**Phiên chính là giám đốc của công ty agent (skill `giam-doc`, `.claude/agents/`, bảng việc
`analysis/COMPANY_BOARD.md`, nội quy `analysis/NOI_QUY.md`, sổ lỗi `analysis/SO_LOI.md`; user 2026-12-05).** **Bắt đầu mọi phiên bằng `analysis/PROJECT_MAP.md`** (bản đồ một trang: trạng thái các bước, số liệu chính, file
ở đâu, việc tiếp theo; skill `project-map`), rồi chỉ đọc những gì việc đang làm cần.

**Research kit** (`research-kit/`, cài vào repo này; skill `rk-*`):
- vòng mỗi bước theo `rk-research-workflow`;
- kiểm mọi con số và trích dẫn bằng `rk-verify` trước khi báo;
- tranh luận `rk-debate` trước khi chốt hướng và sau khi có kết quả;
- chỉ hỏi người dùng ở điểm quyết định (`rk-gates`);
- bài học ở `analysis/LESSONS.jsonl` (`rk-lessons`): đọc đầu mỗi bước, ghi mỗi lỗi.

File này thắng mọi skill khi mâu thuẫn.

**Kế hoạch hiện hành: `analysis/PLAN_v5.md` (2026-11-28, user: "bỏ hết plan đi, viết lại plan mới").**
Đọc nó trước mọi việc. Mọi kế hoạch cũ (`PLAN.md`, `PLAN_ERR.md`, `PLAN_v3.md`, `PLAN_ENV.md`,
`PLAN_v4.md`) chỉ còn là lịch sử, không điều khiển gì; các quy tắc bên dưới vẫn giữ. Quyết định đã
đóng: `analysis/decisions.md`.

- Hướng (PLAN_v5): drone biết bay được bao xa an toàn sau khi mất GNSS (bản đồ loại gió → bản đồ
  an toàn → điểm dừng / quay đầu), dựa trên một cơ chế — EKF tự nhận dạng quy luật đổi của gió
  ngay trong chuyến bay từ chính ước lượng gió của nó (E2; không dùng mất tín hiệu giả, đó là cách của
  Goodall 2009) — trên nhiệm vụ của thầy; gió đo thật cắt thành nhiều đoạn; kết quả chính
  thức từ 3D 6-DoF; mục 8 của PLAN_v5 ghi trước cần kết luận gì nếu không thắng.
- E0-std đóng băng ở 87b4e69 (tag `e0-std`), trừ khi giai đoạn nói khác. Bộ ước lượng
  mới để ở file riêng.
- Nền tảng: SK8 (Chen & Bai) + bộ cảm biến Pixhawk 4 (`config/sk8_px4_params.m`).
- Seed và dữ liệu (PLAN_v5 mục 6): dev = các khối 92xxx (mỗi khối ghi mục đích trước khi
  dùng); calibration 94001–94600 (dựng bản đồ); test 93201–93800 chỉ ở lần chạy chốt S8; đoạn gió test =
  các ngày "test" của `data/motus_days.csv`, `data/wfip2_days.csv`, `data/asit_days.csv`, chỉ
  ở S8. Mỗi nguồn gió/log chia calibration/dev và test (quy tắc R4) trước khi dùng.
- Mỗi phiên chỉ làm giai đoạn được nêu. Commit tiêu chí + script trước mọi chuyến bay
  hoặc đánh giá; không nới ngưỡng sau khi xem kết quả; báo PASS/FAIL kèm số trong
  `analysis/staged/<stage>.md` rồi DỪNG; check FAIL thì chỉ nêu giả thuyết nguyên nhân,
  không sửa, không làm tiếp. Dữ liệu không tải được (chính sách mạng): viết hướng dẫn
  chính xác cho user, không đoán.

## Cấu trúc repo

```
yaw-modulated-gnss-denied-uav/
├── CLAUDE.md      quy tắc cho Claude Code (file này)
├── PLAN.md        bản Markdown của kế hoạch (ảnh trong docs/plan-media/)
├── config/        params_default.m, scenarios/S1..S4
├── model/         6-DoF, lực đẩy, lực cản
├── wind/          gió trung bình + Dryden 3 trục
├── sensors/       IMU (bias, hệ số tỉ lệ), từ kế, baro, GNSS + mất tín hiệu
├── control/       bám quỹ đạo SE(3), sinh quỹ đạo, nối lại min-jerk
├── estimator/     ES-EKF đề xuất, baseline B0–B3
├── excitation/    luật quay yaw xen kẽ, kích hoạt theo sự kiện
├── retrodiction/  bộ đệm Φ, P, ΔX; RTS online; quay về
├── bound/         cận TSE, T_safe
├── analysis/      kiểm tra quan sát symbolic, Gramian
├── experiments/   script Monte Carlo theo kịch bản
├── checks/        check_phase0.m … check_phase8.m → PASS/FAIL
├── tests/         matlab.unittest cho từng module
├── figures/       script vẽ hình từ results/
├── results/       file .mat kết quả (không đưa lên git)
├── paper/         LaTeX
└── prototype/     bản nháp trước PLAN.md (ENU, không theo quy tắc dưới); chỉ để tham khảo
```

## Quy tắc bắt buộc (từ PLAN.md)

1. Phiên bản: MATLAB R2022b, có Symbolic Math Toolbox. Không dùng hàm ra đời
   sau R2022b. Không phụ thuộc Aerospace Blockset: tự viết bộ lọc Dryden. Không
   dùng toolbox khác nếu chưa được duyệt.
2. Quy ước: đơn vị SI; hệ trục NED; quaternion Hamilton, phần vô hướng đứng đầu
   `[w x y z]`; R quay từ hệ thân sang NED; góc tính bằng radian bên trong code.
3. Tham số: truyền bằng struct `p`. Không dùng biến global. Không viết cứng con
   số trong hàm.
4. Ngẫu nhiên: mỗi lần chạy dùng `RandStream` với seed riêng, và seed được lưu
   vào kết quả. Các phương pháp so sánh dùng chung seed.
5. Tách biệt truth và bộ ước lượng: bộ ước lượng không bao giờ đọc truth. Truth
   chỉ dùng để tính sai số khi ghi log.
6. Kiểm thử: module nào cũng có unit test. Pha nào cũng có
   `checks/check_phaseN.m` in ra PASS/FAIL theo ngưỡng số cụ thể. Không tự ý sửa
   ngưỡng.
7. Kết quả: lưu dạng struct gồm `t, x_true, x_hat, P_diag, events, params, seed`.
   Trong `events` ghi `t_loss`, các thời điểm kích hoạt quay yaw, thời điểm truy
   ngược.
8. Hình vẽ: chỉ sinh từ file trong `results/`, để ai cũng tái tạo được.
9. Git: commit sau mỗi check PASS, gắn tag `phaseN-pass`. Không commit thư mục
   `results/`.
10. Khi gặp mâu thuẫn với PLAN.md: dừng lại và hỏi, không tự thay đổi phương pháp.

## Bổ sung

- **No unsourced single-value assumption.** Every parameter is either sourced, estimated
  as a filter state with a broad prior, or a reported sensitivity range (user, 2026-10-26).
  In 3D parameter files the class is the tag: `SOURCE:`, `STATE:`, `RANGE:`; numerical or
  check settings are `NUMERIC:` or `CHECK:` (`checks/p3_param_classes.m`).

- Tham số: baseline chính là Chen & Bai, IEEE TAES 62 (2026) 528–537 (SK8).
  Giá trị nào bài đó có thì dùng bài đó; bảng tham số trong PLAN.md chỉ là giả
  định. IMU là ICM-20689, datasheet DS-000114 rev. 2.2 (Table 1–2). Mỗi giá trị
  trong `config/params_default.m` phải có `SOURCE: <nguồn>`, hoặc gắn
  `ASSUMPTION` (kèm lý do) hay `NO_SOURCE` (không có dữ liệu, là biến quét);
  `check_phase0` kiểm tra điều này (`checks/param_source_tags.m`). Danh sách
  tài liệu: `refs/README.md`.
- Quyết định của người dùng (2026-10-13), áp dụng cho các pha sau:
  - Lực cản: truth dùng bậc hai của CB, D2 = diag(0.36, 0.28, 0.35), D1 = 0;
    code giữ dạng tổng quát d0 + D1 v + D2 |v| v. Bộ ước lượng dùng D2 lệch
    ±15% so với truth (tránh inverse crime). Ca độ nhạy: fit tuyến tính của CB.
  - Không tuyên bố "kết quả giống khi lực cản đối xứng" nếu chưa có số liệu
    ghi lại; Phase 1 ghi kết quả cho cả x = y và x ≠ y.
  - J: ước lượng từ hình học khung (ASSUMPTION), thêm ca độ nhạy ±30%.
  - Bias IMU: không giả định bias còn sót. Bias truth rút mỗi lần chạy, đều
    trong dung sai ban đầu của datasheet; EKF tự ước lượng trong pha có GNSS.
    Quỹ đạo trước t_loss phải có cơ động (không chỉ hover). Bias còn sót tại
    t_loss là một ĐẦU RA được ghi log.
  - Hệ số tỉ lệ và cross-axis rút đều mỗi lần chạy; ma trận lệch trục bộ ước
    lượng không biết. Trôi bias theo nhiệt độ: hệ số datasheet × ΔT.
  - Monte Carlo: N = 50 khi phát triển; N = 200 cho mọi kết quả báo cáo và
    cổng kiểm tra có thống kê độ bao phủ.
- Mỗi phiên Claude Code chỉ làm một pha. Pha xong khi `check_phaseN` in PASS
  và người dùng đã xem số liệu; tag `phaseN-pass` chỉ gắn sau khi chạy trên MATLAB.
- Chạy từ gốc repo:
  `matlab -batch "addpath('checks'); check_phase0"`,
  `matlab -batch "addpath('checks'); check_phase1"`,
  `matlab -batch "addpath('checks'); check_phase2"` (Monte Carlo 200 lần, ghi
  `results/phase2_proto2d.mat`; `check_phase2(file)` chỉ đánh giá file có sẵn),
  `matlab -batch "addpath('checks'); add_project_paths; results = runtests('tests')"`.
  `-batch` thoát với mã lỗi khác 0 khi có lỗi; check FAIL cũng báo lỗi.
- **Nơi chạy (user, 2026-12-05):** mọi chuyến bay / Monte Carlo chạy trên GitHub Actions
  (`.github/workflows/sim.yml`, MATLAB R2022b; skill `gh-sim`), không chạy bằng Octave hay MATLAB trên máy.
  Lệnh `matlab -batch` ở trên vẫn đúng nhưng chạy qua workflow. 40 job cùng lúc (GitHub Pro, user 2026-12-09). Việc hằng ngày trước làm trên máy user thì làm trên Codespaces
  (`.devcontainer/`). Lượt chạy dừng thì tự chạy tiếp, phiên theo dõi
  đến hết; chạy xong luôn báo kết quả cho user (skill `gh-sim-report`).
- Tests viết dạng script-based (matlab.unittest qua `runtests`), không dùng hàm
  cục bộ, để cũng chạy được bằng `run` trong GNU Octave khi kiểm tra trên máy
  không có MATLAB. `analysis/` và `checks/` giữ tương thích Octave (gói symbolic).

# V5 (lượt dev kiểm E2 v5): E2 v5 có bay xa an toàn hơn PX4 tắt lực cản ở cùng mức an toàn, mà không thua E2 v3 ở tầm xa?

Viết 2026-12-21 bởi Phòng Nghiên cứu, **trước mọi chuyến bay V5**, commit cùng `experiments/ml/v5_eval.py`, `v5_segments.py`, `test_v5_eval.py`, `experiments/p2/v5_seeds.m`, `analysis/staged/env/V5_dev_segments.csv`, `checks/s5_check.m` (tag `v5`), `tests/test_p3n_v5check.m`, `.github/workflows/tests.yml`.
Phiếu: user 2026-12-21 "Bay lượt dev V5". Căn cứ: `CLAUDE.md`; `E2v5_design.md`, `L31d_diag.md`; `DG2_criteria.md`, `DG2_dev.md`; `S78_criteria.md`; `decisions.md` mục 2026-12-14 (hệ số chung mỗi flyer; main claim equal safety).
Nhãn: **ĐÃ KIỂM CHỨNG** = tính từ file/lệnh nêu tên; **GIẢ THUYẾT** = ước tính hoặc chưa kiểm (cách tính ghi kèm); **chưa có số** = không có.
Không chuyến bay, không `ci/sim_request.json`, không 93xxx / 94xxx, không đụng `S7_calib.json`, tiêu chí cũ, flyer cũ, evaluator cũ. Sai thì: chỉ giả thuyết, dừng, báo user. **Không bao giờ là kết quả của bài báo.**

## 1. Câu hỏi, giả thuyết, nghĩa của từng kết cục

**Q.** Với một hệ số dừng chung mỗi flyer, chỉnh ở mức lạc <= 5 % trên một nửa dữ liệu và chấm trên nửa kia (đảo lại), E2 v5 (`e2cm5`) có bay xa an toàn hơn PX4 tắt lực cản (`e0p_def`) ở hành lang W 20 (+-10 m), và ở W 50 (+-25 m) vừa hơn `e0p_def` vừa không thua E2 v3 (`e2cm3`)?

**Vì sao hỏi (ĐÃ KIỂM CHỨNG, nguồn):** S7 in-sample, E2 v3 và PX4 tắt lực cản hoà nhau ở W 20: S 67,7 m so 67,1 m (`L31_diag.md` mục 0); đuôi L20 của E2 v3 thấp hơn PX4: q2,5 64 so 80 m, sd(log L20) 0,53 so 0,23 (`L31_diag.md` mục 1). L31d: vận tốc đất của E2 v3 đi theo ước lượng gió (hệ số hồi quy 0,72 ở 10 s, `L31d_diag.md` mục 3-4). E2 v5 đổi phần dự báo sang strapdown, lực cản chỉ là phép đo (`E2v5_design.md` mục 0, 2). Ở dev DG2, E2 v3 một c: R = 1,227 [1,068; 1,375] ở W 20 so `e0p_def` (`DG2_dev.md`).

**Giả thuyết (GIẢ THUYẾT, mỗi giả thuyết có chỗ bị bác):**
- **H-nền.** Dự báo strapdown bỏ ràng buộc "vận tốc = gió ước lượng + vận tốc khí" nên đuôi L20 của `e2cm5` cao hơn của `e2cm3` và không thấp hơn của `e0p_def`. Bị bác nếu q2,5 của L20 `e2cm5` <= `e2cm3` (báo, không quyết) hoặc G1 FAIL.
- **H-luật.** Trên nền mới, luật gió tự nhận dạng vẫn đóng góp: `e2cm5 / e0cm5` > 1 ở W 20 và W 50 (cận dưới 90 % > 1). Đối thủ: trên nền strapdown vận tốc ít chịu gió nên luật chỉ còn điều chỉnh việc gán phần dư lực cản cho gió (`E2v5_design.md` mục 4): `e2cm5 / e0cm5` hoà (PAR), khi đó đóng góp của bài nằm ở chỗ khác. Báo, không quyết.
- **Đối chứng nền.** `e0cm5 / e0p_def` cho biết nền strapdown một mình (không luật) so với PX4. Nếu `e2cm5 / e0p_def` thắng mà `e0cm5 / e0p_def` cũng thắng bằng nhau, thì phần thắng là của nền (kiểu PX4 + các trạng thái gió / kd / S_a của E2), không phải luật.
- **Không nói nhân quả:** `e2cm5` so `e2cm3` khác ở **hai** chỗ: dạng dự báo và nhiễu gia tốc kế vào Q trên cả ba trục (`E2v5_design.md` mục 2, 6); không tách được hai chỗ đó trong lượt này.

| kết cục | nghĩa |
|---|---|
| PASS | cơ chế sạch và G1, G2, G3 đều đạt: được bàn bước phát triển tiếp (user quyết; đổi flyer chính thì S7 phải hiệu chỉnh lại, `S7_calib.json` đóng băng cho `e2cm3`). Không là kết quả |
| FAIL | cơ chế sạch, một cổng trượt (báo cổng nào): chỉ giả thuyết, không chỉnh trên các đoạn này, báo user |
| VOID | một kiểm cơ chế trượt (mục 8): không đọc tỉ số; sửa lỗi (có test) rồi bay lại; việc sửa được ghi công khai là sửa lỗi, không là chỉnh tham số |
| INCOMPLETE | thiếu cột hoặc chưa xác nhận test cách ly truth (`--tests-green`): không bao giờ PASS |

## 2. Flyer và chuyến bay

5 flyer (tên của `config/p3n_flyers.m`), thứ tự của yêu cầu chạy và của bảng chuyến bay:

| flyer | vai | khác gì |
|---|---|---|
| `e2cm5` | ours: E2 v5 | `e2cm3` + `fc.strap` (nền strapdown, E5X_STEP), luật nhận dạng VÀ áp dụng |
| `e0cm5` | ablation luật | như `e2cm5`, luật nhận dạng nhưng không áp dụng |
| `e2cm3` | E2 v3, nền cũ | tham chiếu "không thua ở tầm xa" |
| `e0p_def` | PX4, tắt lực cản (mặc định xuất xưởng, `EKF2_ABL_LIM` 0,8) | đối thủ của G1, G2a |
| `e0p` | PX4, bật lực cản | báo, không quyết |

139 đoạn x 5 flyer = **695 chuyến**, tag `v5`, tập `s3`, split `pair`. Không có `e0cm3`, `e2cm2`, IAE, VB (không cần cho câu hỏi; đã có ở DG2 / S7). Không sửa estimator sau commit này: **estimator đóng băng ở commit chạy** (ghi hash khi chạy); sửa sau khi thấy số = lượt mới trên dữ liệu mới.

## 3. Đoạn gió (cố định ngay bây giờ; file `V5_dev_segments.csv`: seed, source, day, class, fold, prior3d, smoke)

**Quy tắc.** MỌI đoạn của bank dev (`data/s3_segments.csv`, seed 92651-92800): bỏ **7** đoạn WQC từ chối (`data/s3_qc.csv`, qc_ok = 0: 92696 92699 92753 92759 92772 92775 92787) và **4** đoạn luật gió-bay-được H từ chối trong số đã qua QC (`experiments/wd/wind_fly.fly_check` trên `data/s3_wind.mat`; 92765 92774 92782 92792; như S6 / DG2). Còn **139**: nhẹ 48, vừa 50, mạnh 41; 84 ngày đo (ĐÃ KIỂM CHỨNG: `python3 -I experiments/ml/v5_segments.py`, test dựng lại danh sách từ dữ liệu và so với file). Khác DG2: **giữ** các đoạn đã bay 3D.

**Nói rõ những gì đã thấy (không giấu):**
- **Cả 139 đoạn đã từng bay 3D với flyer cũ:** 64 ở DG2 (`dg2_seeds.m`; e2cm3, PX4, đối thủ), 60 ở S6 / DG (`s6_seeds.m`; e2cm2 và flyer cũ), 15 ở S5 interim (`rn_pre_seeds.m`). Cột `prior3d`. 64 đoạn đã bay cả với `e2cm3` lẫn `e0p_def` và kết quả đã được đọc (`DG2_dev.md`); 75 đoạn còn lại (s6dg + rn_pre) đã bay với `e0p_def` và `e0p` nhưng chưa với `e2cm3` (flyer cũ e2cm2 / e2cm). Không đoạn nào là mới với PX4.
- E2 v5 được thiết kế từ chẩn đoán L31d trên **6 seed S7** (94571, 94323, 94401, 94527, 94022, 94509) chọn theo kết quả (đuôi của E2 v3; `L31d_diag.md` mục 0): các seed đó thuộc khối 94xxx, **không thuộc bank này**; lượt V5 không đọc 94xxx và không dùng hệ số của S7. Nhưng thiết kế biết kết quả S7 (E2 v3 hoà PX4): V5 kiểm giả thuyết "đuôi xấu là do kiến trúc" trên dữ liệu dev khác, nó **không phải kiểm hoàn toàn mù**.
- **Smoke Octave** (`E2v5_design.md` mục 9-10): 6 chuyến (e2cm5, e0cm5 x 3 seed 92663, 92713, 92765), mô tả n = 3, không rút tiêu chí. 92663 và 92713 nằm trong 139 đoạn (cột `smoke`); 92765 bị luật H loại. Không tham số nào được chỉnh theo smoke: **chưa kiểm** bằng git log trong lượt này; user / giám đốc xác nhận.
- Các đoạn dev được dùng chỉ để quyết "đáng đi tiếp không"; mọi tuyên bố nằm ở S7 / S8 (94001-94600; 93201-93800).
- Evaluator từ chối tập đoạn khác đúng 139 seed này, mọi seed của 93201-93800 và 94001-94600.

## 4. Hai nửa theo ngày (cross-fit; cố định ngay bây giờ)

Nguyên cả ngày đo, khoá `<source>|<day>`; nửa = số nguyên của SHA-256(`<source>|<day>|v5-fold`) mod 2. Salt đầu tiên của dãy `v5-fold`, `v5-fold-2`, ... thoả quy tắc cỡ (mỗi nửa chứa 0,8-1,2 của n/2 đoạn = 56-83): **salt đầu tiên đạt, không tìm kiếm** (ĐÃ KIỂM CHỨNG, `v5_segments.py`). Kết quả: nửa 0 gồm **65** đoạn / 37 ngày, nửa 1 gồm **74** đoạn / 47 ngày. Theo lớp (chỉ để báo): nhẹ 26 / 22, vừa 20 / 30, mạnh 19 / 22.
Mỗi flyer: hệ số c chọn trên một nửa, chấm trên nửa kia, rồi đảo lại; mỗi đoạn được chấm đúng một lần bởi hệ số chưa thấy ngày của nó. Test: đổi dữ liệu nửa 0 không đổi hệ số dùng để chấm nửa 0.

## 5. Luật quyết (đúng như viết)

Khoảng dừng an toàn S(c) = ds(c) x (1 - dg(c)) (`s78_eval.FlyerData`); chuyến lạc, hỏng hoặc không vào pha cuối: S = 0, **không vào pha cuối là lạc ở mọi c**. Lưới c = 0,1:0,1:4 (`p3n_export_params.m`). c của flyer ở W: trong các c có số lạc <= floor(0,05 n_chọn) trên nửa chọn (n_chọn 65 hoặc 74 thì <= 3), lấy c có S trung bình lớn nhất (hoà: c nhỏ); không c nào đạt thì c ít lạc nhất, gắn INFEASIBLE (`dg_eval.select_idx`). **Một hệ số chung mỗi flyer và mỗi W** (như quyết định 2026-12-14 "one global c per flyer and W"). R = tổng S của flyer thứ nhất / tổng S của flyer thứ hai trên 139 đoạn ghép cặp. Bootstrap theo ngày: 2000 lần lặp, seed 20261214, ngày của từng nửa lấy lại riêng với hoàn lại, **hệ số được chọn lại trong mỗi lần lặp**; cận dưới = percentile 5 (một phía 95 %, như DG / DG2 / S78).

PASS = mọi kiểm cơ chế (mục 8) VÀ
- **G1** (W 20): R(`e2cm5` / `e0p_def`) > 1,00 VÀ cận dưới > 1,00.
- **G2** (W 50), cả hai: **G2a** R(`e2cm5` / `e0p_def`) > 1,00 VÀ cận dưới > 1,00; **G2b** R(`e2cm5` / `e2cm3`) **>= 0,95** (ước lượng điểm; không thua bản 3 ở tầm xa quá 5 %).
- **G3** (W 20): số đoạn lạc của `e2cm5` gộp trên 139 đoạn đã chấm (không vào pha cuối tính là lạc) **<= 11 (luật `binom`, D1 mục 12)**; phiếu đề xuất ban đầu là <= floor(0,05 x 139) = 6 (cùng quy tắc "<= floor(0,05 n)" của G2 ở DG2, `DG2_criteria.md` mục 7). Quy tắc thay thế đã cài sẵn và đã test, **đã chọn làm luật G3 (D1, mục 12)**: `binom` = không bác bỏ lạc thật 5 % ở mức 5 % (cách GG của DG2), tức <= 11.

Lạc ở W 50 của mọi flyer được báo, không là cổng. Tỉ lệ vào pha cuối bị chặn bởi kiểm cơ chế M9 (mục 8), không bởi G3.
Các cổng hợp bằng giao (không hiệu chỉnh đa so sánh). Tỉ lệ lạc của đối chứng được in, gắn "unequal safety" khi lệch > 2 điểm phần trăm với `e2cm5`.

## 6. Phụ: báo, không quyết (cùng cross-fit, cùng bootstrap, khoảng 90 %)

- `e2cm5 / e0cm5` ở W 20 và W 50 (phần lợi do học luật; WIN / PAR / LOSE theo khoảng).
- `e2cm5 / e0p` (bật lực cản), `e2cm5 / e2cm3` ở W 20, `e0cm5 / e0p_def` (nền một mình), `e2cm3 / e0p_def`, ở W 20 và W 50.
- Theo lớp gió (nhãn chỉ để báo, không vào quy tắc): R và số lạc của `e2cm5 / e0p_def` và `e2cm5 / e0p`; **NEES60 trung vị theo lớp** cho từng flyer.
- Đuôi L20 (các chuyến đã vào pha cuối): trung vị, **q2,5**, **sd(log L20)** cho từng flyer, và riêng `e2cm5` so `e0p_def` (đúng đại lượng của `L31_diag.md` mục 1: S7 E2 v3 0,53 so 0,23 và q2,5 64 so 80 m; **chỉ để so, khác dữ liệu**).
- Leave-one-day-out của R; số đoạn `e2cm5` bay xa hơn `e0p_def`; tilt lớn nhất; mẫu null trao đổi được của G3.
- **Sai số vận tốc:** bảng chuyến bay chỉ có `v_first` (sai số vận tốc tại lần mất đầu tiên, trung vị mỗi flyer, in ra). Sai số vận tốc 10 / 20 s sau khi vào pha cuối **không có trong export**: **chưa có số** (smoke Octave đọc từ bóng ghi, không có ở lượt GitHub). Nếu cần: phiếu cho Kỹ thuật thêm cột (ngoài lượt này).

## 7. Dữ liệu và phiếu (đã làm trong lượt này / việc còn lại)

- `checks/s5_check.m` case `'v5'`: `v5_seeds()` (139), 5 flyer đúng thứ tự mục 2, tập `s3`; cột như `dg2` (v3_flag, v3_Tw, wh_n, wh_e) **cộng `strap_flag`** (cuối bảng chuyến bay: 1 nếu cấu hình flyer có `fc.strap`). Đây là cờ "đã dựng", không là bằng chứng "đã chạy": bằng chứng chạy là M8 (mục 8). Xuất `v5_flights.csv`, `v5_features.csv`.
- Cột bảng chuyến bay evaluator đòi: các cột `dg_eval.REQ_FLIGHT_COLS` + `v3_flag`, `v3_Tw`, `strap_flag`, `tilt_max`; export đòi `law_sig, law_T, law_q, nees60, L20, alt_err` + lưới ds / dg W 20 và W 50.
- Chạy: `ci/sim_request.json` chỉ khi user nêu tên lượt (bài học 2026-12-06). Đề nghị: mode `p3n`, tag `v5`, tập `s3`, 5 flyer, 139 seed (liệt kê), split `pair`, post `s5_check('v5')`, engine matlab, **nparts 39**, max_parallel 40 (D2 mục 11).
- Đánh giá: `python3 -I experiments/ml/v5_eval.py --flights v5_flights.csv --features v5_features.csv --segments analysis/staged/env/V5_dev_segments.csv --tests-green --out V5.txt` (thoát 0 PASS, 1 FAIL, 2 INCOMPLETE, 3 VOID). `--tests-green` chỉ khi workflow `tests` xanh trên commit chạy (số run ghi vào báo cáo).
- Báo cáo: `analysis/staged/env/V5.md`, rồi DỪNG.

## 8. Kiểm cơ chế (một kiểm trượt = VOID, không đọc tỉ số; ngưỡng cố định ngay bây giờ)

| mã | kiểm |
|---|---|
| M0 | đúng 695 dòng: 139 seed x 5 flyer, tag `v5`, không trùng |
| M1 | không chuyến hỏng (có file, đọc được, log hữu hạn); không có không-vào-pha-cuối loại "unknown"; số không-vào-pha-cuối mỗi flyer in ra |
| M2 | export có đúng một dòng cho mỗi chuyến đã vào pha cuối, mọi cột ds / dg W 20 và W 50 hữu hạn |
| M3 | test cách ly truth (C4a / C4b) xanh trên commit chạy (`--tests-green`) và mọi chuyến `mode = flyer`, `cfg.sim` rỗng |
| M4a | luật được áp dụng trên MỌI chuyến đã vào pha cuối của `e2cm5` và `e2cm3`: hữu hạn, dương, >= 1 lần áp, em = luật (sai số tương đối <= 1e-12), em dời khỏi giá trị dựng > 1e-6 |
| M4b | `e0cm5` nhận dạng luật, không bao giờ áp dụng (sigma được phép nằm ở cận 0, như `S78_criteria.md` mục 12: bài học từ S7); hai PX4 không mang luật |
| M5 | vận tốc GNSS được hợp nhất ở `e2cm5`, `e0cm5`, `e2cm3`; không ở hai PX4 |
| M6 | sự kiện đúng thứ tự, 4 vòng, sai số tại lần mất đầu tiên trung vị <= 3 m, alt_err <= 12,5 m, wall <= 3600 s (hằng của S5 / DG2) |
| M7 | nhánh v3 dựng và chạy: `v3_flag = 1` và `v3_Tw > 0` tại pha cuối ở `e2cm5`, `e0cm5`, `e2cm3`; không ở PX4 |
| **M8** | **nền strapdown dựng và có tác dụng:** `strap_flag = 1` trên mọi chuyến đọc được của `e2cm5`, `e0cm5`, bằng 0 ở ba flyer còn lại; và **không có seed nào** (cả hai cùng vào pha cuối) mà đường cong khoảng dừng ds20 + ds50 (80 số) của `e2cm5` trùng bit với của `e2cm3` (cùng seed, cùng cảm biến: trùng nghĩa là đường code cũ đã chạy) |
| **M9** | **nền mới bay hết nhiệm vụ:** số không-vào-pha-cuối của `e2cm5` và của `e0cm5`, mỗi flyer <= floor(0,05 x 139) = 6 |
| **M10** | **không lật:** góc nghiêng thật lớn nhất (`tilt_max`, rad) của mọi chuyến đọc được của `e2cm5`, `e0cm5` <= pi/2 (thiếu số = trượt). Ngưỡng là định nghĩa hình học của "lật" (trục z thân vượt phương ngang), không chỉnh theo dữ liệu; smoke Octave: 46,2-47,1 độ (0,81 rad) |
| M11 | cột luật của export bằng cột luật của bảng chuyến bay (tương đối <= 1e-5) trên mọi chuyến đã vào pha cuối của `e2cm5`, `e0cm5`, `e2cm3` |

Cột thiếu: INCOMPLETE. `dg` tăng theo c: dừng (VOID), không phải số. Không có kiểm "đặc trưng chế độ" của DG2 (M8 cũ: không dùng hệ số theo chế độ ở lượt này).

## 9. Lực mẫu (GIẢ THUYẾT, cách tính ghi kèm; mô phỏng ngoài code đánh giá, `scipy.stats.binom`, 2026-12-21)

- **G3 là gần như đồng xu ngay cả với flyer hoàn hảo.** Hệ số chọn với a = floor(0,05 n_chọn) lạc cho phép là thống kê thứ tự: chuyến mới lạc với xác suất (a + 1) / (n_chọn + 1) bất kể phân phối (trao đổi được, nhu cầu liên tục; bài học 2026-12-14). Với hai nửa 65 / 74: a = 3, p = 4/75 và 4/66 = 5,3 % và 6,1 %. Tích chập chính xác theo cỡ nửa thực: lạc trung bình **7,95** trên 139, bách phân vị 95 là 13, **P(lạc <= 6) = 0,312**; P(<= 11) = 0,898. (5 nửa đều 28,28,28,28,27: 7,43; P(<= 6) = 0,382; P(<= 11) = 0,930.) Không tính cụm theo ngày (lạc quan). DG2 cùng phép tính cho 64 đoạn: 0,476 với một c. Hệ quả (GIẢ THUYẾT: tích, các biến cố tương quan dương): **P(PASS) <= khoảng 0,31 x P(G1, G2)** cho một flyer hiệu chuẩn hoàn hảo trong mô hình trao đổi được; flyer thật có thể bảo thủ hơn (e2cm3 một c lạc 1 trên 64 ở DG2, `DG2_dev.md`; lưới c rời rạc là GIẢ THUYẾT cho lý do), nhưng đây là rủi ro lớn nhất của luật G3 như phiếu giao (D1 mục 11).
- **Phương sai của R.** DG: sd(log R) = (ln 1,225 - ln 0,811) / (2 x 1,645) = 0,125 với 60 đoạn (`DG_dev.md`). Cho 139 đoạn, 2 nửa, chọn lại hệ số trong mỗi lần lặp: GIẢ THUYẾT sd ~ 0,125 x sqrt(60/139) = 0,082 (tỉ lệ 1/sqrt n; dải làm việc 0,08-0,12). R thật để cận dưới vượt 1 với xác suất 50 % / 80 %: exp(1,645 s) / exp(2,487 s) = 1,14 / 1,22 (s = 0,082); 1,22 / 1,35 (s = 0,12).
- **Chỗ E2 đang đứng:** DG2 dev, e2cm3 một c / `e0p_def`: R = 1,227 W 20, 1,457 W 50 (điểm); S7 in-sample: hoà (67,7 so 67,1 m, L31 mục 0). R thật của `e2cm5` / `e0p_def`: **chưa có số** (smoke n = 3 không đủ). Không dự đoán PASS.
- Thời gian (GIẢ THUYẾT): DG2 đo 704 chuyến, 40 job, cả run 64 phút, job trung vị 40 phút, ~2,0 phút job mỗi chuyến (`S78_criteria.md` mục 2). 695 chuyến / 39 job = 17,8 chuyến mỗi job ~ 36 phút + ~4 phút dựng = ~40 phút, một đợt; cả run ước 1-1,2 giờ. **Thời gian bay của `e2cm5` trên MATLAB chưa đo** (smoke Octave 25-30 phút CPU mỗi chuyến, không so được). Dung lượng artifact ~ 0,42 MB mỗi chuyến x 695 = ~292 MB (DG2: 297,6 MB cho 704).

## 10. Ranh giới tính mới

Lượt này chỉ là kiểm phát triển; không tuyên bố tính mới. Nền strapdown + lực cản làm phép đo là cấu trúc của EKF2 của PX4 (`E2v5_design.md` mục 6: chung với `e0p`); phần của bài vẫn là luật gió tự nhận dạng trong chuyến bay (so với Goodall 2009: mất tín hiệu giả, xem `LIT_E2.md`). Ranh giới tìm kiếm của `LIT_E2.md` / `refs/README.md` **không được đọc lại trong lượt này**: chưa kiểm có công bố nào về nền strapdown + luật gió trực tuyến.

## 11. Điểm cần giám đốc quyết TRƯỚC khi commit (khuyến nghị đứng đầu)

- **D1. Luật G3.** Phiếu: `<= floor(0,05 x 139) = 6` (cài sẵn, mặc định). Hậu quả đã tính: một flyer hoàn hảo đạt 0,31 (mục 9). Phương án: (a) giữ 6 (đúng phiếu, coi G3 là cổng khắt khe, chấp nhận nhiều FAIL do vận may); (b) `binom` <= 11 (P(trượt | thật 5 %) = 4,7 %: không bác bỏ lạc thật 5 %), đổi một hằng `G3_RULE` rồi commit; (c) 5 nhóm ngày như DG2 (P đạt 0,38; đổi `K_FOLDS`, salt, `V5_dev_segments.csv`, `v5_segments.py`, test; tôi làm khi giám đốc chọn). **Khuyến nghị (b)** vì G3 là kiểm "đủ cẩn thận" chứ không phải cổng xếp hạng; nhưng nó nới ngưỡng so phiếu, nên cần quyết định tường minh TRƯỚC khi commit; sau commit không đổi.
- **D2. nparts 39, không 40.** `p3n_pairs` chia cặp theo bước nparts; 40 chia hết cho 5 flyer nên mỗi job chỉ bay MỘT loại flyer (8 job e2cm5 dồn chuyến chậm nhất); 39 cho mỗi job đủ cả 5 flyer (đã test). Cả hai <= 40 job.
- **D3. M9 / M10 là VOID, không FAIL.** Nền mới không bay hết nhiệm vụ (> 6 không-vào) hoặc lật là lỗi cơ chế, sửa rồi bay lại (kèm công khai). Nếu muốn coi là FAIL: đổi, nhưng quy tắc "sửa sau khi thấy số" thành quy tắc cho cả hai.
- **D4. G3 chấm ở W 20, lạc ở W 50 chỉ báo.** Giữ theo phiếu.
- **D5. Xác nhận smoke Octave không làm đổi tham số E2 v5** (mục 3), và ghi hash commit chạy là điểm đóng băng.

## 12. Phản biện (rk-debate, ba vai, ngắn)

- **Innovator:** lượt đầu tiên cho thấy một thay đổi kiến trúc (nền strapdown) được kiểm bằng hai nửa trên 139 đoạn với phần chọn lại hệ số nằm trong khoảng tin cậy; `e0cm5` tách nền khỏi luật.
- **Pragmatist:** 695 chuyến, ~1 giờ GitHub, evaluator vài giây (planted 2000 lần lặp 1,3 s); chỉ thêm một cột (`strap_flag`).
- **Contrarian:** (1) 139 đoạn đều đã bay 3D, 64 đã đọc kết quả E2 v3 / PX4; (2) thiết kế E2 v5 biết kết quả S7; (3) G3 gần đồng xu (mục 9) nên FAIL không nhất thiết là lỗi của flyer; (4) `e2cm5` vs `e2cm3` khác ở hai chỗ, không tách được; (5) M8 "có tác dụng" chỉ chứng minh đường code khác, không chứng minh đúng; (6) hai nửa chỉ có 37 + 47 ngày, ước lượng hệ số mỗi nửa nhiễu; (7) sai số vận tốc 10 / 20 s không có số; (8) lượt dev PASS không bảo đảm ở S7 (hệ số hiệu chỉnh trên 600 đoạn). Mỗi điểm đã nêu; không điểm nào sửa được trên bank này, chỉ giảm bằng S7 / S8.
- Chưa được hỗ trợ: mọi tuyên bố về khoảng cách, tỉ lệ dương giả của PASS, độ trải của R cho flyer mới, thời gian bay của `e2cm5`.

## 12. Quyết định D1–D5 (giám đốc, 2026-12-21, TRƯỚC commit và TRƯỚC mọi chuyến V5)
- D1: G3 dùng luật `binom` (<= 11 trên 139: không bác bỏ lạc thật 5 % ở mức 5 %, như luật GG của DG2), vì với `floor` (<= 6) một flyer hiệu chuẩn hoàn hảo chỉ đạt khoảng 0,31 (mục 9). `G3_RULE = 'binom'` trong `v5_eval.py`; test đổi theo. Ngưỡng G1, G2 không đổi.
- D2: nparts = 39 (mỗi job đủ 5 flyer). D3, D4: giữ như viết. D5: không commit nào đổi estimator/config sau dd2989c.
- Dòng smoke 92765 trong E2v5_design mục 10 không dùng (đoạn bị luật H loại).

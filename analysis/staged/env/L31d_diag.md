# L31d chẩn đoán (Engineering, 2026-12-21): vì sao 6 chuyến đuôi xấu của E2 sai nhanh hơn PX4 tắt lực cản (e0p_def)

CHỈ CHẨN ĐOÁN (user 2026-12-21: "Bay 18 chuyến chẩn đoán"). Không sửa estimator / mission / export / evaluator / tiêu chí / `S7_calib.json`; không bay GitHub thêm; không đụng 93xxx hay S8. Bản sao có công tắc của một hàm estimator (`analysis/diag_l31/shadow_d/e3x_step_v2.m`) chỉ nằm trên đường dẫn của script replay.
Nhãn: **ĐÃ KIỂM CHỨNG** = tính từ file nêu tên; **GIẢ THUYẾT** = chưa kiểm hoặc ước tính (ghi cách tính). Mọi số là IN-SAMPLE, 6 seed hiệu chuẩn (94571, 94323, 94401, 94527, 94022, 94509; chọn theo luật L31b mục 0: L20 e2cm3 thấp nhất và L20 e0p_def >= trung vị) nên **chọn theo kết quả**: đuôi của E2 và nửa trên của PX4.
Dữ liệu: 18 file MATLAB của run GitHub 50767125383 (commit c4fcdb5): `l31d_<flyer>_<seed>.mat` (r, rec, lg), thư mục phiên làm việc (không commit).

## 1. Trả lời ngắn

| # | kết luận | nhãn | mục |
|---|---|---|---|
| 1 | Tái tạo: E2 / e0cm3 trùng hoàn toàn bảng S7 (12/12 chuyến); e0p_def trùng gần (L20 lệch <= 0,072 m) nhưng **không giống từng bit** (frac_sat lệch tới 0,041) | ĐÃ KIỂM CHỨNG | 2 |
| 2 | Thời gian tới lúc sai số thật > 10 m: E2 12,5 s, e0cm3 10,9 s, e0p_def 30,6 s (trung vị 6 seed); tốc độ bay gần nhau (4,5 / 4,7 / 5,1 m/s) nên L20 khác nhau chủ yếu do thời gian, không do tốc độ | ĐÃ KIỂM CHỨNG | 3 |
| 3 | Sai số vận tốc ngang thật tại 10 / 20 s: E2 1,37 / 2,00 m/s; e0p_def 0,27 / 0,29 m/s (trung vị). PX4 giữ ~0,3 m/s tới ~25 s rồi tăng (1,0 tại 30 s, 4,4 tại 60 s) | ĐÃ KIỂM CHỨNG | 3 |
| 4 | Nguyên nhân gốc: **vận tốc ngang của E2 bị gắn vào ước lượng gió** (`estimator/e3x_dyn.m:22`: lực riêng ngang lấy từ mô hình lực cản của (v - gió ước lượng), không lấy từ gia tốc kế). Bơm gió thật vào bộ lọc (oracle, chỉ chẩn đoán) nâng L20 trung vị từ 59,7 lên 129,3 m (e0cm3: 58,5 lên 156,2 m) | ĐÃ KIỂM CHỨNG (oracle) | 4 |
| 5 | Giả thuyết của phiếu (lực cản kéo vận tốc đất sai, IMU-only sẽ không bị kéo): **không đứng như một sửa lỗi**. Tắt phép đo lực cản: L20 58,4 (không đổi); IMU-only: 64,3; tăng R_acc x2..x100: 58,4-59,1; không biến thể nào (không oracle) cho tăng đáng tin, và mọi biến thể IMU-only xấu hơn E2 gốc ở 45 s | ĐÃ KIỂM CHỨNG (replay vòng hở) | 5 |
| 6 | (c) e0cm3 xấu như e2cm3 vì cùng một nền: cùng `e3x_dyn` / `e3x_meas`; luật gió không đổi cách vận tốc gắn vào gió. Cùng kiểu: replay ins +5,5 m, oracle gió +97,7 m | ĐÃ KIỂM CHỨNG | 6 |
| 7 | Góc nghiêng và bias gia tốc ngang PX4 **không ước lượng tốt hơn** từng cái (nghiêng 0,73 độ so 0,81 độ; bias ngang 0,21 so 0,16 m/s^2). Hơn ở chỗ hai sai số **triệt tiêu nhau** trong gia tốc strapdown: 0,021 m/s^2 so 0,085 (E2) | ĐÃ KIỂM CHỨNG | 7 |
| 8 | Kết luận: **giới hạn kiến trúc + thông tin**, không có dòng sai sửa được. Không đề xuất E2 v4 trước S8. Ứng viên "cầu IMU ngắn" cho +14 m L20 (W 20) trên 6 chuyến nhưng -16 m L50 (W 50): GIẢ THUYẾT, không khuyến nghị | GIẢ THUYẾT | 8 |

Bài học áp dụng (LESSONS 2026-12-14): thành phần quyết định khoảng cách được kết luận bằng so cặp trên chính điểm cuối (L20 của cùng chuyến, có / không oracle), không bằng đại lượng trung gian.

## 2. Kiểm tái tạo (ĐÃ KIỂM CHỨNG; `diag_l31d_repro.m`, `py/l31d_repro.py`)

`P3N_EXPORT_EVAL` (không sửa, gọi chỉ-đọc, W 20 và 50, dref 'entry') trên env log của từng chuyến, so với `s7_flights.csv` / `s7_features.csv` (run 50616642830, commit 9a0be34; `git diff 9a0be34 c4fcdb5` trên estimator / experiments / control / sensors / model / wind / config chỉ đổi 3 file python).
- t_entry: lệch tối đa 2e-13 s (18/18). t_loss: lệch tối đa 0,0019 s (bảng S7 làm tròn tới lưới 0,005 s).
- e2cm3 và e0cm3 (12 chuyến): L20, L50, r95_0, nees60, frac_sat trùng tới 6 chữ số (lệch tối đa 0).
- e0p_def (6 chuyến): L20 lệch <= 0,072 m (0,05 %), L50 lệch <= 0,27 m trừ 94401 lệch 4,999 m (một mẫu 1 Hz), nees60 lệch <= 0,124, **frac_sat lệch tới 0,041** (94571: 0,0727 so 0,0322); r95_0 trùng. Nên e0p_def trùng gần, không bit. Nguyên nhân chưa biết (chưa kiểm: shadow ghi log trên cấu trúc e3p, hay chuyến e0p_def không tất định). Phiếu bảo dừng nếu không trùng: phần E2 (nội dung chính) trùng tuyệt đối nên tôi tiếp tục; độ lệch PX4 (<= 0,05 % L20) nhỏ hơn 2 bậc so với hiệu cần giải thích (60 m so 160 m). Giám đốc quyết có chấp nhận (mục 9, phiếu 2).
- `lg` của e0p_def đủ cho sai số, góc nghiêng, bias (truth + 24 trạng thái, 648-754 mẫu 1 Hz) nhưng **không có `rec`** (shadow chỉ ghi cho cấu trúc e3x): không replay được PX4. Kích thước 0,7 MB do không có dòng cảm biến.

## 3. So từng giây (`diag_l31d_series.m`, `py/l31d_tables.py`; sai số = ước lượng - truth; trung vị 6 seed)

| t sau vào pha cuối [s] | 1 | 3 | 5 | 10 | 15 | 20 | 25 | 30 | 40 | 60 |
|---|---|---|---|---|---|---|---|---|---|---|
| \|sai số vận tốc\| e2cm3 [m/s] | 0,13 | 0,39 | 0,65 | 1,37 | 1,78 | 2,00 | 1,58 | 1,07 | 2,45 | 1,58 |
| e0cm3 | 0,17 | 0,39 | 0,74 | 1,76 | 1,87 | 2,00 | 2,12 | 2,14 | 2,29 | 1,57 |
| e0p_def | 0,07 | 0,10 | 0,14 | 0,27 | 0,22 | 0,29 | 0,29 | 1,01 | 1,53 | 4,43 |
| \|sai số vị trí\| e2cm3 [m] | 1,3 | 1,3 | 2,1 | 7,2 | 13,2 | 17,7 | 20,8 | 18,6 | 38,0 | 57,5 |
| e0cm3 | 1,3 | 1,5 | 2,3 | 8,8 | 13,5 | 17,6 | 22,2 | 26,3 | 46,3 | 56,7 |
| e0p_def | 3,0 | 3,1 | 3,2 | 3,4 | 3,4 | 3,0 | 5,1 | 10,7 | 23,6 | 79,1 |

- Thời gian tới lần đầu sai số > 10 m [s] (6 seed: 94022, 94323, 94401, 94509, 94527, 94571): e2cm3 13,0 / 8,9 / 13,7 / 11,9 / 13,8 / 11,9; e0cm3 10,0 / 9,9 / 15,7 / 10,9 / 20,8 / 10,9; e0p_def 28,7 / 29,1 / 31,2 / 32,5 / 33,9 / 30,0. L20 trung vị: e2cm3 59,7, e0cm3 58,5, e0p_def 159,1 m.
- Chú ý chọn mẫu: L20 e0p_def trên 6 seed này 144-170 m, trung vị 159 m, còn trung vị của cả S7 là 127,6 m (L31b mục 0); L20 e2cm3 trung vị cả S7 là 138 m (L31 mục 1). Spearman hạng L20 giữa e2cm3 và e0p_def trên S7 là 0,11 (L31b mục 2). Nên chênh "127 so 64 m" trên các seed này bị khuếch đại bởi cách chọn: nó mô tả đuôi, không mô tả tổng thể.
- PX4 không tốt mãi: từ ~25 s sai số vận tốc tăng (0,29 lên 1,01 m/s ở 30 s) khi chuyến bay đổi chế độ (tốc độ đất thật 4,7-5,0 m/s ở 0-20 s lên 5,1-8,9 m/s ở 40 s, nghiêng thật đổi); không phân tích thêm nguyên nhân (chưa kiểm).

### Tách theo nguồn

E2 (12 chuyến e2cm3 + e0cm3; chiếu giả-tĩnh lên sai số vận tốc trong 2-20 s, `l31b_summary.py` trên `diag_l31b_budget.m`; tổng chiếu 1,18, đóng sổ lệch ~18 %): trung vị e2cm3 / e0cm3: **gió ước lượng so với gió thật tức thời 0,75 / 0,80** (trong đó "ước lượng so với trung bình 20 s" 0,00 / -0,07, "gió thật lệch khỏi trung bình 20 s" 0,68 / 0,74), góc nghiêng 0,31 / 0,29, luật lực cản 0,05 / 0,06, góc trong lực cản 0,02 / 0,03, bias z -0,01. Khớp L31b mục 4 (Octave: gió 0,93, nghiêng 0,27). Mô tả, không cộng được thành "mức cải thiện" (L31b mục 5).
- Sai số gió ước lượng kéo sai số vận tốc: biến đổi của (gió ước lượng - gió thật) và của sai số vận tốc từ lúc vào: hệ số hồi quy 0,72 và tương quan 0,85 tại 10 s (0,85 và 0,95 tại 20 s; n = 12 chuyến gộp, không độc lập).
- Không chỉ do gió thật đổi: gió thật đổi trong 10 s đầu so với trung bình 20 s trước vào |dw| = 0,30 / 1,52 / 1,28 / 1,08 / 4,80 / 3,44 m/s; gió ước lượng của E2 tự đổi |dw^| = 1,31 / 0,53 / 1,00 / 0,78 / 2,79 / 1,36 m/s (cùng thứ tự seed 94022, 94323, 94401, 94509, 94527, 94571). Ở 94022 gió thật gần như không đổi (0,30) mà ước lượng trôi 1,31: sai số do chính bộ lọc, không phải do giật.
- PX4 (e0p_def): không có thành phần gió. Gia tốc strapdown sai (cửa sổ -10..+10 s, trung vị, m/s^2): thành phần nghiêng 0,125, thành phần bias+hệ số tỉ lệ 0,142, **tổng 0,021**: hai thành phần triệt tiêu. E2 cùng đại lượng (nếu E2 chạy strapdown từ trạng thái của nó): nghiêng 0,139, bias 0,107, **tổng 0,085** (e0cm3 0,089). Sai số góc nghiêng 0,73 (PX4) so 0,81 (E2) độ; bias gia tốc ngang sai 0,21 so 0,16 m/s^2. Tích phân: sai số vận tốc PX4 tại 10 s = 0,26 so tích phân (nghiêng + bias) 0,24 m/s (đóng sổ).

## 4. Oracle gió: nguyên nhân gốc (ĐÃ KIỂM CHỨNG; biến thể `owt`)

Replay vòng hở dòng cảm biến đã ghi của lần mất cuối qua `e3x_step_v2` (bản sao có công tắc; biến thể `base` tái tạo ước lượng đã ghi tới 5e-4 m trên 4 chuyến kiểm), ở mỗi bước ghi gió thật (bản ghi 1 Hz, giữ bậc không) vào các trạng thái gió, gió ngẫu nhiên = 0, P gió = 1e-4. Truth chỉ dựng giả thuyết sau chuyến bay, không phải bộ ước lượng (oracle, chỉ làm trần).
- e2cm3 (6 chuyến): L20 trung vị 59,7 -> **129,3 m** (từng seed 60,1 / 51,4 / 59,3 / 63,4 / 60,0 / 51,3 -> 75,0 / 139,7 / 118,9 / 149,9 / 50,7 / 228,9; 5/6 tăng, 1/6 giảm 9 m); sai số vận tốc tại 20 s trung vị 2,00 -> 0,47 m/s; sai số vị trí 45 s 40,3 -> 16,3 m; L50 119,6 (1 chuyến bị chặn ở 59 s) -> 268,0 m (4 chuyến bị chặn).
- e0cm3 (6 chuyến): L20 58,5 -> 156,2 m; vận tốc 20 s 1,99 -> 0,35 m/s.
Đây không phải `owind` của L31b (chỉ đặt gió trung bình 20 s tại lúc mất, làm tệ): ở đây gió tức thời được cập nhật mỗi bước; chênh lệch cho thấy phần quyết định là phần gió lệch khỏi trung bình, không quan sát được sau khi mất GNSS.

Dòng code liên quan (không sai, là giả định): `estimator/e3x_dyn.m:22` `fb = [fd(1:2)/m; acc(3) - ba(3)]` và `:44` `a = [0; 0; g] + R*fb` (gia tốc ngang của dự báo là mô hình lực cản của v - gió ước lượng); gia tốc kế ngang chỉ vào làm phép đo của (v - gió) ở `estimator/e3x_meas.m:11-25`. Hệ quả: vận tốc đất = gió ước lượng + vận tốc khí đo được; sai số gió chuyển thành sai số vận tốc trong vài giây (hệ số 0,72 ở mục 3).

## 5. (a), (b): replay vòng hở E2, 6 chuyến e2cm3 (`diag_l31d_replay.m`, `py/l31d_replay_sum.py`; L20 = khoảng cách đã bay trên quỹ đạo thật GỐC tới lần đầu sai số > 10 m, trung vị)

| biến thể | ý nghĩa | L20 [m] | vận tốc 10 s | vận tốc 20 s | sai số vị trí 45 s [m] | L50 [m] |
|---|---|---|---|---|---|---|
| base | chuyến gốc | 59,7 | 1,36 | 2,00 | 40,3 | 119,6 (1 chặn) |
| nomeas | (a1) bỏ phép đo lực cản, mô hình lực cản vẫn dự báo | 58,4 | 1,88 | 1,96 | 58,2 | 100,0 |
| ins | (a2) IMU-only: gia tốc ngang strapdown R(acc - ba)+g, không dùng lực cản | 64,3 | 1,07 | 2,50 | 89,9 | 92,0 |
| ins_g | ins + phép đo hướng trọng lực kiểu PX4 | 64,3 | 1,21 | 2,22 | 88,6 | 96,5 |
| ins_e | ins + hiệu chỉnh gia tốc hằng, khớp trên 20 s trước vào: trung bình gia tốc strapdown trừ đạo hàm vận tốc ước lượng của chính bộ lọc (không truth gia tốc) | 73,8 | 0,96 | 2,55 | 99,2 | 103,9 |
| ins_eg | ins_e + trọng lực | 74,0 | 1,02 | 2,30 | 95,0 | 103,9 |
| insm_c10 | ins + hiệu chỉnh (khớp bằng truth, trần của ins_e) + giữ phép đo lực cản, R x10 | 63,1 | 1,27 | 2,07 | 34,7 | 110,9 (1 chặn) |
| rk4 / rk16 / rk100 | (b) R_acc x4 / x16 / x100 | 58,4 / 58,4 / 58,4 | 1,55 / 1,76 / 1,86 | 1,98 / 1,96 / 1,96 | 49,2 / 57,0 / 57,8 | 117,1 / 100,7 / 100,7 |
| owt | oracle gió (mục 4) | 129,3 | 0,99 | 0,47 | 16,3 | 268,0 (4 chặn) |

(biến thể rk2, rk8, rk32 chỉ chạy trên 4 seed đầu: L20 59,1 / 58,4 / 58,4, cùng kết luận. `ins_c`, `ins_cg` (khớp bằng truth): L20 71,6 / 71,6.)
- (a) IMU-only sau mất GNSS: **không tốt hơn ổn định**. Sai số vận tốc ngắn hạn tốt hơn (10 s: 1,07 so 1,36), L20 +4,6 m (ins) tới +14,1 m (ins_e), nhưng sai số ở 20-45 s xấu hơn nhiều (vị trí 45 s: 90-99 m so 40 m) và L50 giảm 16 m (ins_e 103,9 so 119,6, trong đó base bị chặn nên chênh thật >= 16 m). Lý do: tình trạng nghiêng / bias của E2 tại lúc mất không khớp với nhau cho strapdown (mục 3, 0,085 so 0,021 m/s^2) và sai số gia tốc strapdown của E2 còn dốc lên khi vào pha cuối (ví dụ 94509 hướng Đông -0,06 -> -0,20 m/s^2 trong -20..+10 s; `l31d_tables.py`), GIẢ THUYẾT cho lý do (chưa kiểm): trong E2 góc nghiêng được phép đo lực cản kéo theo ước lượng gió.
- Tắt phép đo lực cản (nomeas) làm vị trí xấu đi (45 s: 58,2 so 40,3 m): phép đo lực cản không phải thủ phạm, nó giữ cho sai số bị chặn.
- (b) tăng R_acc: L20 không tăng ở mức nào (58,4-59,1; rk100 tiến về nomeas); theo seed, 94323 +7,5 m, 94527 +3,7, 94509 -5,5, 94571 -11,2, 94401 -15,0 m ở rk100: không có mức tốt. law_sig của 6 chuyến trong 0,8-1,2 (cột `sig` của `l31b_summary.py`), dải hẹp nên không thể đặt R theo law_sig; vì mọi hệ số đồng loạt không giúp được, một hàm của law_sig cũng không.
- Cảnh báo phương pháp: replay vòng hở (quỹ đạo gốc), n = 6, các biến thể chọn trước khi xem, không biến thể nào chỉnh trên kết quả; ins_e / insm khớp dùng bản ghi 1 Hz (gia tốc kế dựng lại từ f + S_a f + b_t, nhiễu trắng được coi là triệt tiêu trong 20 s).

## 6. (c) Vì sao e0cm3 cũng xấu (ĐÃ KIỂM CHỨNG)
e0cm3 = nền E2 (cùng `e3x_dyn` / `e3x_meas`, cùng trạng thái gió) không áp luật. Các số: L20 e0cm3 so e2cm3 cùng seed 46,8 / 58,7 / 68,6 / 99,7 / 45,1 / 58,3 so 51,3 / 51,4 / 59,3 / 60,0 / 60,1 / 63,4 (tỉ số trung vị 0,98); replay: ins 64,0, oracle gió 156,2 (nền 58,5). Luật chỉ sửa tham số gió (sigma, T, q), không đổi việc vận tốc gắn vào gió.

## 7. Góc nghiêng và bias gia tốc: PX4 có ước lượng tốt hơn không? (ĐÃ KIỂM CHỨNG)
Không từng cái: sai số nghiêng trung vị (-10..+10 s) PX4 0,73 độ, e2cm3 0,81, e0cm3 0,72; sai số bias ngang PX4 0,21, e2cm3 0,16 m/s^2. Khác biệt là sự triệt tiêu (số: ĐÃ KIỂM CHỨNG; lời giải thích sau đây: GIẢ THUYẾT, chưa kiểm): PX4 khớp (nghiêng, bias, hệ số tỉ lệ) bằng vận tốc / vị trí GNSS trong cấu trúc strapdown nên tổ hợp của chúng cho gia tốc đúng (0,021 m/s^2); E2 khớp qua mô hình lực cản nên tổ hợp đó không được ràng buộc (0,085). Chỉ đúng khi trạng thái bay đứng yên (cùng lực riêng); PX4 hỏng sau ~25 s khi bay đổi chế độ (mục 3).

## 8. Kết luận và E2 v4
- Gốc: giới hạn thông tin + giả định cấu trúc ở `e3x_dyn.m:22/44`: sau mất GNSS không quan sát được phần gió đổi (1-5 m/s trong 10 s ở 5/6 seed) và vận tốc đất của E2 đi theo ước lượng gió. **Không phải lỗi code, không sửa bằng một dòng hay một tham số** (mục 5). Sửa thật cần: (i) nguồn thông tin gió độc lập (ống pitot / tốc độ gió không khí; oracle cho +69,6 m L20, GIẢ THUYẾT là trần), hoặc (ii) kiến trúc strapdown + khớp (nghiêng, bias) bằng GNSS + lực cản làm phép đo chỉ của (v - gió): thay đổi cấu trúc ngoài phạm vi, **chưa có số** (không replay được vì dòng cảm biến thời kỳ có GNSS không được ghi).
- **Không đề xuất E2 v4 trước S8.** Lý do: không có sửa không-oracle nào cho tăng ổn định; ứng viên tốt nhất (ins_e) cho L20 +14,1 m (59,7 -> 73,8, GIẢ THUYẾT, cách tính: trung vị của 6 chuyến, replay vòng hở) nhưng L50 -15,7 m (119,6 -> 103,9, chặn) và vị trí 45 s 40 -> 99 m, trên 6 seed đã chọn là đuôi nên mức tăng là cận trên (hồi quy về trung bình, không có chuyến thường để thử).
- Nếu giám đốc vẫn muốn thử "cầu IMU ngắn" (E2 v4-bridge, GIẢ THUYẾT): file riêng `estimator/e3x_step_v4.m` (không sửa `e3x_step_v2.m`), cờ `g.e2_v4_bridge` mặc định tắt, tham số `T_bridge` [s] (khai báo STATE/RANGE trong `config/p3n_params.m`, quét 10-20 s), dự báo ngang strapdown cho t < T_bridge sau lúc nhận ra mất GNSS rồi chuyển về mô hình lực cản; hiệu chỉnh gia tốc hằng `dacc = mean(a_strapdown) - (v_hat(cuối) - v_hat(đầu))/W` trên W = 20 s cuối còn GNSS (chỉ dùng gia tốc kế và vận tốc ước lượng, không truth). Chuyển chế độ phải liên tục (đặt lại gió = v - vận tốc khí đo). Phải thử trên chuyến thường (seed dev 92xxx mới, mục đích ghi trước) cả L20 và L50, vì đuôi 6 chuyến không đại diện. **Chưa có số cho chuyến thường.** Test cần: base = E2 v2 bit-giống khi cờ tắt; dacc = 0 khi tín hiệu không đổi; chuyển chế độ liên tục.

## 9. Lỗi phát hiện / phiếu cho Kiểm và giám đốc
1. (Kiểm) e0p_def không tái tạo bit: frac_sat lệch tới 0,041, L20 tới 0,072 m, L50 tới 5 m so bảng S7 (mục 2); E2 và e0cm3 trùng tuyệt đối. Kiểm tính tất định của flyer e3p và của shadow `p3n_log` / `p3n_flyer_step` trên cấu trúc e3p (rec rỗng cho e3p, shadow chưa ghi dòng cảm biến e3p). Lệnh kiểm lại: `octave-cli --eval "addpath('analysis/diag_l31'); diag_l31d_repro('<mats>','<out.csv>')"` rồi `L31D_CHK=<out.csv> L31_FEATURES_DIR=<s7 env> python3 -I analysis/diag_l31/py/l31d_repro.py`.
2. (Kiểm, nit) `analysis/diag_l31/diag_l31b_budget.m` chú thích cột ("1-2 pos err (truth - est), 3-4 vel err (truth - est)") sai dấu: code thực tế là ước lượng - truth (`ph - pt`, `vh - vt`) và mọi bảng L31b / L31d dùng ước lượng - truth. Không đổi số.
3. (Giám đốc) quyết: (a) có chấp nhận e0p_def "trùng gần" để dùng kết quả này không; (b) có mở phiếu E2 v4-bridge (mục 8) hay không (khuyến nghị: không, trước S8); (c) có đưa "chưa có cách sửa; cần nguồn gió độc lập" vào mục giới hạn của PLAN_v5 mục 8 hay không.
4. Seed: chỉ 94xxx hiệu chỉnh đã dùng ở S7 (94571, 94323, 94401, 94527, 94022, 94509); không có 92xxx / 93xxx / S8; không sổ seed mới.

## 10. File và tái tạo
Mới (chưa commit): `analysis/diag_l31/diag_l31d_series.m`, `diag_l31d_replay.m`, `diag_l31d_repro.m`, `analysis/diag_l31/shadow_d/e3x_step_v2.m` (bản sao có công tắc `em.dd`), `analysis/diag_l31/py/l31d_repro.py`, `l31d_tables.py`, `l31d_replay_sum.py`, `analysis/staged/env/L31d_diag.md`. `diag_l31d_gh.m` đã có. Không sửa file nào có sẵn.
Tái tạo (gốc repo; `sh analysis/diag_l31/shadow/make_orig.sh` trước): series `diag_l31d_series('<mat>','<csv>')` và budget `diag_l31b_budget('<mat>','<csv>')` cho mỗi file; replay `OMP_NUM_THREADS=1 octave-cli --eval "addpath('analysis/diag_l31'); diag_l31d_replay('<mat>', 60, '<csv>', {'nomeas','ins','ins_e','owt'})"` (khoảng 2-3 phút mỗi biến thể 60 s); tóm tắt bằng `L31D_SER=<ser_all.csv> python3 -I analysis/diag_l31/py/l31d_tables.py` và `L31D_SER=... L31D_REP=<thư mục csv replay> python3 -I analysis/diag_l31/py/l31d_replay_sum.py e2cm3`. `L31B_CSV=<bud_all.csv> L31_FEATURES_DIR=<s7 env> python3 -I analysis/diag_l31/py/l31b_summary.py` cho phần chiếu giả-tĩnh. Dữ liệu `.mat` / `.csv` ở thư mục phiên, không commit.

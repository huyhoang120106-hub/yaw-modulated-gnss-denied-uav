# L31b diagnosis (Engineering, 2026-12-21): why do some E2 flights jump to 5-10 m true error early

DIAGNOSIS ONLY (user 2026-12-21: "Chuẩn đoán đuôi xấu đi"). No estimator / mission / export / evaluator code, no criterion, no `S7_calib.json` changed; no GitHub flight; no 93xxx or S8 data.
Tags: **ĐÃ KIỂM CHỨNG** = computed from the files named; **GIẢ THUYẾT** = not tested. Every S7 number is IN-SAMPLE (calibration seeds 94001-94600).

## 0. Purpose and seed rule (written BEFORE the flights)

Purpose of the Octave flights: **L31b diagnosis** (error budget of the lower tail of E2's true exit distance L20, W 20).
Rule fixed before any flight: from `s7_features.csv` (run 50616642830), take the 6 seeds with the lowest e2cm3 L20 whose e0p_def L20 (same seed) is >= the median of e0p_def L20 (127.626 m, n 591). Flyers: e2cm3 and e0cm3 (law not applied), e0p_def if time allows. Seeds (selected by `analysis/diag_l31/py/l31b_a_tail.py`): 94571, 94323, 94401, 94527, 94022, 94509. Final pass shortened to 120 s (`n3.mis.horizon`, no effect before the entry). Truth is read only from the 1 Hz record after the flight.

Nguồn bảng S7: run 50616642830, `s7_features.csv` / `s7_flights.csv` (artifact, không có trong repo; đường dẫn thư mục làm việc ghi ở mục 7). Mọi số "S7" là IN-SAMPLE. Octave: GNU Octave trên 4 nhân, 4 tiến trình song song, mỗi chuyến 1 luồng (1196-1415 s mỗi chuyến e2cm3, đo từ `wall` của 4 chuyến đầu).

## 1. Trả lời ngắn (xếp hạng)

| # | kết luận | nhãn | số / mục |
|---|---|---|---|
| 1 | Đuôi xấu KHÔNG do áp luật gió: e0cm3 (không áp luật) cùng seed xấu như nhau; PX4 e0p_def cùng seed bình thường | ĐÃ KIỂM CHỨNG | mục 2 |
| 2 | Đuôi gắn với đoạn gió có nhiễu mạnh (law sigma > 1, gió mạnh, nguồn WFIP2), không gắn với ngày hay hằng số nào khác | ĐÃ KIỂM CHỨNG (liên hệ, không phải nhân quả) | mục 2 |
| 3 | Sai số "nhảy lên 5-10 m" không phải một bước nhảy: là sai số vận tốc 1-2 m/s kéo dài 5-15 s ngay sau khi vào pha cuối (vượt 10 m sau 11-50 s, trung vị 22 s); không trùng sự kiện nào (luật gió đóng băng, không có manoeuvre) | ĐÃ KIỂM CHỨNG (20 chuyến Octave) | mục 4 |
| 4 | Nguồn sai số vận tốc: sai số ước lượng gió so với gió thật tức thời (phần gió thật lệch khỏi trung bình 20 s của chính nó, bộ lọc không biết) trội nhất; sai số góc nghiêng ~0.7 độ cho thêm ~0.27; lực cản, bias gia tốc, yaw gần 0 | ĐÃ KIỂM CHỨNG (mô tả, 1 Hz, đóng sổ 20 % lệch) | mục 4 |
| 5 | Không có tham số bộ lọc nào (gió, vận tốc, tau, gyro, nới tilt) cải thiện sai số thật ổn định; tăng q_v kiểu PX4 làm tệ hơn; oracle một trạng thái làm tệ hơn (các trạng thái sai bù nhau) | ĐÃ KIỂM CHỨNG (replay, 14 chuyến, vòng hở) | mục 5 |
| 6 | Kết luận: chủ yếu giới hạn vật lý (gió đổi 1.3-2.7 m/s trong 10-15 s đầu, không quan sát được khi mất GNSS) cộng một phần đặc thù cấu trúc; KHÔNG tìm thấy lỗi mô hình sửa được, không có dòng code sai | ĐÃ KIỂM CHỨNG (trong phạm vi mẫu nhỏ) / GIẢ THUYẾT cho phần không thử | mục 5-6 |

Giới hạn quan trọng của (b): **Octave không tái tạo được chuyến MATLAB của cùng seed** (xem mục 3). Mục 4-5 mô tả cơ chế trên các chuyến Octave cùng đoạn gió và cùng thời điểm mất GNSS, không phải trên chính các chuyến MATLAB. Chuyến MATLAB cụ thể chỉ có thể chẩn đoán đúng bằng cách bay lại trên GitHub có ghi shadow (mục 6, phiếu đề xuất).

## 2. (a) Đuôi dưới L20 của e2cm3 trong bảng S7 (`analysis/diag_l31/py/l31b_a_tail.py`)

Nguồn: `s7_features.csv` cột `L20`, `law_sig/T/q`, `wh_n/wh_e`, `cls`; `data/s7/s7_segments.csv` (`source`, `day`, `sigma_u`). e2cm3 có 597 chuyến vào pha cuối (3 không vào: 94402, 94446, 94486).
- Đuôi = 5 % thấp nhất = 30 chuyến, L20 <= 74.3 m (q2.5 = 64.3 m). Số chuyến dưới 60 / 70 / 80 m: e2cm3 10 / 26 / 44 (597), e0cm3 14 / 35 / 69 (598), e0p_def 0 / 5 / 15 (591).
- **Cặp cùng seed.** Trên 30 seed đuôi, L20 trung vị: e2cm3 64.3, **e0cm3 64.2**, e0p_def 126.7 (29 chuyến, nhỏ nhất 66.8). 21/30 (70 %) nằm trong 5 % thấp nhất của chính e0cm3, 26/30 (87 %) trong 10 % thấp nhất. Tỉ số trung vị L20 e2cm3 / e0cm3: 0.99 ở đuôi, 1.12 toàn bộ. Tương quan hạng L20: e2cm3 với e0cm3 0.46, với e0p_def 0.11. Nên áp luật gió không tạo và không cứu đuôi; PX4 không có đuôi này (không chuyến nào dưới 60 m).
- **Đặc trưng chung** (trung vị đuôi so với phần còn lại): law_sig 1.12 so với 0.62; law_T 12.9 so với 7.0 s; law_q 0.055 so với 0.033; gió ước lượng của chính bộ lọc trước vào (`wh`) 12.0 so với 8.4 m/s; sigma_u của đoạn gió 1.37 so với 0.95. Tỉ lệ chuyến nằm trong 5 % thấp nhất theo lớp: mạnh 18/197 (9.1 %), vừa 7/200 (3.5 %), nhẹ 5/200 (2.5 %); theo nguồn: WFIP2 21/276 (7.6 %), ASIT 9/273 (3.3 %), Motus 0/48; theo phần tư law_sig cao nhất (1.0-1.89): e2cm3 15.4 %, e0cm3 12.8 %, e0p_def 6.0 %. Ngày: 23 trong 103 ngày, tối đa 2 chuyến/ngày (không tập trung). Sai số tại vào pha cuối (`e_entry`) trung vị 1.29 so với 1.06 m: không phải do vị trí ban đầu. NEES 60 s trung vị 3.4 so với 1.26 (bộ lọc quá tự tin ở đuôi).

## 3. (b) Các chuyến bay lại (Octave, mục đích **L31b diagnosis**, ghi trước khi bay ở mục 0)

Seed chọn theo luật đã ghi ở mục 0: 94571 (L20 e2cm3 51.3 m; e0cm3 46.8; e0p_def 163.3), 94323 (51.4; 58.7; 152.9), 94401 (59.3; 68.6; 154.8), 94527 (60.0; 99.7; 169.9), 94022 (60.1; 45.1; 143.9), 94509 (63.4; 58.3; 167.2).
**Phát hiện về phương pháp:** `experiments/rand_stream.m` (dòng 1-8) ghi rõ Octave và MATLAB cho số khác nhau với cùng seed. Chuyến Octave của seed 94323 có t_loss 142.87 s, chuyến MATLAB 512.84 s (`s7_flights.csv`): hai chuyến khác hẳn nhau. Cách xử lý (đã chạy lại tất cả): giữ đoạn gió đo thật của seed (dữ liệu, giống nhau), đặt t_loss bằng giá trị MATLAB (`cfg.t_loss` của `p3n_setup`, ghi là TEST ONLY nên chỉ dùng cho chẩn đoán, không phải chuyến chấm), nên pha cuối rơi đúng vào cùng đoạn gió (t_entry Octave 918.4 s so với MATLAB 919.02 s với 94401). Nhiễu cảm biến, bias, lực cản thật vẫn là một mẫu khác. 6 chuyến e2cm3 và 6 chuyến e0cm3 (cùng mẫu nhiễu mỗi seed) và 8 chuyến e2cm3 lặp lại với mẫu nhiễu khác (seed nhiễu = seed + 1000 và + 2000; chỉ dùng làm seed nhiễu, đoạn gió vẫn của seed 94xxx). Tổng 20 chuyến. e0p_def không bay (hết thời gian; shadow ghi trạng thái giả định bố cục e3x).

L20 (m, khoảng cách từ điểm vào tới lần đầu sai số thật > 10 m, như `p3n_export_eval` với W 20, lấy mẫu 1 Hz) từ `analysis/diag_l31/py/l31b_summary.py`:

| seg | e2cm3 Octave (mẫu nhiễu chính; +1000; +2000) | e0cm3 Octave | MATLAB e2cm3 / e0cm3 |
|---|---|---|---|
| 94571 | 112.2; **57.5**; **49.2** | 139.9 | 51.3 / 46.8 |
| 94401 | **62.6**; **66.3** | **67.3** | 59.3 / 68.6 |
| 94323 | 111.9; 106.1; 166.0 | 103.4 | 51.4 / 58.7 |
| 94527 | 106.4; 92.4 | 115.6 | 60.0 / 99.7 |
| 94022 | 122.4; 125.4 | 118.2 | 60.1 / 45.1 |
| 94509 | 181.4; 258.1 | 128.1 | 63.4 / 58.3 |

- e2cm3 Octave: 14 chuyến, L20 trung vị 109.2 m (nhỏ nhất 49.2, lớn nhất 258.1); dưới 75 m: 4/14 (29 %), toàn bộ ở hai đoạn **94401 (2/2)** và **94571 (2/3)**; bốn đoạn còn lại 0/9. e0cm3: 6 chuyến, trung vị 116.9, dưới 75 m: 1/6 (94401). ĐÃ KIỂM CHỨNG (số chuyến nhỏ).
- Hiểu: đuôi MATLAB là phối hợp của đoạn gió và mẫu nhiễu. Hai trong sáu đoạn (94401, 94571) tự tái tạo đuôi với mẫu nhiễu khác, nên do đoạn gió; bốn đoạn kia cho L20 bình thường, nên đuôi MATLAB của chúng là mẫu nhiễu cực đoan (chọn trên 600 chuyến rồi nhìn lại nên có hồi quy về trung bình). Tỉ lệ dưới 75 m ở các đoạn đã chọn (29 %) cao hơn nhiều so với 5 % của cả bảng. Không tách được thành phần nhiễu nào (bias, lực cản thật, rung) ở chuyến MATLAB vì không có bản ghi truth của chúng: chưa kiểm.
- e2cm3 so với e0cm3 cùng mẫu nhiễu (6 cặp): tỉ số L20 1.04, 1.08, 0.93, 1.42, 0.92, 0.80; không có xu hướng (trung vị 0.98): áp luật không đổi sai số thật.

## 4. (c) Tách nguồn sai số thật (20 chuyến; `diag_l31b_budget.m`, `l31b_summary.py`, `l31b_events.py`, `l31b_series.py`)

Phương pháp: bản ghi 1 Hz của shadow `p3n_log` (truth + toàn bộ trạng thái bộ lọc), đọc sau chuyến bay. Sai số = ước lượng trừ truth. Tốc độ sai số vận tốc nằm ngang tách chính xác thành các số hạng (mô hình lực riêng của bộ lọc, `e3x_dyn`: gia tốc ngang lấy từ mô hình lực cản, gia tốc dọc từ gia tốc kế): góc nghiêng, luật lực cản (kd, D1/D2), gió ước lượng, vận tốc ước lượng (giảm chấn), góc trong lực cản, bias gia tốc z. Quy về trạng thái tựa tĩnh `ev_k = -G^-1 a_k` (G = giảm chấn của mô hình) rồi chiếu lên sai số vận tốc làm trơn 5 s trong cửa sổ 2-20 s sau vào pha cuối; tổng các phần chiếu = 1.2 trung vị (đóng sổ lệch 20 %, do lấy mẫu 1 Hz; 13/14 chuyến trong 0.93-1.32, một chuyến 0.50). ĐÃ KIỂM CHỨNG (mô tả).
- Sai số tại vào pha cuối: vị trí 0.4-2.2 m (trung vị 0.97), vận tốc 0.02-0.24 m/s. Sau đó e2cm3: trung vị sai số thật 3.2 / 9.0 / 13.7 m tại 10 / 20 / 30 s; vượt 10 m sau 22.0 s (11.4-50.2); sai số vận tốc làm trơn (rms 2-20 s) trung vị 0.52 m/s (0.18-1.40); Spearman(L20, rms vận tốc) = -0.78 (n 14).
- **Phần chiếu (trung vị e2cm3, n 14; khoảng nhỏ nhất-lớn nhất):** gió ước lượng so với gió thật tức thời **0.93** (0.54-1.96), trong đó phần "gió thật lệch khỏi trung bình 20 s của nó" 1.30 (-1.08-2.42) và phần "ước lượng so với trung bình 20 s" 0.00 (-1.56-3.07): bộ lọc bám được gió trung bình nhưng không biết giật / lặng. Góc nghiêng **0.27** (-0.84-0.56); luật lực cản -0.10 (-1.08-0.28); góc trong lực cản 0.01; bias gia tốc z 0.00; kd 0 (trạng thái kd là consider, đứng ở 1). Sai số góc nghiêng 0.41-1.48 độ (trung vị 0.75), đã có 0.66 độ ở 30 s trước vào pha cuối (tức khi còn GNSS) và gần không đổi tới 40 s sau (0.70 / 0.76 / 0.78 / 0.76 độ ở 0 / 10 / 20 / 40 s): không phải trôi trong pha mất. Sai số yaw 0.03-0.25 độ; bias gia tốc z còn sót 0.01-0.16 m/s^2.
- **Đuôi so với phần còn lại (e2cm3 Octave, L20 < 75 m: 4 chuyến, so 10 chuyến):** sai số vận tốc rms 1.10 so với 0.48 m/s; sai số góc nghiêng 1.11 so với 0.65 độ; phần chiếu góc nghiêng 0.36 so với 0.18; phần chiếu gió 0.90 so với 1.00.
- **Ví dụ 94401** (`l31b_series.py 94401 e2cm3`): sai số vận tốc làm trơn 5 s tăng 0.1 -> 1.3 m/s (Bắc) trong 14 s, sai số vị trí 0.1 -> 9.7 m (Bắc); thành phần gió thật hướng Bắc tụt 1.1-1.4 m/s dưới trung bình 20 s ở 8-12 s (ước lượng không đổi), thêm 0.3-0.4 m/s hằng số từ sai số góc nghiêng.
- **Trùng sự kiện gì** (`l31b_events.py`, 37 lần vượt 5/10 m): luật gió không cập nhật sau vào pha cuối (số lần áp luật `n_app` không đổi ở cả 20 chuyến từ vào pha cuối tới hết; luật đóng băng từ lúc mất: `estimator/e3g_post.m` dòng 34 `if k >= k_loss || ... return`, cũng L31_diag mục 4 H4); không có manoeuvre (pha cuối bay thẳng); gió thật đổi trong 10 s trước lần vượt 5 m: trung vị 1.78 m/s, so 1.54 m/s ở mọi cửa sổ (khác biệt nhỏ); Spearman(tăng sai số 10 s, đổi gió thật) = 0.11, với đổi sai số gió ước lượng 0.17, với đổi sai số góc nghiêng 0.17. Cửa sổ 10 s có sai số tăng > 5 m: 53 % toàn bộ (trung vị tăng 5.5 m). Nên "nhảy" là tích lũy chậm của sai số vận tốc ~1-2 m/s, không phải một sự kiện đơn lẻ; ở hai đoạn tái tạo đuôi (94401, 94571) sự kiện gió là một lần gió thật hướng Bắc tụt 1.3-2.7 m/s so với trung bình 20 s trong 5-15 s đầu (`l31b_series.py 94571 e2cm3`, mẫu nhiễu 95571 và 96571 cho cùng một sự kiện).

## 5. (d) Sửa được hay giới hạn

Replay (`diag_l31b_replay.m`): phát lại đúng dòng cảm biến của lần mất cuối qua `e3x_step_v2` không đổi, đổi từng giá trị cài đặt của chính bộ lọc, tính sai số thật từ bản ghi truth sau chuyến bay (vòng hở: quỹ đạo vẫn là của chuyến gốc). Kiểm: biến thể `base` tái tạo sai số vị trí đã ghi tới 5e-4 m (chuyến 94401, 90 mẫu; `rep_noth.csv` so với bảng ngân sách). Sai số rms 5-40 s, tỉ số trung vị so với `base` (14 chuyến e2cm3 trừ khi ghi khác; `l31b_d_replay.py`, `l31b_d_oracle.py`):
- gió: sigma x0.5: 0.99 (6 chuyến; L20 ngắn đi 4/6), x2: 1.09, x3: 1.23, q_wbar x0.1: 1.01, x10: 1.40 (6 chuyến); tau x0.5: 1.06, x2: 0.96 (6 chuyến). Không nhóm nào tốt hơn hẳn: bộ luật nhận dạng gần tối ưu theo thang này.
- vận tốc (giống PX4 hơn): q_v x4: 1.02, x16: **1.24** (L20 < 75 m: 4 -> 5 chuyến), x64: **1.74** (4 -> 11 chuyến). Tin vào vận tốc nhiều hơn làm tệ hơn: cấu trúc mô hình lực cản đúng hướng.
- nới tilt khỏi gia tốc kế ngang (`noth`, shadow `e3x_meas.m`): 0.99, không đổi: sai số góc nghiêng không do gió rò vào qua phép đo.
- oracle một trạng thái ở lúc bắt đầu mất (không phải bộ ước lượng; chỉ để chặn trên; đọc truth sau chuyến bay để dựng giả thuyết): đặt góc nghiêng bằng truth: **3.01** (L20 < 75 m: 4 -> 12 chuyến); gió trung bình bằng truth 20 s: 1.22; vận tốc bằng truth: 0.96; cả ba: 2.93. Thay một trạng thái bằng truth làm tệ hơn: các sai số góc nghiêng, gió, lực cản bù nhau (cùng giải thích gia tốc đo được), nên phần chiếu ở mục 4 mô tả chứ không cộng được thành "mức cải thiện nếu sửa nguồn đó".
- Không đổi được: gia tốc kế ngang (R_acc bị `e3g_pre` tính lại mỗi bước từ R_acc0, nên biến thể racc4/racc025 vô tác dụng và không có kết luận), gyro_nd x0.5 (không đổi, chưa có kết luận về tác động).
- **Không tìm thấy lỗi mô hình sửa được bằng cài đặt** và không có dòng code sai. Giả định cấu trúc đáng ghi: `e3x_step_v2.m` dòng 25-39 (gió = trung bình ngẫu nhiên + Gauss-Markov quay về 0 với tau = law_T) và `e3g_post.m` dòng 184-187 (đưa luật vào) là mô hình hóa đúng một quá trình gió ổn định; phần gió thật lệch khỏi mô hình (1.3-2.7 m/s trong 10-15 s) là không quan sát được khi mất GNSS: giới hạn vật lý. Phần đặc thù cấu trúc: vận tốc ngang chỉ được hiệu chỉnh gián tiếp qua phép đo lực cản nên một biến đổi gió nhanh bị quy một phần cho sai số vận tốc theo tỉ lệ P_vv / P_ww; thử đổi tỉ lệ này (q_v, sigma, q) không cải thiện, nên không có khoảng trống ở đó với kiến trúc hiện tại. GIẢ THUYẾT cho phần không thử: một bộ đo gió thật (ống pitot), hoặc cấu trúc bộ lọc khác, sẽ cắt đuôi này; đó là thay đổi phần cứng / ngoài phạm vi.

## 6. Đề xuất E2 v4 và ước lượng (GIẢ THUYẾT, không có triển khai)

Vì kết quả mục 5, **không đề xuất thay đổi bộ lọc trước S8** (E2 giữ nguyên). Hai phiếu chẩn đoán có giá trị, mặc định tắt, không sửa estimator:
1. **Phiếu bay lại trên GitHub (MATLAB)**: 6 seed của mục 0 (+ thêm vài seed đuôi khác) x e2cm3, e0cm3, bằng workflow `sim.yml` nhưng có shadow `p3n_log` (đã sẵn ở `analysis/diag_l31/shadow/`, cần một chế độ workflow cho chẩn đoán, do giám đốc quyết). Đây là cách duy nhất chẩn đoán đúng chuyến MATLAB đuôi xấu (mẫu nhiễu cực đoan ở bốn đoạn không tái tạo được trong Octave). Không đổi tiêu chí / `S7_calib.json`.
2. **Phiếu mức bound**: đuôi do gió là không dự đoán được từ đặc trưng vào pha cuối (L31_diag mục 2); chỉ một bound rộng hơn theo law_sig (L31_diag hàng 3, tối đa +4.5 % S) mới đổi được độ an toàn. Không thuộc E2 v4.
Ước lượng mức cải thiện đuôi nếu có sửa: GIẢ THUYẾT không có cơ sở số (không có biến thể nào cải thiện trong replay): ghi "chưa có số". Trần chỉ để tham khảo, cách tính: L20 tỉ lệ nghịch với sai số vận tốc; loại hẳn phần góc nghiêng (chiếu 0.36 ở chuyến đuôi) sẽ nhân L20 với 1/(1-0.36) = 1.56 (64 -> 100 m), nhưng oracle ở mục 5 cho thấy loại một phần mà không loại phần bù làm tệ hơn nên trần này không đạt được bằng cách sửa một trạng thái.

## 7. Lỗi, giới hạn, sổ seed, tái tạo

- **Lỗi code: không tìm thấy.** Ghi chú không phải lỗi: `rand_stream.m` Octave khác MATLAB (đã có chú thích ở file); biến thể racc4/racc025 vô tác dụng vì `e3g_pre.m` dòng 9-11 dựng lại R_acc mỗi bước (không phải lỗi, chỉ là điều kiện thử). Hệ quả cần ghi vào bài học: chẩn đoán chuyến cụ thể của S7 không làm được bằng Octave (L31 mục 5 cũng bay seed dev bằng Octave, đã đúng là "mô tả").
- Giới hạn: n = 14 chuyến e2cm3 / 6 e0cm3 Octave, 6 đoạn gió; mẫu nhiễu Octave khác MATLAB; đóng sổ phần chiếu lệch tới 20-30 % (1 Hz); phần chiếu không cộng được; replay vòng hở; không có e0p_def; oracle là giả thuyết, không phải bộ ước lượng; quy chiếu sai số vị trí 'vượt 10 m' lấy mẫu 1 Hz.
- **Sổ seed:** đoạn gió và seed nhiễu chính = 94571, 94323, 94401, 94527, 94022, 94509 (khối calibration 94001-94600, đã dùng ở S7). Seed nhiễu bổ sung (chỉ dùng làm seed số ngẫu nhiên, đoạn gió vẫn của seed 94xxx; ngoài các khối đã đăng ký, cần giám đốc ghi sổ): 95022, 95323, 95401, 95509, 95527, 95571, 96323, 96571. Không có 92xxx, 93xxx, S8. Không bay GitHub.
- Tái tạo (từ gốc repo; `sh analysis/diag_l31/shadow/make_orig.sh` trước): chuyến bay `octave-cli --eval "addpath('analysis/diag_l31'); diag_l31b_run(94401,'e2cm3',outdir,120,403.68,94401)"` (t_loss lấy từ `s7_flights.csv`); bảng ngân sách `diag_l31b_budget(file, csv)`; replay `diag_l31b_replay(file, 90, csv, {'base','noth'})`; Python (cần `L31B_CSV` / `L31B_REP` / `L31_FEATURES_DIR` / `L31_REPO`): `l31b_a_tail.py`, `l31b_summary.py`, `l31b_events.py`, `l31b_series.py`, `l31b_c_budget.py`, `l31b_d_replay.py`, `l31b_d_oracle.py`. Dữ liệu bay (`.mat`, `.csv`) ở thư mục tạm của phiên, không commit.

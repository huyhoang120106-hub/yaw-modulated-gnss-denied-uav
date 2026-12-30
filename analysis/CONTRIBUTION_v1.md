# Bài toán và đóng góp (bản 1, 2026-11-30, để chốt hướng)

Mọi con số lấy từ 150 đoạn gió đo thật của tập **dev** (seed 92651–92800), mô phỏng 2D, nhiệm vụ NM, chỉ chấm lượt bay cuối. Nguồn của từng số ghi trong ngoặc. Đây chưa phải kết quả để công bố: số chính thức phải lấy từ tập calibration / test (S7, S8) và từ mô hình 3D 6-DoF (PLAN_v5).

## 1. Bài toán

Phạm vi của thầy:
- khu vực trống;
- UAV không có camera;
- gió ngẫu nhiên;
- bay thẳng;
- GNSS mất bất ngờ.

Câu hỏi của thầy: các thuật toán khác **trụ được bao lâu** sau khi mất GPS. Thuật toán đề xuất phải **bám tốt nhất có thể**.

Tiêu chí (người dùng): **bay xa hơn và an toàn hơn**.

## 2. Ba câu hỏi nghiên cứu

| | Câu hỏi | Trả lời bằng |
|---|---|---|
| Q1 | Mỗi bộ lọc (kiểu PX4, IAE, VB) bám được bao xa trên gió thật, và **có biết mình đang sai bao nhiêu không**? | Benchmark (S3, S3b) |
| Q2 | Cải thiện ước lượng lúc mất GNSS **còn mua được bao nhiêu**? Cái gì chi phối sai số? | Cận trên oracle (OB) |
| Q3 | Drone **tự nhận dạng quy luật gió ngay trong chuyến bay** (E2 v2) có bám tốt hơn và biết mình sai đúng hơn không? | E2 v2 so với các đối thủ và so với cận trên |

## 3. Kết quả chính (dev)

**K1: Benchmark** (`S3b_output.txt`). Bảng dưới là L\* trung vị: quãng bay đến khi sai số thật vượt W/2.

| Gió | E2 v2, W20 / W50 [m] | Đối thủ tốt nhất, W20 / W50 [m] | Kiểu PX4 (E0), W20 / W50 [m] |
|---|---|---|---|
| nhẹ | 98 / 192 | 97 / 158 | 37 / 67 |
| vừa | 93 / 169 | 77 / 124 | 40 / 68 |
| mạnh | 80 / 125 | 69 / 113 | 40 / 69 |

- E2 v2 so với đối thủ tốt nhất (HL ghép cặp): **1,10–1,47 lần**.

**K2: Tự biết mình sai** (`S3b_output.txt`). Chỉ số ρ(60) đo lúc 60 s sau khi mất GPS: 1 là trung thực, lớn hơn 1 là tự tin quá. Nó là tỉ lệ bình phương sai số thật trên phương sai bộ lọc tưởng.

| Gió | E2 v2 | IAE-R(s) (đối thủ trung thực nhất) | VB(s) | E0 (PX4) |
|---|---|---|---|---|
| nhẹ | **1,06** | 1,33 | 3,95 | 10,98 |
| vừa | **1,24** | 2,37 | 5,31 | 6,87 |
| mạnh | 2,99 | 4,96 | 12,64 | 23,94 |

**K3: Cận trên** (`OB.md`).
- Biết hoàn hảo trạng thái và lực cản lúc mất GNSS chỉ hơn đối thủ tốt nhất **1,24–1,95 lần**. Không điểm nào đạt 2.
- E2 v2 đã cách cận đó **1,04–1,38 lần**.
- Nếu biết thêm gió *sau* lúc mất GNSS, quãng bay tăng **≥ 4,2–5,4 lần**. Gió sau lúc mất GNSS là thứ chi phối sai số.

**K4: AI dự báo quãng an toàn không giúp thêm** (`AP.md`).
- AI giúp E2 v2 thêm +9–12 %, giúp VB +3–4 %.
- Ở mức bảo đảm 95 %, AI + E2 v2 chỉ bằng 0,87–0,96 lần đối thủ tốt nhất.
- Đây là kết quả âm, được báo cáo như vậy.

## 4. Đóng góp đề xuất (khẳng định được nếu S7 / S8 và 3D xác nhận)

| | Đóng góp | Dựa trên |
|---|---|---|
| C1 | **Benchmark trên gió đo thật**: các bộ lọc trụ được bao xa sau khi mất GNSS, và các bộ lọc thích nghi (IAE, VB) **tự tin quá**: ρ(60) từ 1,3 đến 12,9 (E2 v2: 1,06–2,99) | K1, K2 |
| C2 | **Cận trên dựa trên oracle**: với cùng cách bay mò, cải thiện ước lượng lúc mất GNSS không thể thắng gấp 2. Sai số do gió sau lúc mất chi phối (≥ 4 lần) | K3 |
| C3 | **E2 v2**: drone tự nhận dạng quy luật gió (σ, T, q) từ gió quan sát trong chuyến bay. Nó **sát cận trên** (1,04–1,38) và **trung thực** ở gió nhẹ / vừa (ρ 1,06–1,24, so với 1,33–5,31 của các bộ lọc thích nghi) | K1–K3 |

Tính mới:
- Tra cứu mức tóm tắt **chưa tìm thấy** công trình nhận dạng cả cường độ lẫn hằng số thời gian của gió trong chuyến bay rồi dùng làm mô hình gió của bộ lọc.
- Cũng chưa tìm thấy công trình đưa ra quãng an toàn đã hiệu chuẩn sau khi mất GNSS.

Phải đọc toàn văn các bài liên quan trước khi khẳng định (`LIT_competitors.md`).

## 5. Không tuyên bố

- Thắng đối thủ gấp 2 lần.
- "Giới hạn vật lý cho mọi thuật toán": oracle chỉ chặn trên các thuật toán bay mò giống E2 v2.
- AI là đóng góp.
- Thắng PX4 EKF2 thật: E0 chỉ là bộ lọc *kiểu* PX4 do mình viết.
- Bất kỳ số nào ở trên là kết quả test.

## 6. Điểm yếu còn mở

0. **Bộ lọc nền chung E0-std tự tin quá về độ nghiêng** (NEES/dof 4,5–10, stage 1c). Mọi phương pháp, của mình lẫn đối thủ, đều kế thừa điểm này, nên các số về độ trung thực (ρ, tỉ lệ nguy hiểm) phải kèm giới hạn này cho đến khi mô hình độ nghiêng được kiểm lại (`wpn_e0_std.m`, `KS_debug.md`).

1. **Đuôi xấu.** Ở 5 % chuyến tệ nhất, E2 v2 kém VB(s): 41 / 70 m so với 46 / 82 m (`AP.md`). Vì vậy quãng an toàn bảo đảm 95 % không hơn đối thủ.
2. **Gió mạnh vẫn tự tin quá** (ρ khoảng 3).
3. **Tự dừng an toàn (SD) chỉ hơn 1,04–1,24 lần** (`SD.md`).
4. Mới có 2D và tập dev.

## 7. Việc còn lại để thành bài

1. **Kiểm H1** (không bay): các chuyến tệ nhất của E2 v2 có phải là gió mạnh, nơi nó tự tin quá không. Nếu đúng, sửa đúng chỗ đó.
2. **Chốt cách dừng an toàn (S4)** bằng vòng sai số đã hiệu chuẩn của chính bộ lọc. AI không giúp.
3. **Chạy lần chốt** trên tập calibration / test (S7, S8).
4. **3D 6-DoF**: kết quả chính thức theo PLAN_v5.
5. **Đọc toàn văn** các bài liên quan để khẳng định tính mới.

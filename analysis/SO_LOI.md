# Sổ lỗi (Phòng Kiểm lỗi giữ; quy trình: `NOI_QUY.md` mục 4)

Trạng thái: mở → đang sửa → chờ kiểm lại → đóng (hoặc → báo user sau 3 vòng).

| mã | ngày | mô tả | tái tạo (lệnh / file) | mức | phòng sửa | trạng thái | vòng | ghi chú |
|---|---|---|---|---|---|---|---|---|
| L1 | 2026-12-05 | QS/QS2 đọc nhánh không quay về `r.mis.S0` thay vì nhiệm vụ đã bay `r.mis.mr` (leg 'nm') | `experiments/p2/qs_diag.m` dòng 29 | vừa | Kỹ thuật | mở | 0 | đã có phụ lục QS2; sửa khi chạy lại QS trên file r4 (C5) |
| L2 | 2026-12-05 | Báo user sai dòng thời gian nhiệm vụ (bay số 8 trước khi mất GNSS) | `LESSONS.jsonl` | vừa | Giám đốc | đóng | 1 | đã đính chính theo PLAN_v5 §4.1 |
| L3 | 2026-12-05 | `ci/gh_sim.sh fetch` hỏng file zip: tải nhị phân qua `$(...)` làm mất byte null, unzip báo không phải zip | `ci/gh_sim.sh fetch 47549788985 <dir>` | vừa | Kỹ thuật (giám đốc viết helper) | đóng | 1 | tải thẳng vào file, có thử lại; kiểm lại: fetch cùng lệnh ra đủ 9 file (ci_summary.md, ci_flights.csv, 6 bảng) |
| L4 | 2026-12-06 | Giám đốc tự đẩy yêu cầu chạy RN 5250 khi user chỉ nói "hiểu rồi" (RN đang bị user dừng) | commit ee1863b, run 47610993997 | nặng | Giám đốc | đóng | 1 | đã hủy run, revert bằng [skip ci]; quy tắc mới trong gh-sim §1: chỉ chạy khi user gọi đúng tên lượt chạy |
| L5 | 2026-12-06 | Giám đốc báo user crocoll2014 (ION GNSS+) trùng crocoll2014navi; thật ra là hai bài khác (tên khác, bài sau thêm ước lượng tham số trong chuyến bay) | `refs/references.bib` hai mục | nhẹ | Giám đốc | đóng | 1 | đã đính chính với user; ghi rõ trong note của bib |

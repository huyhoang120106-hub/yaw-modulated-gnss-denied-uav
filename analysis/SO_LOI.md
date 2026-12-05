# Sổ lỗi (Phòng Kiểm lỗi giữ; quy trình: `NOI_QUY.md` mục 4)

Trạng thái: mở → đang sửa → chờ kiểm lại → đóng (hoặc → báo user sau 3 vòng).

| mã | ngày | mô tả | tái tạo (lệnh / file) | mức | phòng sửa | trạng thái | vòng | ghi chú |
|---|---|---|---|---|---|---|---|---|
| L1 | 2026-12-05 | QS/QS2 đọc nhánh không quay về `r.mis.S0` thay vì nhiệm vụ đã bay `r.mis.mr` (leg 'nm') | `experiments/p2/qs_diag.m` dòng 29 | vừa | Kỹ thuật | mở | 0 | đã có phụ lục QS2; sửa khi chạy lại QS trên file r4 (C5) |
| L2 | 2026-12-05 | Báo user sai dòng thời gian nhiệm vụ (bay số 8 trước khi mất GNSS) | `LESSONS.jsonl` | vừa | Giám đốc | đóng | 1 | đã đính chính theo PLAN_v5 §4.1 |

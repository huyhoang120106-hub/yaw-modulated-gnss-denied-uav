# Bảng việc công ty agent (giám đốc cập nhật; skill `giam-doc`)

| id | việc | người làm | trạng thái | đầu ra | ghi chú |
|---|---|---|---|---|---|
| C1 | Stage GH: 525 chuyến sơ bộ trên GitHub, so 6 bảng với MATLAB của user | Vận hành (giám đốc theo dõi) | đang làm | `staged/env/GH.md` | run 47549788985; tiêu chí `GH_criteria.md` |
| C2 | Báo cáo GH cho user | Phân tích → Kiểm định → giám đốc | chờ | tin nhắn + `GH.md` | sau C1 |
| C3 | Nếu GH PASS: RN đầy đủ 5250 chuyến trên GitHub (`summaryrn` → 6 CSV) | Vận hành | chờ | 6 CSV | user đã chuyển việc chạy sang GitHub; nparts 40 |
| C4 | Đánh giá RN (`rn_eval.py`, `e2_theory_eval.py`) theo `RN_criteria.md` | Phân tích → Kiểm định | chờ | `staged/env/RN.md` | sau C3 |
| C5 | QS đúng nhánh (r.mis.mr) trên file r4 | Kỹ thuật → Lập trình → Phân tích | chờ | phụ lục QS | sau C3 |
| C6 | Hướng ở dung sai thực tế ±5 m (W10, vượt khoảng mất GNSS ngắn, dữ liệu gió ngoài) | Nghiên cứu (+ Tài liệu) | chờ user | đề xuất có phương án | điểm quyết định: user + thầy |
| C7 | Nguồn cho sigma GNSS 1.5 m (đang ASSUMPTION) | Tài liệu | chờ | nguồn hoặc khoảng quét | |
| C8 | Cổng 3D S5 (5a) | Kỹ thuật | chờ | theo `S5_port_plan_draft.md` | task #3 |

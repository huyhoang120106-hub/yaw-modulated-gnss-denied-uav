# Sổ lỗi (Phòng Kiểm lỗi giữ; quy trình: `NOI_QUY.md` mục 4)

Trạng thái: mở → đang sửa → chờ kiểm lại → đóng (hoặc → báo user sau 3 vòng).

| mã | ngày | mô tả | tái tạo (lệnh / file) | mức | phòng sửa | trạng thái | vòng | ghi chú |
|---|---|---|---|---|---|---|---|---|
| L1 | 2026-12-05 | QS/QS2 đọc nhánh không quay về `r.mis.S0` thay vì nhiệm vụ đã bay `r.mis.mr` (leg 'nm') | `experiments/p2/qs_diag.m` dòng 29 | vừa | Kỹ thuật | mở | 0 | đã có phụ lục QS2; sửa khi chạy lại QS trên file r4 (C5) |
| L2 | 2026-12-05 | Báo user sai dòng thời gian nhiệm vụ (bay số 8 trước khi mất GNSS) | `LESSONS.jsonl` | vừa | Giám đốc | đóng | 1 | đã đính chính theo PLAN_v5 §4.1 |
| L3 | 2026-12-05 | `ci/gh_sim.sh fetch` hỏng file zip: tải nhị phân qua `$(...)` làm mất byte null, unzip báo không phải zip | `ci/gh_sim.sh fetch 47549788985 <dir>` | vừa | Kỹ thuật (giám đốc viết helper) | đóng | 1 | tải thẳng vào file, có thử lại; kiểm lại: fetch cùng lệnh ra đủ 9 file (ci_summary.md, ci_flights.csv, 6 bảng) |
| L4 | 2026-12-06 | Giám đốc tự đẩy yêu cầu chạy RN 5250 khi user chỉ nói "hiểu rồi" (RN đang bị user dừng) | commit ee1863b, run 47610993997 | nặng | Giám đốc | đóng | 1 | đã hủy run, revert bằng [skip ci]; quy tắc mới trong gh-sim §1: chỉ chạy khi user gọi đúng tên lượt chạy |
| L5 | 2026-12-06 | Giám đốc báo user crocoll2014 (ION GNSS+) trùng crocoll2014navi; thật ra là hai bài khác (tên khác, bài sau thêm ước lượng tham số trong chuyến bay) | `refs/references.bib` hai mục | nhẹ | Giám đốc | đóng | 1 | đã đính chính với user; ghi rõ trong note của bib |
| L6 | 2026-12-13 | Độ dài chặng bay cuối: `NM_criteria.md:32` ghi 300 s, code 2D RN bay 600 s (`env_run.m:52` horizon 600 → `wpn_simulate.m:2309`) | `grep -n horizon experiments/p2/env_run.m analysis/staged/env/NM_criteria.md` | vừa | Nghiên cứu (văn bản) | mở | 0 | 3D theo 600 s như code; sửa văn bản NM_criteria; kiểm trên bảng RN rằng mọi chuyến vượt W 20/50 trước 300 s |
| L7 | 2026-12-13 | Bản nháp S5 (`S5_port_plan_draft.md`) sai nhiều số dòng và ghi thiếu rung trục z (đã có `vib_real3.csv`) | xem `S5_design.md` §9 | nhẹ | Kỹ thuật (bản nháp) | đóng | 1 | bản thiết kế S5 thay bản nháp, số dòng đã kiểm lại |
| L8 | 2026-12-13 | Test T-W/T-S không bắt được 5 lỗi cài cố ý: giá trị `zv`, gió đứng `p3n_wind_at` dòng 3, chọn xe rung, vùng giữ mẫu cuối, chốt split | trưởng phòng Kỹ thuật, bản cài lỗi ở scratchpad m/ r1–r5 (sed trong báo cáo duyệt) | vừa | Kỹ thuật (test) | đóng | 1 | FIX-1 (05d6fb7): 13 đột biến (zv ×4, gió đứng, xe/offset/quấn rung, giữ mẫu cuối ×3, chốt split ×2) đều làm test FAIL; đột biến Mt chỉ khử vòng tròn (hai nguồn hiện bằng nhau) |

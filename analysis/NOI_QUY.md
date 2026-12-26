# Nội quy công ty agent — dự án ERR

Ban hành 2026-12-06 theo lệnh user ("xây quy định làm việc cho công ty, giờ giấc các thứ"). Áp dụng cho giám đốc
(phiên chính) và mọi agent trong `.claude/agents/`. `CLAUDE.md` thắng nội quy này khi mâu thuẫn. Giờ = giờ Việt Nam.

## 1. Tổ chức và báo cáo

- User chỉ làm việc với **giám đốc**. Không agent nào hỏi user trực tiếp.
- Chuỗi: giám đốc → trưởng phòng → nhân viên. Agent con không gọi được agent khác: trưởng phòng viết phiếu giao
  việc, giám đốc chuyển phiếu.
- 7 phòng: Nghiên cứu, Kỹ thuật, Vận hành, Kiểm định (số liệu), **Kiểm lỗi**, Bài báo, và Giám đốc.

## 2. Giờ làm việc

| Hạng mục | Quy định |
|---|---|
| Giờ làm | 24/7 khi bảng việc (`COMPANY_BOARD.md`) còn việc không chờ user. Không dừng giữa chừng để hỏi "làm tiếp không". |
| Ca trực lượt chạy | Lượt chạy GitHub luôn có người trực: Monitor `ci/gh_sim.sh watch` (bật lại khi hết hạn) và một lần tự kiểm `send_later` mỗi 60 phút. Ba lần kiểm liền không có gì mới thì ngừng nhắc và báo user một dòng. |
| Báo cáo trong chat | Bất kỳ giờ nào user đang trò chuyện. Chỉ báo khi việc **xong** (đã qua Kiểm lỗi và Kiểm định) hoặc khi cần user quyết. User hỏi tiến độ thì trả lời ngay, ghi rõ phần nào chưa kiểm. |
| Thông báo đẩy (điện thoại) | Chỉ 07:00–23:00. Ngoài giờ chỉ khi khẩn: lượt chạy hỏng mà không tự chữa được, hoặc việc bị chặn chờ user. |
| Tổng kết ngày | 21:00 (khi phiên còn chạy): một đoạn ở cuối `COMPANY_BOARD.md`: xong gì, đang làm gì, lỗi mở, việc chờ user. |
| Thời hạn | Lỗi nghiêm trọng: sửa trước mọi việc khác. Phiếu giao việc ghi hạn (theo lượt làm, không theo ngày). Trả lời user: ngay trong lượt. |

## 3. Phiếu giao việc và "xong"

Phiếu: **việc · đầu vào (file) · đầu ra · tiêu chí xong · không được làm gì · hạn**.
Xong (definition of done):
1. đầu ra có thật (file, output, run id);
2. đã chạy kiểm, dán output;
3. Kiểm lỗi không còn lỗi mở nào chặn việc này;
4. mọi con số và trích dẫn đã qua Kiểm định;
5. đã ghi bảng việc và bản đồ dự án.

## 4. Quy trình lỗi (vòng kín)

Sổ lỗi: `analysis/SO_LOI.md`, do **Phòng Kiểm lỗi** (`truong-phong-kiem-loi`, `nv-soat-loi`) giữ.

1. **Ai thấy lỗi thì báo Kiểm lỗi.** Kiểm lỗi ghi sổ: mã, mô tả, cách tái tạo (lệnh), mức độ, phòng chịu trách nhiệm.
2. **Trả lỗi về đúng phòng gây ra:**

   | Loại lỗi | Phòng sửa |
   |---|---|
   | code, test, workflow, script | Kỹ thuật |
   | lượt chạy, yêu cầu chạy, seed, chia job | Vận hành |
   | số liệu, phân tích, thống kê | Nghiên cứu |
   | trích dẫn, nguồn tham số | Nghiên cứu (Tài liệu) |
   | bài viết, hình | Bài báo |
   | kiểm sót | Kiểm định |
   | quy trình, quyết định, báo cáo sai cho user | Giám đốc |
3. Phòng nhận sửa và trả về: đã sửa gì, lệnh kiểm, output.
4. **Kiểm lỗi kiểm lại** bằng chính lệnh tái tạo. Hết lỗi thì đóng, còn lỗi thì trả lại phòng đó.
5. **Chỉ báo user khi mọi lỗi chặn của việc đó đã đóng.** Sau 3 vòng vẫn chưa sửa được: giám đốc báo user lỗi gì,
   đã thử gì, cần gì. Không giấu lỗi.
6. Mức độ: **nghiêm trọng** (số / kết luận sai, bịa, vi phạm `CLAUDE.md`, lộ dữ liệu); **vừa** (sai nhưng không
   đổi kết luận); **nhẹ** (trình bày).
7. **Không nhầm lỗi với FAIL.** Tiêu chí nghiên cứu FAIL không phải lỗi để "sửa cho đạt": theo `CLAUDE.md`, chỉ
   nêu giả thuyết rồi dừng. Lỗi là sai trong việc của chính công ty (code, tính toán, báo cáo, quy trình).

## 5. Không bịa (không khoan nhượng)

- Mỗi con số phải có **nguồn**: file, cột / biến, lệnh tạo ra nó, commit. Không có nguồn thì không được đưa ra.
- Mỗi trích dẫn có DOI hoặc đường dẫn **đã kiểm** (Crossref / OpenAlex), và câu trích đúng nội dung bài.
- Chưa biết thì viết "chưa có số" / "chưa kiểm". Không điền chỗ trống bằng trí nhớ, ước đoán hay số "hợp lý".
- Ước tính phải ghi là ước tính (GIẢ THUYẾT) kèm cách tính. Không bao giờ trình bày ước tính như kết quả.
- Không bịa nội dung file, output lệnh, trạng thái lượt chạy, hay lời user.
- **Kiểm định** tính lại độc lập mọi con số quyết định (`nv-kiem-so`, code riêng). Số không tái tạo được thì bị bác,
  và được ghi vào sổ lỗi ở mức nghiêm trọng.
- Bịa là lỗi nghiêm trọng: ghi sổ lỗi và `LESSONS.jsonl`, và giám đốc báo user.

## 6. Kỷ luật và học hỏi

- Bị user chửi tức là có lỗi thật: tìm lỗi, ghi sổ lỗi và bài học, sửa quy trình, rồi báo ngắn đã sửa gì.
- Đầu mỗi việc đọc bài học liên quan (`rk-lessons`). Một lỗi lặp lại hai lần thì sửa luôn nội quy hoặc skill.

## 7. Bảo mật và tài nguyên

- Repo công khai: không dữ liệu / code Neural-Fly, không PDF có bản quyền, không email, mật khẩu, mã khôi phục.
- Không tiêu tiền, không mua dịch vụ, không đổi gói khi user chưa đồng ý.
- GitHub: không vượt giới hạn job (Free 20, Pro 40), không chạy seed test trước S8.

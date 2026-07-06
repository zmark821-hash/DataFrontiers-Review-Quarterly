-- ============================================================
-- DataFrontiers Review Quarterly -- Tests (final)
-- Positive + Negative tests cho schema, views, routines, triggers.
-- Chạy sau toàn bộ 01-07. Một số lệnh MONG ĐỢI báo lỗi (đã ghi rõ).
-- ============================================================
USE datafrontiers_db;

-- ------------------------------------------------------------
-- NHÓM A: Schema constraints (kế thừa từ giữa kỳ)
-- ------------------------------------------------------------

-- A1. UNIQUE violation trên issue (NEG) — kỳ vọng ERROR 1062
-- INSERT INTO issue (term, year, volume, issue_number) VALUES ('Spring',2026,12,1);

-- A2. CHECK violation trên submission_author.author_order (NEG) — kỳ vọng ERROR 3819
-- INSERT INTO submission_author (submission_id, author_id, author_order) VALUES (1, 3, 0);

-- A3. FK RESTRICT — xóa author còn bài (NEG) — kỳ vọng ERROR 1451
-- DELETE FROM author WHERE author_id = 2;

-- ------------------------------------------------------------
-- NHÓM B: Trigger (kế thừa)
-- ------------------------------------------------------------

-- B1 (NEG) BR07: xóa domain cuối cùng của reviewer 1 (reviewer 1 chỉ có domain_id=1)
-- DELETE FROM reviewer_domain WHERE reviewer_id = 1 AND domain_id = 1;
-- Kỳ vọng: ERROR 45000 'BR07: Phai co it nhat 1 linh vuc.'

-- B2 (NEG) BR09 before: submission 3 chỉ có 1 reviewer, thử chuyển 'under review'
-- UPDATE submission SET status = 'under review' WHERE submission_id = 3;
-- Kỳ vọng: ERROR 45000 'BR09: Can >= 3 chuyen gia.'

-- B3 (NEG) BR09 after: submission 1 đang 'under review' với đúng 3 reviewer,
-- thử xóa bớt 1 reviewer
-- DELETE FROM review_assignment WHERE submission_id = 1 AND reviewer_id = 3;
-- Kỳ vọng: ERROR 45000 'BR09: Khong the rut; can duy tri >= 3.'

-- B4 (NEG) GĐ-01: thêm author dùng email đã có ở reviewer
-- INSERT INTO author (full_name, mailing_address, email, affiliation)
-- VALUES ('Fake Person', 'N/A', 'john.doe@uni.edu', 'N/A');
-- Kỳ vọng: ERROR 45000 'GD01: Email da dung boi Reviewer.'

-- B5 (NEG) BR03: xóa tác giả cuối cùng của submission 3 (chỉ có 1 tác giả: Lovelace)
-- DELETE FROM submission_author WHERE submission_id = 3 AND author_id = 3;
-- Kỳ vọng: ERROR 45000 'BR03: Phai co it nhat 1 tac gia.'

-- ------------------------------------------------------------
-- NHÓM C: Trigger audit (CH02 — MỚI cuối kỳ)
-- ------------------------------------------------------------

-- C1 (POS) UPDATE status hợp lệ -> tạo đúng 1 dòng audit với old/new values đúng
SELECT COUNT(*) AS audit_rows_before FROM submission_audit;

UPDATE submission
   SET status = 'rejected'
 WHERE submission_id = 3;
-- (submission 3 chỉ có 1 reviewer nên không đủ điều kiện 'under review';
--  chuyển sang 'rejected' hợp lệ và không bị trigger BR09 chặn)

SELECT COUNT(*) AS audit_rows_after FROM submission_audit;
-- Kỳ vọng: audit_rows_after = audit_rows_before + 1

SELECT * FROM submission_audit WHERE submission_id = 3 ORDER BY audit_id DESC LIMIT 1;
-- Kỳ vọng: old_status='received' (hoặc trạng thái trước đó), new_status='rejected'

-- C2 (POS) No-op update (giá trị không đổi) -> KHÔNG tạo audit noise
SELECT COUNT(*) AS audit_rows_before_noop FROM submission_audit;

UPDATE submission
   SET status = status  -- không đổi giá trị
 WHERE submission_id = 3;

SELECT COUNT(*) AS audit_rows_after_noop FROM submission_audit;
-- Kỳ vọng: audit_rows_after_noop = audit_rows_before_noop (không tăng)

-- ------------------------------------------------------------
-- NHÓM D: Views
-- ------------------------------------------------------------

-- D1 (POS) vw_submission_review_status phản ánh đúng base tables
SELECT * FROM vw_submission_review_status ORDER BY submission_id;
-- Kỳ vọng: submission_id=1 có assigned_reviewer_count=3, br09_status='OK (>=3)'
--          submission_id=4 có assigned_reviewer_count=0, br09_status='THIEU'

-- D2 (POS) vw_reviewer_workload
SELECT * FROM vw_reviewer_workload ORDER BY reviewer_id;
-- Kỳ vọng: reviewer_id=1 có total_assigned=2 (submission 1 và 2)

-- ------------------------------------------------------------
-- NHÓM E: Function
-- ------------------------------------------------------------

-- E1 (POS) submission 2 đã có đủ 3 phản hồi
SELECT fn_submission_avg_score(2) AS avg_score_sub2;
-- Kỳ vọng: giá trị DECIMAL ~ (8+7.67+8+8)/... khác NULL

-- E2 (POS) submission 1 chưa có phản hồi nào -> NULL
SELECT fn_submission_avg_score(1) AS avg_score_sub1;
-- Kỳ vọng: NULL

-- E3 (POS) submission không tồn tại -> NULL (theo thiết kế, không lỗi)
SELECT fn_submission_avg_score(999) AS avg_score_invalid;
-- Kỳ vọng: NULL

-- ------------------------------------------------------------
-- NHÓM F: Stored procedures
-- ------------------------------------------------------------

-- F1 (POS) Gán reviewer 5 cho submission 4 (hợp lệ)
CALL sp_assign_reviewer(4, 5, '2026-02-05');
SELECT * FROM review_assignment WHERE submission_id = 4;
-- Kỳ vọng: 1 dòng mới (4, 5, ...)

-- F2 (NEG) Gán trùng — reviewer 5 đã được gán cho submission 4 ở F1
-- CALL sp_assign_reviewer(4, 5, '2026-02-06');
-- Kỳ vọng: ERROR 45000 'sp_assign_reviewer: reviewer da duoc gan cho bai nay roi.'

-- F3 (NEG) Submission không tồn tại
-- CALL sp_assign_reviewer(9999, 1, '2026-02-06');
-- Kỳ vọng: ERROR 45000 'sp_assign_reviewer: submission khong ton tai.'

-- F4 (NEG) Reviewer không tồn tại
-- CALL sp_assign_reviewer(1, 9999, '2026-02-06');
-- Kỳ vọng: ERROR 45000 'sp_assign_reviewer: reviewer khong ton tai.'

-- F5 (POS) sp_publish_issue — kế thừa giữ nguyên logic BR16
-- Gán submission 2 đã 'scheduled' vào issue 1 (đã làm ở seed data)
CALL sp_publish_issue(1, '2026-03-31');

SELECT issue_id, publication_date FROM issue WHERE issue_id = 1;
-- Kỳ vọng: publication_date = '2026-03-31'

SELECT submission_id, status FROM submission WHERE issue_id = 1;
-- Kỳ vọng: submission 2 có status = 'published'

-- Kiểm tra rollback không để partial data: vì transaction chỉ có 2
-- UPDATE đơn giản trên PK cố định, cách kiểm chứng rollback thực tế
-- là buộc lỗi giữa chừng (ví dụ FK vi phạm) trong môi trường test
-- riêng — không đưa vào seed chính để tránh làm bẩn dữ liệu demo.

-- ------------------------------------------------------------
-- NHÓM G: Administration (least privilege) — xem chi tiết ở
-- 08_admin_backup.md; test được thực hiện bằng cách đăng nhập
-- với user 'editor_reporter'@'localhost' rồi thử SELECT (thành
-- công) và INSERT (bị từ chối).
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- Cleanup notes:
--  - Các câu lệnh NEG được comment sẵn (--) để script chạy hết
--    KHÔNG dừng giữa chừng khi chạy tuần tự bằng mysql client.
--    Người chấm có thể bỏ comment từng câu để chạy test âm tính
--    một cách độc lập và quan sát đúng error message.
--  - Sau khi chạy F1, review_assignment có thêm 1 dòng (4,5,...).
--    Nếu cần chạy lại toàn bộ script sạch, hãy chạy lại từ đầu
--    01_schema.sql (DROP DATABASE IF EXISTS ... ở đầu file).
-- ------------------------------------------------------------

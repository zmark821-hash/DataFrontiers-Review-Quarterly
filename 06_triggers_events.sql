-- ============================================================
-- DataFrontiers Review Quarterly -- Triggers & Events (final)
-- Chạy sau 01_schema.sql. Bao gồm 6 trigger kế thừa từ giữa kỳ
-- và 1 audit trigger mới (CH02) + 1 event mẫu (disabled).
-- ============================================================
USE datafrontiers_db;

-- ---------- Dọn trigger cũ nếu chạy lại script ----------
DROP TRIGGER IF EXISTS trg_author_cross_email;
DROP TRIGGER IF EXISTS trg_reviewer_cross_email;
DROP TRIGGER IF EXISTS trg_min_author_before_delete;
DROP TRIGGER IF EXISTS trg_min_domain_before_delete;
DROP TRIGGER IF EXISTS trg_check_reviewers_before_status;
DROP TRIGGER IF EXISTS trg_protect_min_reviewers_after_delete;
DROP TRIGGER IF EXISTS trg_au_submission_audit;

DELIMITER //

-- ------------------------------------------------------------
-- TRIGGER 1 (GĐ-01) - Kiểm tra email chéo khi thêm AUTHOR:
-- không cho phép email đã tồn tại bên REVIEWER (double-blind).
-- ------------------------------------------------------------
CREATE TRIGGER trg_author_cross_email
BEFORE INSERT ON author
FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM reviewer WHERE email = NEW.email) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'GD01: Email da dung boi Reviewer.';
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 2 (GĐ-01) - Kiểm tra email chéo khi thêm REVIEWER.
-- ------------------------------------------------------------
CREATE TRIGGER trg_reviewer_cross_email
BEFORE INSERT ON reviewer
FOR EACH ROW
BEGIN
  IF EXISTS (SELECT 1 FROM author WHERE email = NEW.email) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'GD01: Email da dung boi Author.';
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 3 (BR03) - Bài nộp phải có ít nhất 1 tác giả: chặn
-- xóa dòng cuối cùng trong SUBMISSION_AUTHOR của một submission.
-- ------------------------------------------------------------
CREATE TRIGGER trg_min_author_before_delete
BEFORE DELETE ON submission_author
FOR EACH ROW
BEGIN
  DECLARE cnt INT;
  SELECT COUNT(*) INTO cnt
    FROM submission_author
   WHERE submission_id = OLD.submission_id;

  IF cnt <= 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'BR03: Phai co it nhat 1 tac gia.';
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 4 (BR07) - Chuyên gia phải có ít nhất 1 lĩnh vực.
-- ------------------------------------------------------------
CREATE TRIGGER trg_min_domain_before_delete
BEFORE DELETE ON reviewer_domain
FOR EACH ROW
BEGIN
  DECLARE cnt INT;
  SELECT COUNT(*) INTO cnt
    FROM reviewer_domain
   WHERE reviewer_id = OLD.reviewer_id;

  IF cnt <= 1 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'BR07: Phai co it nhat 1 linh vuc.';
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 5 (BR09 - before) - Khi chuyển status sang
-- 'under review', phải có >= 3 reviewer đã gán.
-- ------------------------------------------------------------
CREATE TRIGGER trg_check_reviewers_before_status
BEFORE UPDATE ON submission
FOR EACH ROW
BEGIN
  DECLARE rev_count INT;

  IF NEW.status = 'under review' AND OLD.status != 'under review' THEN
    SELECT COUNT(*) INTO rev_count
      FROM review_assignment
     WHERE submission_id = NEW.submission_id;

    IF rev_count < 3 THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'BR09: Can >= 3 chuyen gia.';
    END IF;
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 6 (BR09 - after) - Không cho rút reviewer xuống dưới
-- 3 khi bài đang ở trạng thái 'under review'.
-- ------------------------------------------------------------
CREATE TRIGGER trg_protect_min_reviewers_after_delete
AFTER DELETE ON review_assignment
FOR EACH ROW
BEGIN
  DECLARE sub_status VARCHAR(20);
  DECLARE rev_count INT;

  SELECT status INTO sub_status
    FROM submission WHERE submission_id = OLD.submission_id;

  SELECT COUNT(*) INTO rev_count
    FROM review_assignment
   WHERE submission_id = OLD.submission_id;

  IF sub_status = 'under review' AND rev_count < 3 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'BR09: Khong the rut; can duy tri >= 3.';
  END IF;
END //

-- ------------------------------------------------------------
-- TRIGGER 7 (CH02 - MỚI ở cuối kỳ) - Audit thay đổi status hoặc
-- accepted_date của SUBMISSION. Chỉ ghi audit khi có thay đổi
-- thực sự (dùng <=> để so sánh an toàn với NULL), tránh audit
-- noise khi UPDATE không đổi giá trị.
-- ------------------------------------------------------------
CREATE TRIGGER trg_au_submission_audit
AFTER UPDATE ON submission
FOR EACH ROW
BEGIN
  IF NOT (OLD.status <=> NEW.status)
     OR NOT (OLD.accepted_date <=> NEW.accepted_date) THEN
    INSERT INTO submission_audit (
      submission_id, old_status, new_status,
      old_accepted_date, new_accepted_date, changed_by
    )
    VALUES (
      NEW.submission_id, OLD.status, NEW.status,
      OLD.accepted_date, NEW.accepted_date, USER()
    );
  END IF;
END //

DELIMITER ;

-- ------------------------------------------------------------
-- EVENT (mẫu, DISABLED theo mặc định vì đây là môi trường lab)
-- Dọn các bản ghi audit cũ hơn 180 ngày để tránh phình bảng.
-- KHÔNG bật Event Scheduler trên server dùng chung chỉ để demo.
-- Nếu muốn kích hoạt để test cục bộ:
--   SET GLOBAL event_scheduler = ON;
--   ALTER EVENT ev_cleanup_old_submission_audit ENABLE;
-- ------------------------------------------------------------
DROP EVENT IF EXISTS ev_cleanup_old_submission_audit;

CREATE EVENT ev_cleanup_old_submission_audit
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP + INTERVAL 1 DAY
ON COMPLETION PRESERVE
DISABLE
DO
  DELETE FROM submission_audit
   WHERE changed_at < CURRENT_TIMESTAMP - INTERVAL 180 DAY;

-- ------------------------------------------------------------
-- Test / cleanup cho trigger audit (chạy sau khi có seed data):
-- UPDATE submission SET status = 'under review' WHERE submission_id = 1;
-- SELECT * FROM submission_audit ORDER BY audit_id;
-- ------------------------------------------------------------

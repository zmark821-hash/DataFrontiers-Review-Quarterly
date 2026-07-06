-- ============================================================
-- DataFrontiers Review Quarterly -- Routines (final)
-- 2 stored procedures + 1 stored function.
-- Chạy sau 01_schema.sql (không phụ thuộc seed data).
-- ============================================================
USE datafrontiers_db;

-- ------------------------------------------------------------
-- FUNCTION: fn_submission_avg_score
-- Trả về điểm trung bình của 4 tiêu chí (relevance, clarity,
-- methodology, contribution) trên toàn bộ reviewer đã phản hồi
-- cho một submission. NULL nếu chưa có phản hồi nào.
-- READS SQL DATA vì chỉ đọc, không ghi.
-- ------------------------------------------------------------
DROP FUNCTION IF EXISTS fn_submission_avg_score;

DELIMITER //
CREATE FUNCTION fn_submission_avg_score(p_submission_id INT)
RETURNS DECIMAL(4,2)
READS SQL DATA
BEGIN
  DECLARE v_avg DECIMAL(4,2) DEFAULT NULL;

  SELECT AVG(
           (COALESCE(relevance_score,0) + COALESCE(clarity_score,0)
            + COALESCE(methodology_score,0) + COALESCE(contribution_score,0)) / 4.0
         )
    INTO v_avg
    FROM review_assignment
   WHERE submission_id = p_submission_id
     AND response_date IS NOT NULL;

  RETURN v_avg;
END //
DELIMITER ;

-- Test:
-- SELECT fn_submission_avg_score(2);  -- có 3 phản hồi -> trả về giá trị
-- SELECT fn_submission_avg_score(1);  -- chưa có phản hồi -> NULL
-- SELECT fn_submission_avg_score(999);-- không tồn tại -> NULL


-- ------------------------------------------------------------
-- PROCEDURE 1: sp_assign_reviewer
-- Thao tác nghiệp vụ có DML/validation: gán một reviewer cho
-- một submission, có kiểm tra:
--  - submission và reviewer tồn tại;
--  - reviewer chưa được gán cho submission này (tránh trùng PK
--    một cách có thông báo rõ ràng thay vì lỗi FK/PK khô khan);
--  - submission chưa ở trạng thái published/rejected (không còn
--    hợp lý để thêm reviewer mới).
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_assign_reviewer;

DELIMITER //
CREATE PROCEDURE sp_assign_reviewer(
  IN p_submission_id INT,
  IN p_reviewer_id   INT,
  IN p_sent_date     DATE
)
BEGIN
  DECLARE v_sub_exists  INT DEFAULT 0;
  DECLARE v_rev_exists  INT DEFAULT 0;
  DECLARE v_dup_exists  INT DEFAULT 0;
  DECLARE v_status      VARCHAR(20);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  SELECT COUNT(*), MAX(status) INTO v_sub_exists, v_status
    FROM submission WHERE submission_id = p_submission_id;

  IF v_sub_exists = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'sp_assign_reviewer: submission khong ton tai.';
  END IF;

  IF v_status IN ('published','rejected') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'sp_assign_reviewer: khong the gan reviewer cho bai da published/rejected.';
  END IF;

  SELECT COUNT(*) INTO v_rev_exists
    FROM reviewer WHERE reviewer_id = p_reviewer_id;

  IF v_rev_exists = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'sp_assign_reviewer: reviewer khong ton tai.';
  END IF;

  SELECT COUNT(*) INTO v_dup_exists
    FROM review_assignment
   WHERE submission_id = p_submission_id AND reviewer_id = p_reviewer_id;

  IF v_dup_exists > 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'sp_assign_reviewer: reviewer da duoc gan cho bai nay roi.';
  END IF;

  INSERT INTO review_assignment (submission_id, reviewer_id, sent_date)
  VALUES (p_submission_id, p_reviewer_id, p_sent_date);

  COMMIT;
END //
DELIMITER ;

-- Test:
-- CALL sp_assign_reviewer(3, 4, '2026-02-01');           -- thành công
-- CALL sp_assign_reviewer(3, 4, '2026-02-01');           -- lỗi: đã gán
-- CALL sp_assign_reviewer(999, 1, '2026-02-01');         -- lỗi: submission không tồn tại


-- ------------------------------------------------------------
-- PROCEDURE 2: sp_publish_issue (kế thừa từ giữa kỳ, giữ nguyên
-- logic Atomicity cho BR16 - cập nhật thêm EXIT HANDLER rõ ràng)
-- Cập nhật ngày phát hành và chuyển toàn bộ bài 'scheduled' của
-- issue đó sang 'published', đảm bảo trọn vẹn giao dịch.
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_publish_issue;

DELIMITER //
CREATE PROCEDURE sp_publish_issue(
  IN p_issue_id INT,
  IN p_pub_date DATE
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  UPDATE issue
     SET publication_date = p_pub_date
   WHERE issue_id = p_issue_id;

  UPDATE submission
     SET status = 'published'
   WHERE issue_id = p_issue_id AND status = 'scheduled';

  COMMIT;
END //
DELIMITER ;

-- Test:
-- CALL sp_publish_issue(1, '2026-03-31');
-- SELECT status FROM submission WHERE issue_id = 1;  -- 'published'

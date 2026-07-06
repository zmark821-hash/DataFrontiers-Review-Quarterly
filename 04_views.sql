-- ============================================================
-- DataFrontiers Review Quarterly -- Views (final)
-- Chạy sau 02_seed_data.sql (hoặc trên schema đã có dữ liệu).
-- ============================================================
USE datafrontiers_db;

-- ------------------------------------------------------------
-- VIEW 1: vw_submission_review_status
-- Mục đích: cho biên tập viên xem nhanh tiến độ phản biện của
-- từng bài nộp - số reviewer đã gán, số đã phản hồi, có đủ BR09
-- (>=3) hay chưa. Dùng JOIN + aggregation.
-- Audience: Editor dashboard.
-- Base tables: submission, review_assignment.
-- Khả năng update: CHỈ DÙNG ĐỂ REPORTING (có GROUP BY/aggregate
-- nên không updatable qua view).
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_submission_review_status AS
SELECT
    s.submission_id,
    s.title,
    s.status,
    s.received_date,
    s.review_deadline,
    COUNT(ra.reviewer_id)                                   AS assigned_reviewer_count,
    SUM(CASE WHEN ra.response_date IS NOT NULL THEN 1 ELSE 0 END) AS responded_count,
    CASE WHEN COUNT(ra.reviewer_id) >= 3 THEN 'OK (>=3)' ELSE 'THIEU' END AS br09_status
FROM submission AS s
LEFT JOIN review_assignment AS ra
    ON ra.submission_id = s.submission_id
GROUP BY s.submission_id, s.title, s.status, s.received_date, s.review_deadline;

-- Test:
SELECT * FROM vw_submission_review_status ORDER BY submission_id;

-- ------------------------------------------------------------
-- VIEW 2: vw_reviewer_workload
-- Mục đích: cho biên tập viên xem tải công việc hiện tại của
-- từng chuyên gia phản biện (số bài đã nhận, số bài chưa phản
-- hồi) để phân công công bằng. Dùng JOIN + aggregation +
-- derived calculation.
-- Audience: Editor / assignment planning.
-- Base tables: reviewer, review_assignment.
-- Khả năng update: CHỈ DÙNG ĐỂ REPORTING (aggregate).
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_reviewer_workload AS
SELECT
    r.reviewer_id,
    r.full_name,
    r.affiliation,
    COUNT(ra.submission_id)                                        AS total_assigned,
    SUM(CASE WHEN ra.response_date IS NULL THEN 1 ELSE 0 END)      AS pending_count,
    SUM(CASE WHEN ra.response_date IS NOT NULL THEN 1 ELSE 0 END)  AS completed_count
FROM reviewer AS r
LEFT JOIN review_assignment AS ra
    ON ra.reviewer_id = r.reviewer_id
GROUP BY r.reviewer_id, r.full_name, r.affiliation;

-- Test:
SELECT *
FROM vw_reviewer_workload
ORDER BY pending_count DESC, total_assigned DESC;

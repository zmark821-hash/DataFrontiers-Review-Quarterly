-- ============================================================
-- DataFrontiers Review Quarterly -- Business Query Pack (final)
-- Q01-Q08. Chạy sau 02_seed_data.sql, 04_views.sql, 05_routines.sql.
-- ============================================================
USE datafrontiers_db;

-- ------------------------------------------------------------
-- Q01: Filter + ORDER BY trên một bảng.
-- Business question: Liệt kê các bài nộp đang ở trạng thái
-- 'received' (chưa xử lý), sắp theo ngày nhận cũ nhất trước, để
-- biên tập viên xử lý theo thứ tự ưu tiên (FIFO).
-- Input: status = 'received'.
-- Expected result: các cột submission_id, title, received_date;
-- số dòng = số bài chưa qua xử lý.
-- Performance note: hỗ trợ bởi idx_sub_status_date (status, received_date).
-- ------------------------------------------------------------
SELECT submission_id, title, received_date
FROM submission
WHERE status = 'received'
ORDER BY received_date ASC;


-- ------------------------------------------------------------
-- Q02: INNER JOIN >= 3 bảng.
-- Business question: Với mỗi bài đang được phản biện (ENROLLED-
-- style status = 'under review'), ai là chuyên gia phụ trách và
-- họ thuộc lĩnh vực nào?
-- Input: status = 'under review'.
-- SQL technique: INNER JOIN 4 bảng (submission, review_assignment,
-- reviewer, reviewer_domain, domain).
-- Expected result: mỗi dòng là (bài, chuyên gia, lĩnh vực).
-- Performance note: join key reviewer_id/submission_id là PK/FK
-- đã được index tự động (PK, composite PK).
-- ------------------------------------------------------------
SELECT s.title,
       r.full_name AS reviewer_name,
       d.domain_code,
       d.description AS domain_description
FROM submission AS s
JOIN review_assignment AS ra ON ra.submission_id = s.submission_id
JOIN reviewer AS r            ON r.reviewer_id = ra.reviewer_id
JOIN reviewer_domain AS rd    ON rd.reviewer_id = r.reviewer_id
JOIN domain AS d               ON d.domain_id = rd.domain_id
WHERE s.status = 'under review'
ORDER BY s.title, r.full_name, d.domain_code;


-- ------------------------------------------------------------
-- Q03: LEFT JOIN / tìm dữ liệu thiếu.
-- Business question: Những bài nộp nào chưa được phân công
-- reviewer nào (cần biên tập viên xử lý gấp)?
-- Input: không có.
-- SQL technique: LEFT JOIN + IS NULL.
-- Expected result: các bài không có dòng trong review_assignment.
-- ------------------------------------------------------------
SELECT s.submission_id, s.title, s.status, s.received_date
FROM submission AS s
LEFT JOIN review_assignment AS ra ON ra.submission_id = s.submission_id
WHERE ra.submission_id IS NULL;


-- ------------------------------------------------------------
-- Q04: GROUP BY + HAVING.
-- Business question: Những chuyên gia nào đang xử lý từ 2 bài
-- phản biện trở lên (để cân nhắc phân bổ lại tải công việc)?
-- Input: ngưỡng = 2.
-- SQL technique: GROUP BY + HAVING.
-- Expected result: reviewer_id, full_name, số bài >= 2.
-- ------------------------------------------------------------
SELECT r.reviewer_id, r.full_name, COUNT(ra.submission_id) AS assigned_count
FROM reviewer AS r
JOIN review_assignment AS ra ON ra.reviewer_id = r.reviewer_id
GROUP BY r.reviewer_id, r.full_name
HAVING COUNT(ra.submission_id) >= 2
ORDER BY assigned_count DESC;


-- ------------------------------------------------------------
-- Q05: Subquery / EXISTS - NOT EXISTS.
-- Business question: Chuyên gia nào chưa từng được phân công
-- phản biện bài nào (còn "rảnh" hoàn toàn, có thể ưu tiên gán)?
-- Input: không có.
-- SQL technique: NOT EXISTS.
-- Expected result: reviewer chưa có bản ghi trong review_assignment.
-- ------------------------------------------------------------
SELECT r.reviewer_id, r.full_name, r.affiliation
FROM reviewer AS r
WHERE NOT EXISTS (
    SELECT 1
    FROM review_assignment AS ra
    WHERE ra.reviewer_id = r.reviewer_id
);


-- ------------------------------------------------------------
-- Q06: CTE hoặc derived table.
-- Business question: Với mỗi bài, tính điểm trung bình 4 tiêu
-- chí trên các reviewer đã phản hồi, sau đó chỉ giữ lại các bài
-- có điểm trung bình >= 7 (ứng viên "accept" tiềm năng).
-- Input: ngưỡng điểm = 7.
-- SQL technique: CTE (derived table) tính avg_score theo submission,
-- sau đó lọc ở outer query.
-- Expected result: submission_id, title, avg_score >= 7.
-- ------------------------------------------------------------
WITH submission_scores AS (
    SELECT
        ra.submission_id,
        AVG(
          (COALESCE(ra.relevance_score,0) + COALESCE(ra.clarity_score,0)
           + COALESCE(ra.methodology_score,0) + COALESCE(ra.contribution_score,0)) / 4.0
        ) AS avg_score
    FROM review_assignment AS ra
    WHERE ra.response_date IS NOT NULL
    GROUP BY ra.submission_id
)
SELECT s.submission_id, s.title, ss.avg_score
FROM submission_scores AS ss
JOIN submission AS s ON s.submission_id = ss.submission_id
WHERE ss.avg_score >= 7
ORDER BY ss.avg_score DESC;


-- ------------------------------------------------------------
-- Q07: Report theo thời gian / date functions.
-- Business question: Số lượng bài nộp theo từng tháng nhận bài,
-- để theo dõi khối lượng công việc của tòa soạn theo thời gian.
-- Input: không có (toàn bộ dữ liệu).
-- SQL technique: DATE_FORMAT + GROUP BY theo tháng.
-- Expected result: mỗi dòng là (tháng, số bài nhận trong tháng).
-- Performance note: hỗ trợ một phần bởi idx_sub_status_date /
-- idx_sub_deadline tùy theo cột lọc thêm; ở đây quét received_date
-- toàn bảng nên phù hợp full scan với data nhỏ.
-- ------------------------------------------------------------
SELECT DATE_FORMAT(received_date, '%Y-%m') AS received_month,
       COUNT(*) AS submission_count
FROM submission
GROUP BY DATE_FORMAT(received_date, '%Y-%m')
ORDER BY received_month;


-- ------------------------------------------------------------
-- Q08: Query dùng VIEW hoặc FUNCTION.
-- Business question: (a) Bài nào đang thiếu reviewer so với yêu
-- cầu BR09 (dùng view); (b) điểm trung bình của một bài cụ thể
-- (dùng function).
-- Input: submission_id = 2 cho phần (b).
-- SQL technique: SELECT từ view; SELECT dùng scalar function.
-- Expected result: (a) danh sách bài có br09_status = 'THIEU';
-- (b) một giá trị DECIMAL hoặc NULL.
-- ------------------------------------------------------------
-- (a) Dùng view:
SELECT submission_id, title, assigned_reviewer_count, br09_status
FROM vw_submission_review_status
WHERE br09_status = 'THIEU';

-- (b) Dùng function:
SELECT submission_id, title, fn_submission_avg_score(submission_id) AS avg_score
FROM submission
WHERE submission_id = 2;

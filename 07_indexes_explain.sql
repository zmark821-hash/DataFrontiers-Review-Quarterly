-- ============================================================
-- DataFrontiers Review Quarterly -- Indexes & EXPLAIN (final)
-- Chạy sau 02_seed_data.sql để EXPLAIN có ý nghĩa (dù data nhỏ,
-- optimizer có thể chọn table scan; điều này được ghi chú rõ).
-- ============================================================
USE datafrontiers_db;

-- ------------------------------------------------------------
-- INDEX 1 (kế thừa từ giữa kỳ): idx_sub_status_date
-- Query workload: lọc submission theo status kèm sắp xếp/khoảng
-- theo received_date (dùng cho dashboard biên tập viên, Q07).
-- Column order: status (equality) trước, received_date (range/
-- order) sau -> đúng nguyên tắc equality-range-order.
-- ------------------------------------------------------------
CREATE INDEX idx_sub_status_date
  ON submission (status, received_date);

-- ------------------------------------------------------------
-- INDEX 2 (kế thừa từ giữa kỳ): idx_ra_reviewer_pending
-- Query workload: tìm các review_assignment mà một reviewer cụ
-- thể chưa phản hồi (Q03 style, theo dõi tiến độ cá nhân).
-- Column order: reviewer_id (equality) trước, response_date
-- (thường lọc IS NULL / range) sau.
-- ------------------------------------------------------------
CREATE INDEX idx_ra_reviewer_pending
  ON review_assignment (reviewer_id, response_date);

-- ------------------------------------------------------------
-- INDEX 3 (CH03 - MỚI ở cuối kỳ): idx_ra_submission_status
-- Query workload: đếm/liệt kê reviewer đã phản hồi theo từng
-- submission (view vw_submission_review_status, trigger BR09).
-- Column order: submission_id (equality, join key) trước,
-- response_date sau để hỗ trợ lọc "đã/chưa phản hồi" theo bài.
-- Trade-off: thêm ~1 secondary index -> tăng write cost nhẹ khi
-- INSERT/UPDATE review_assignment (bảng có write pattern vừa
-- phải, không phải hot path ghi liên tục) - chấp nhận được vì
-- đây là bảng được SELECT/GROUP BY thường xuyên hơn nhiều so
-- với tần suất ghi.
-- ------------------------------------------------------------
CREATE INDEX idx_ra_submission_status
  ON review_assignment (submission_id, response_date);

-- ------------------------------------------------------------
-- INDEX 4 (CH03 - MỚI ở cuối kỳ): idx_sub_deadline
-- Query workload: report các bài sắp tới hạn phản biện
-- (review_deadline) để nhắc biên tập viên - dùng cho Q07 (range
-- theo thời gian) và tương lai có thể phục vụ event nhắc hạn.
-- ------------------------------------------------------------
CREATE INDEX idx_sub_deadline
  ON submission (review_deadline);

-- ============================================================
-- EXPLAIN target queries
-- ============================================================

-- (a) Hỗ trợ bởi idx_sub_status_date:
EXPLAIN
SELECT submission_id, title, received_date
FROM submission
WHERE status = 'received'
ORDER BY received_date DESC;

-- (b) Hỗ trợ bởi idx_ra_reviewer_pending:
EXPLAIN
SELECT submission_id, sent_date
FROM review_assignment
WHERE reviewer_id = 2
  AND response_date IS NULL;

-- (c) Hỗ trợ bởi idx_ra_submission_status (đếm reviewer đã phản hồi
-- cho một submission cụ thể, tương tự logic BR09):
EXPLAIN
SELECT submission_id, COUNT(*) AS responded
FROM review_assignment
WHERE submission_id = 2
  AND response_date IS NOT NULL
GROUP BY submission_id;

-- (d) Hỗ trợ bởi idx_sub_deadline:
EXPLAIN
SELECT submission_id, title, review_deadline
FROM submission
WHERE review_deadline BETWEEN '2026-02-01' AND '2026-02-28'
ORDER BY review_deadline;

-- ------------------------------------------------------------
-- Ghi chú đọc EXPLAIN (áp dụng cho toàn bộ 4 query trên):
--  - possible_keys: liệt kê các index optimizer cân nhắc; với
--    data seed nhỏ (<10 dòng/bảng), optimizer CÓ THỂ chọn
--    "ALL" (full table scan) thay vì dùng index vì chi phí đọc
--    toàn bảng nhỏ hơn chi phí truy cập qua index + lookup.
--    Đây KHÔNG phải là lỗi thiết kế index - hành vi cost-based
--    optimizer là dự kiến ở quy mô dữ liệu nhỏ.
--  - key: NULL với data nhỏ là bình thường; ở quy mô hàng nghìn/
--    triệu dòng, các index trên nên được chọn cho các predicate
--    tương ứng.
--  - Extra: theo dõi "Using where", "Using index" (covering),
--    "Using filesort" (cần tối ưu nếu xuất hiện trên tập dữ liệu
--    lớn và query chạy thường xuyên).
--  - Không dùng FORCE INDEX chỉ để "thấy" index được dùng trên
--    data mẫu; nếu cần kiểm chứng ở quy mô lớn hơn, nạp thêm
--    sample data (xem 09_tests.sql - mục kiểm thử hiệu năng).
-- ------------------------------------------------------------

-- Metadata kiểm tra index đã tạo đúng:
SHOW INDEX FROM submission;
SHOW INDEX FROM review_assignment;

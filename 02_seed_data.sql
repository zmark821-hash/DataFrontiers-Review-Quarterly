-- ============================================================
-- DataFrontiers Review Quarterly -- Seed Data (final)
-- Chạy sau 01_schema.sql. Dữ liệu đủ lớn để test Q01-Q08,
-- views, routines, triggers và EXPLAIN có ý nghĩa.
-- ============================================================
USE datafrontiers_db;

-- ---------- DOMAIN ----------
INSERT INTO domain (domain_code, description) VALUES
  ('DS101', 'Predictive Analytics'),
  ('IS203', 'Database Modeling'),
  ('BA150', 'Business Analytics'),
  ('CS220', 'Distributed Systems');

-- ---------- REVIEWER ----------
INSERT INTO reviewer (full_name, email, affiliation) VALUES
  ('Prof. John Doe',        'john.doe@uni.edu',   'Data Science Dept'),
  ('Dr. Mary Smith',        'mary.smith@uni.edu', 'Informatics Dept'),
  ('Assoc. Prof. Lee',      'lee.ng@uni.edu',     'AI Research Lab'),
  ('Dr. Grace Hopper',      'grace.h@uni.edu',    'Computer Science Dept'),
  ('Dr. Donald Knuth',      'knuth@uni.edu',      'Algorithms Lab');

-- ---------- REVIEWER_DOMAIN ----------
INSERT INTO reviewer_domain (reviewer_id, domain_id) VALUES
  (1,1), (2,2), (3,1), (3,2), (4,4), (5,2), (5,4);

-- ---------- AUTHOR ----------
INSERT INTO author (full_name, email, mailing_address, affiliation) VALUES
  ('Dr. Alan Turing',    'turing@informatics.org', 'Bletchley Park, UK', 'Computing Institute'),
  ('Dr. Claude Shannon', 'shannon@bell.org',       'Murray Hill, NJ',    'Bell Labs'),
  ('Dr. Ada Lovelace',   'ada@analytics.org',      'London, UK',         'Analytical Engine Lab'),
  ('Dr. Edsger Dijkstra','dijkstra@algo.org',      'Nuenen, NL',         'Algorithms Institute');

-- ---------- ISSUE ----------
INSERT INTO issue (term, year, volume, issue_number, publication_date) VALUES
  ('Spring', 2026, 12, 1, NULL),
  ('Summer', 2026, 12, 2, NULL);

-- ---------- SUBMISSION ----------
INSERT INTO submission (title, received_date, status, review_deadline) VALUES
  ('On Computable Numbers',            '2026-01-10', 'received', '2026-02-10'),
  ('A Mathematical Theory of Comms',   '2026-01-12', 'received', '2026-02-12'),
  ('Notes on the Analytical Engine',   '2026-01-15', 'received', '2026-02-15'),
  ('Structured Programming Revisited', '2026-01-20', 'received', '2026-02-20');

-- ---------- SUBMISSION_AUTHOR ----------
INSERT INTO submission_author (submission_id, author_id, author_order) VALUES
  (1,1,1), (1,2,2),      -- Turing + Shannon
  (2,2,1),               -- Shannon
  (3,3,1),               -- Lovelace
  (4,4,1), (4,1,2);      -- Dijkstra + Turing

-- ---------- REVIEW_ASSIGNMENT ----------
-- Submission 1: 3 reviewers, đủ điều kiện BR09 -> chuyển 'under review'
INSERT INTO review_assignment (submission_id, reviewer_id, sent_date) VALUES
  (1,1,'2026-01-15'), (1,2,'2026-01-15'), (1,3,'2026-01-15');

-- Submission 2: 3 reviewers, đã có điểm và recommendation (đã hoàn tất)
INSERT INTO review_assignment
  (submission_id, reviewer_id, sent_date, relevance_score, clarity_score,
   methodology_score, contribution_score, recommendation, response_date)
VALUES
  (2,1,'2026-01-16', 9, 8, 9, 8, 'accept', '2026-01-25'),
  (2,3,'2026-01-16', 8, 7, 8, 9, 'accept', '2026-01-26'),
  (2,4,'2026-01-16', 7, 8, 7, 7, 'accept', '2026-01-27');

-- Submission 3: chỉ có 1 reviewer, chưa đủ điều kiện BR09 (dùng cho Q05/NEG test)
INSERT INTO review_assignment (submission_id, reviewer_id, sent_date) VALUES
  (3,2,'2026-01-18');

-- Submission 4: chưa được phân công reviewer nào (dùng cho Q03/Q05 LEFT JOIN)

-- ---------- Cập nhật trạng thái hợp lệ ----------
UPDATE submission SET status = 'under review' WHERE submission_id = 1;

UPDATE submission
   SET status = 'accepted', accepted_date = '2026-01-28', page_count = 14
 WHERE submission_id = 2;

-- Gán submission 2 vào issue Spring 2026 (issue_id = 1)
UPDATE submission
   SET issue_id = 1, appearance_order = 1, start_page = 10
 WHERE submission_id = 2;

UPDATE submission SET status = 'scheduled' WHERE submission_id = 2;

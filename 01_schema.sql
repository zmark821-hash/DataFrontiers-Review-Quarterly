-- ============================================================
-- DataFrontiers Review Quarterly -- FINAL Schema Script
-- MySQL 8.0+ / InnoDB / utf8mb4
-- Nhóm 7 - Đề 4 - Báo cáo cuối kỳ
-- Thứ tự: parent tables -> child tables -> junction tables -> audit table
-- ============================================================

DROP DATABASE IF EXISTS datafrontiers_db;

CREATE DATABASE datafrontiers_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE datafrontiers_db;

-- ------------------------------------------------------------
-- 1. DOMAIN (parent - không phụ thuộc bảng nào) - BR06
-- ------------------------------------------------------------
CREATE TABLE domain (
  domain_id    INT NOT NULL AUTO_INCREMENT,
  domain_code  VARCHAR(20)  NOT NULL,
  description  VARCHAR(255) NOT NULL,
  PRIMARY KEY (domain_id),
  CONSTRAINT uq_domain_code UNIQUE (domain_code)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 2. REVIEWER (parent) - BR05
-- ------------------------------------------------------------
CREATE TABLE reviewer (
  reviewer_id  INT NOT NULL AUTO_INCREMENT,
  full_name    VARCHAR(150) NOT NULL,
  email        VARCHAR(150) NOT NULL,
  affiliation  VARCHAR(150) NOT NULL,
  PRIMARY KEY (reviewer_id),
  CONSTRAINT uq_reviewer_email UNIQUE (email)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 3. AUTHOR (parent) - BR03 / GĐ-01
-- ------------------------------------------------------------
CREATE TABLE author (
  author_id        INT NOT NULL AUTO_INCREMENT,
  full_name        VARCHAR(150) NOT NULL,
  mailing_address  VARCHAR(255) NOT NULL,
  email            VARCHAR(150) NOT NULL,
  affiliation      VARCHAR(150) NOT NULL,
  PRIMARY KEY (author_id),
  CONSTRAINT uq_author_email UNIQUE (email)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 4. ISSUE (parent) - BR01
-- ------------------------------------------------------------
CREATE TABLE issue (
  issue_id           INT NOT NULL AUTO_INCREMENT,
  term               ENUM('Spring','Summer','Fall','Winter') NOT NULL,
  year               SMALLINT NOT NULL,
  volume             SMALLINT NOT NULL,
  issue_number       TINYINT  NOT NULL,
  publication_date   DATE NULL,
  PRIMARY KEY (issue_id),
  CONSTRAINT uq_issue_natural_key UNIQUE (term, year, volume, issue_number)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 5. SUBMISSION (thực thể trung tâm) - BR02, BR13, BR14, BR15
--    CH01 (cuối kỳ): bổ sung cột review_deadline để hỗ trợ
--    Q07 (report theo thời gian) và event dọn dẹp/nhắc hạn.
-- ------------------------------------------------------------
CREATE TABLE submission (
  submission_id      INT NOT NULL AUTO_INCREMENT,
  title              VARCHAR(255) NOT NULL,
  received_date      DATE NOT NULL,
  status             ENUM('received','under review','accepted',
                           'rejected','scheduled','published')
                     NOT NULL DEFAULT 'received',
  accepted_date      DATE NULL,
  page_count         SMALLINT NULL,
  issue_id           INT NULL,
  appearance_order   TINYINT NULL,
  start_page         SMALLINT NULL,
  review_deadline    DATE NULL,          -- CH01: hạn phản biện tham chiếu
  PRIMARY KEY (submission_id),
  CONSTRAINT fk_sub_issue
    FOREIGN KEY (issue_id) REFERENCES issue(issue_id)
    ON UPDATE RESTRICT ON DELETE SET NULL,
  CONSTRAINT ck_sub_pages
    CHECK (page_count IS NULL OR page_count > 0),
  CONSTRAINT ck_sub_order
    CHECK (appearance_order IS NULL OR appearance_order > 0),
  CONSTRAINT ck_sub_start_page
    CHECK (start_page IS NULL OR start_page > 0),
  CONSTRAINT ck_sub_accepted_date
    CHECK (status != 'accepted' OR accepted_date IS NOT NULL),
  CONSTRAINT uq_sub_issue_order UNIQUE (issue_id, appearance_order)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 6. SUBMISSION_AUTHOR (junction M:N submission-author) - BR04
-- ------------------------------------------------------------
CREATE TABLE submission_author (
  submission_id  INT NOT NULL,
  author_id      INT NOT NULL,
  author_order   TINYINT NOT NULL,
  PRIMARY KEY (submission_id, author_id),
  CONSTRAINT fk_sa_submission
    FOREIGN KEY (submission_id) REFERENCES submission(submission_id)
    ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT fk_sa_author
    FOREIGN KEY (author_id) REFERENCES author(author_id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT ck_sa_order CHECK (author_order > 0)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 7. REVIEWER_DOMAIN (junction M:N reviewer-domain) - BR07
-- ------------------------------------------------------------
CREATE TABLE reviewer_domain (
  reviewer_id  INT NOT NULL,
  domain_id    INT NOT NULL,
  PRIMARY KEY (reviewer_id, domain_id),
  CONSTRAINT fk_rd_reviewer
    FOREIGN KEY (reviewer_id) REFERENCES reviewer(reviewer_id)
    ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT fk_rd_domain
    FOREIGN KEY (domain_id) REFERENCES domain(domain_id)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 8. REVIEW_ASSIGNMENT (junction M:N submission-reviewer, mở rộng)
--    BR09, BR10, BR11, BR12
-- ------------------------------------------------------------
CREATE TABLE review_assignment (
  submission_id        INT NOT NULL,
  reviewer_id          INT NOT NULL,
  sent_date            DATE NOT NULL,
  relevance_score      TINYINT UNSIGNED NULL,
  clarity_score        TINYINT UNSIGNED NULL,
  methodology_score    TINYINT UNSIGNED NULL,
  contribution_score   TINYINT UNSIGNED NULL,
  recommendation       ENUM('accept','reject') NULL,
  response_date        DATE NULL,
  PRIMARY KEY (submission_id, reviewer_id),
  CONSTRAINT fk_ra_submission
    FOREIGN KEY (submission_id) REFERENCES submission(submission_id)
    ON UPDATE RESTRICT ON DELETE CASCADE,
  CONSTRAINT fk_ra_reviewer
    FOREIGN KEY (reviewer_id) REFERENCES reviewer(reviewer_id)
    ON UPDATE RESTRICT ON DELETE RESTRICT,
  CONSTRAINT ck_ra_relevance
    CHECK (relevance_score IS NULL OR relevance_score BETWEEN 0 AND 10),
  CONSTRAINT ck_ra_clarity
    CHECK (clarity_score IS NULL OR clarity_score BETWEEN 0 AND 10),
  CONSTRAINT ck_ra_methodology
    CHECK (methodology_score IS NULL OR methodology_score BETWEEN 0 AND 10),
  CONSTRAINT ck_ra_contribution
    CHECK (contribution_score IS NULL OR contribution_score BETWEEN 0 AND 10)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 9. SUBMISSION_AUDIT (CH02 - mới ở cuối kỳ)
--    Ghi lại lịch sử thay đổi status/accepted_date của SUBMISSION.
--    Đáp ứng khuyến nghị nâng cao "Audit Trail" đã nêu ở giữa kỳ (8.2).
-- ------------------------------------------------------------
CREATE TABLE submission_audit (
  audit_id        BIGINT NOT NULL AUTO_INCREMENT,
  submission_id   INT NOT NULL,
  old_status      ENUM('received','under review','accepted',
                        'rejected','scheduled','published') NULL,
  new_status      ENUM('received','under review','accepted',
                        'rejected','scheduled','published') NULL,
  old_accepted_date DATE NULL,
  new_accepted_date DATE NULL,
  changed_by      VARCHAR(100) NOT NULL,
  changed_at      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (audit_id),
  CONSTRAINT fk_aud_submission
    FOREIGN KEY (submission_id) REFERENCES submission(submission_id)
    ON UPDATE RESTRICT ON DELETE CASCADE
) ENGINE=InnoDB;

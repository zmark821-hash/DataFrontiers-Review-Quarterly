# 08_admin_backup.md — Administration & Backup/Restore (Local Lab)

DataFrontiers Review Quarterly — datafrontiers_db
Phạm vi: MySQL 8+ chạy trên máy cá nhân / môi trường lab. Không áp dụng trên server dùng chung.

## 1. Nguyên tắc least privilege

Ứng dụng reporting (ví dụ dashboard cho biên tập viên xem tiến độ phản biện) chỉ cần quyền đọc.
Nhóm tạo một role và một user riêng cho mục đích này thay vì dùng root.

```sql
CREATE ROLE IF NOT EXISTS 'role_editor_reporter';

GRANT SELECT
  ON datafrontiers_db.*
  TO 'role_editor_reporter';

CREATE USER IF NOT EXISTS 'editor_reporter'@'localhost'
  IDENTIFIED BY 'ChangeThisLocalLabPassword!';

GRANT 'role_editor_reporter'
  TO 'editor_reporter'@'localhost';

SET DEFAULT ROLE 'role_editor_reporter'
  TO 'editor_reporter'@'localhost';
```

Ghi chú:
- Không dùng `'user'@'%'` mặc định — chỉ cấp cho `localhost` vì đây là môi trường lab một máy, không có network controls bổ sung.
- Mật khẩu trên chỉ là placeholder cho mục đích demo local; **không dùng mật khẩu thật, không commit mật khẩu thật vào Git**.

## 2. Bằng chứng cấp quyền (evidence)

```sql
SHOW GRANTS FOR 'editor_reporter'@'localhost';
SHOW CREATE USER 'editor_reporter'@'localhost';
SHOW TABLES FROM datafrontiers_db;
SHOW CREATE TABLE datafrontiers_db.submission;
SHOW INDEX FROM datafrontiers_db.submission;
```

Kết quả mong đợi của `SHOW GRANTS`: chỉ liệt kê quyền `SELECT` trên `datafrontiers_db.*` thông qua role `role_editor_reporter`, không có `INSERT`/`UPDATE`/`DELETE`/`DROP`.

## 3. Kiểm thử least privilege (positive/negative)

```sql
-- Đăng nhập bằng editor_reporter, sau đó thử:

-- (a) SELECT — phải THÀNH CÔNG
SELECT * FROM vw_submission_review_status;

-- (b) INSERT — phải BỊ TỪ CHỐI
INSERT INTO submission (title, received_date) VALUES ('Test', CURDATE());
-- Kết quả dự kiến: ERROR 1142 (42000): INSERT command denied to user
-- 'editor_reporter'@'localhost' for table 'submission'
```

## 4. Backup (mysqldump)

Không hard-code mật khẩu trong script; mật khẩu được nhập tương tác qua terminal (`-p` không kèm giá trị).

```bash
# Backup toàn bộ schema + dữ liệu + routines + triggers
mysqldump -u root -p \
  --routines --triggers --events \
  datafrontiers_db > datafrontiers_db_YYYYMMDD.sql

# Ví dụ tên file thực tế theo ngày backup:
# datafrontiers_db_20260703.sql
```

Phạm vi backup: toàn bộ 9 bảng (bao gồm `submission_audit`), 2 view, 2 procedure, 1 function, 7 trigger, 1 event (ở trạng thái DISABLE).

## 5. Restore (vào schema test riêng, không đè lên nguồn)

```bash
# Tạo schema test riêng biệt trước khi restore
mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS datafrontiers_restore_test
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;"

# Restore vào schema test
mysql -u root -p datafrontiers_restore_test < datafrontiers_db_20260703.sql
```

> Lưu ý: file dump có câu lệnh `DROP DATABASE IF EXISTS datafrontiers_db; CREATE DATABASE datafrontiers_db ...` ở đầu `01_schema.sql`; nếu dump được tạo bằng `mysqldump` theo cách trên (không có `--databases`), file dump sẽ **không** chứa lệnh tạo database — cần tạo `datafrontiers_restore_test` trước như ở trên rồi restore vào đúng schema đó bằng `mysql ... datafrontiers_restore_test < dump.sql`.

## 6. Kế hoạch kiểm tra restore thành công

```sql
USE datafrontiers_restore_test;

-- So sánh số bảng
SHOW TABLES;  -- kỳ vọng 9 bảng giống schema gốc

-- So sánh số dòng của một vài bảng mốc
SELECT COUNT(*) FROM submission;         -- kỳ vọng khớp với source tại thời điểm backup
SELECT COUNT(*) FROM review_assignment;  -- kỳ vọng khớp với source tại thời điểm backup

-- So sánh DDL mẫu của một bảng
SHOW CREATE TABLE submission;
```

## 7. Bảo vệ dữ liệu backup

- File `.sql` dump chứa toàn bộ dữ liệu nghiệp vụ (bao gồm email tác giả/reviewer) — lưu ở thư mục được bảo vệ, không đưa vào Git repository công khai.
- Không chụp ảnh màn hình chứa mật khẩu thật trong report.
- Sau khi test restore xong, xóa `datafrontiers_restore_test` nếu không còn cần: `DROP DATABASE datafrontiers_restore_test;`

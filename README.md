[README.md](https://github.com/user-attachments/files/29712032/README.md)
# DataFrontiers Review Quarterly — Final Submission (Nhóm 7 — Đề 4)

Hệ thống quản lý bài nộp, phản biện độc lập và xuất bản tạp chí học thuật quý.

## Yêu cầu môi trường

- MySQL 8.0+ (đã test cú pháp tương thích 8.0/8.4)
- Storage engine: InnoDB
- Charset/collation: utf8mb4 / utf8mb4_0900_ai_ci
- Chỉ dùng cho môi trường lab/local — không chạy trên server dùng chung.

## Thứ tự chạy script

```
01_schema.sql          -- tạo database + 9 bảng (bao gồm submission_audit mới)
02_seed_data.sql        -- dữ liệu mẫu
04_views.sql             -- 2 views
05_routines.sql          -- 2 procedures + 1 function
06_triggers_events.sql   -- 7 triggers + 1 event (disabled)
07_indexes_explain.sql   -- 4 secondary indexes + EXPLAIN
03_queries.sql            -- Q01-Q08 business queries
09_tests.sql               -- positive/negative tests
```

> Lưu ý thứ tự: `03_queries.sql` được đánh số theo nội dung báo cáo (mục 4)
> nhưng phải chạy SAU `04_views.sql` và `05_routines.sql` vì Q08 gọi
> `vw_submission_review_status` và `fn_submission_avg_score`.

Chạy toàn bộ bằng client dòng lệnh, ví dụ:

```bash
mysql -u root -p < 01_schema.sql
mysql -u root -p < 02_seed_data.sql
mysql -u root -p < 04_views.sql
mysql -u root -p < 05_routines.sql
mysql -u root -p < 06_triggers_events.sql
mysql -u root -p < 07_indexes_explain.sql
mysql -u root -p < 03_queries.sql
mysql -u root -p < 09_tests.sql
```

## Credentials demo (giả định, KHÔNG PHẢI mật khẩu thật)

Xem `08_admin_backup.md` — user `editor_reporter`@`localhost` với mật khẩu
placeholder `ChangeThisLocalLabPassword!`. Thay bằng mật khẩu thật khi triển
khai thực tế, không commit mật khẩu thật vào Git.

## Cleanup

Chạy lại `01_schema.sql` (có `DROP DATABASE IF EXISTS datafrontiers_db` ở
đầu) để làm sạch toàn bộ schema và bắt đầu lại từ đầu. Nếu đã tạo schema
test khi restore (`datafrontiers_restore_test`), xóa bằng:

```sql
DROP DATABASE IF EXISTS datafrontiers_restore_test;
```

## Danh sách file

| File | Nội dung |
|---|---|
| `README.md` | File này |
| `report.docx` | Báo cáo cuối kỳ đầy đủ |
| `01_schema.sql` | DDL — 9 bảng, constraints, base indexes |
| `02_seed_data.sql` | Dữ liệu mẫu |
| `03_queries.sql` | Q01–Q08 |
| `04_views.sql` | 2 views + test SELECT |
| `05_routines.sql` | 2 procedures + 1 function |
| `06_triggers_events.sql` | 7 triggers + 1 event mẫu (disabled) |
| `07_indexes_explain.sql` | 4 secondary indexes + EXPLAIN |
| `08_admin_backup.md` | Role/user, SHOW GRANTS, backup/restore plan |
| `09_tests.sql` | Positive/negative tests |

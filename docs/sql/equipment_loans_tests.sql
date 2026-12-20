-- =====================================================================
-- equipment-loans – בדיקות לחוקים שבבסיס הנתונים
-- להריץ אחרי equipment_loans_full.sql, עם --force כדי שהשגיאות הצפויות לא יעצרו את הריצה:
--   mysql -u root -p --force equipment_loans < equipment_loans_tests.sql
-- כל בדיקה שמסומנת "צפוי: שגיאה" אמורה להיכשל עם ההודעה שכתובה לידה.
-- =====================================================================
USE equipment_loans;

SET @noa   := (SELECT student_id FROM students WHERE national_id = '200000017');
SET @itay  := (SELECT student_id FROM students WHERE national_id = '200000025');
SET @ori   := (SELECT student_id FROM students WHERE national_id = '200000082');
SET @tamar := (SELECT student_id FROM students WHERE national_id = '200000090');
SET @roi   := (SELECT student_id FROM students WHERE national_id = '200000108');
SET @lap4  := (SELECT item_id FROM items WHERE barcode = 'LAP-004');
SET @lap3  := (SELECT item_id FROM items WHERE barcode = 'LAP-003');
SET @prj1  := (SELECT item_id FROM items WHERE barcode = 'PRJ-001');
SET @wh    := (SELECT staff_id FROM staff WHERE staff_role = 'warehouse_manager' ORDER BY staff_id LIMIT 1);

-- T1 (S1.1) חיפוש פריטים פנויים בשבוע הבא, כל הקטגוריות. צפוי: רשימה בלי LAP-003, PRJ-001 (בבדיקה), OTH-002 (הוצא משימוש)
CALL available_items(CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 3 DAY, NULL);

-- T2 (S1.2) השאלה של 8 ימים. צפוי: שגיאה  Check constraint 'chk_max_7_days' is violated
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@roi, @lap4, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 9 DAY);

-- T3 (S1.2) פריט רביעי לאורי. צפוי: שגיאה  Student already holds 3 active items
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@ori, @lap4, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 2 DAY);

-- T4 (S1.1) חפיפה: LAP-003 אצל נועה עד מחר. צפוי: שגיאה  Item is already booked for these dates
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@roi, @lap3, CURRENT_DATE, CURRENT_DATE + INTERVAL 2 DAY);

-- T5 (S1.1) פריט בבדיקה. צפוי: שגיאה  Item is not available (status is not ok)
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@roi, @prj1, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 2 DAY);

-- T6 (U5) סטודנטית חסומה. צפוי: שגיאה  Student is blocked
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@tamar, @lap4, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 2 DAY);

-- T7 (U5) סטודנט עם השאלה באיחור. צפוי: שגיאה  Student has an overdue loan
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@itay, @lap4, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 2 DAY);

-- T8 (S1.2) הזמנה תקינה. צפוי: הצלחה, סטטוס awaiting_pickup
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
VALUES (@roi, @lap4, CURRENT_DATE + INTERVAL 1 DAY, CURRENT_DATE + INTERVAL 3 DAY);
SELECT loan_id, status FROM loans WHERE student_id = @roi;

-- T9 (S2.2) החזרה במצב "פגום" בלי תיאור. צפוי: שגיאה  Check constraint 'chk_description_required' is violated
SET @noa_loan := (SELECT loan_id FROM loans WHERE student_id = @noa AND status = 'on_loan');
INSERT INTO returns (loan_id, item_condition, description, recorded_by) VALUES (@noa_loan, 'damaged', NULL, @wh);

-- T10 (S2.2/S2.3) החזרה תקינה. צפוי: הצלחה; ההשאלה returned, הפריט ok, נוצרה התראת return_receipt
INSERT INTO returns (loan_id, item_condition, description, recorded_by) VALUES (@noa_loan, 'ok', NULL, @wh);
SELECT l.status AS loan_status, i.status AS item_status,
       (SELECT notify_type FROM notifications n WHERE n.loan_id = l.loan_id ORDER BY notification_id DESC LIMIT 1) AS last_notification
FROM loans l JOIN items i USING (item_id) WHERE l.loan_id = @noa_loan;

-- T11 החזרה כפולה לאותה השאלה. צפוי: שגיאה  Loan is not currently on loan
INSERT INTO returns (loan_id, item_condition, description, recorded_by) VALUES (@noa_loan, 'ok', NULL, @wh);

-- T12 (N3) ניסיון לשנות או למחוק את יומן הפעולות. צפוי: שתי שגיאות  audit_log is append-only
UPDATE audit_log SET action = 'HACK' WHERE log_id = 1;
DELETE FROM audit_log WHERE log_id = 1;
SELECT table_name, record_id, action, logged_at FROM audit_log ORDER BY log_id DESC LIMIT 5;

-- T13 (U3) מי צריך תזכורת/התראת איחור היום
SELECT * FROM loans_to_notify;

-- T14 (S1.3) ביטול הזמנות שלא נאספו. צפוי: cancelled_count = 2 (יעל מאתמול, ושירה שהאיסוף שלה היום,
-- כי הפרוצדורה נועדה לרוץ בסוף היום ב-20:05)
CALL cancel_uncollected();
SELECT s.full_name, l.status FROM loans l JOIN students s USING (student_id) WHERE l.status = 'cancelled_not_collected';

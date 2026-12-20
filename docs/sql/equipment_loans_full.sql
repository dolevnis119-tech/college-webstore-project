-- =====================================================================
-- equipment-loans – קובץ אחד למרצה: מבנה + חוקים + נתוני דמה
-- נבנה מהקבצים שבפרויקט: database/equipment_loans_mysql.sql + database/add_data.sql
-- ועוד חלק 3 (בסוף) עם השאלות, החזרות וסטטוסים לדוגמה כדי שכל מסך יראה נתונים.
--
-- ⚠ שימו לב: השורה הראשונה של חלק 1 היא DROP DATABASE IF EXISTS equipment_loans
--   (כמו בקובץ המקורי). להריץ על מחשב בדיקה, לא על בסיס נתונים עם מידע אמיתי.
-- דרישות: MySQL 8.0.16 ומעלה.  הרצה: mysql -u root -p < equipment_loans_full.sql
-- תאריכי ההשאלות יחסיים ל-CURRENT_DATE, כך שהנתונים "חיים" בכל יום שמריצים.
-- =====================================================================

-- ======================= חלק 1: מבנה, טריגרים, פרוצדורות =======================
-- =====================================================================
-- מערכת השאלת ציוד מחסן המכללה – בסיס נתונים
-- MySQL 8.0.16 ומעלה (נדרש לתמיכה ב-CHECK)
-- כל טבלה וכלל מסומנים במזהה הדרישה שהם מממשים (עקיבות / Traceability):
--   U1–U5 דרישות משתמש · S1.1–S2.3 דרישות מערכת · N3 אילוץ אבטחה
-- הרצה: mysql -u root -p < equipment_loans_mysql.sql
--   (או הדבקה והרצה של כל הקובץ ב-MySQL Workbench)
-- =====================================================================

DROP DATABASE IF EXISTS equipment_loans;
CREATE DATABASE equipment_loans CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE equipment_loans;

-- ---------------------------------------------------------------------
-- טבלאות
-- ---------------------------------------------------------------------

-- קטגוריות ציוד (S1.1 – סינון לפי קטגוריה)
CREATE TABLE categories (
    category_id   INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(50) NOT NULL UNIQUE
);

-- סטודנטים
CREATE TABLE students (
    student_id    INT AUTO_INCREMENT PRIMARY KEY,
    national_id   CHAR(9)      NOT NULL UNIQUE,
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(120) NOT NULL UNIQUE,
    is_blocked    BOOLEAN      NOT NULL DEFAULT FALSE,   -- U5 (גרסה 2): חסימה ידנית
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- אנשי צוות (N3 – הרשאות לפי תפקיד)
CREATE TABLE staff (
    staff_id      INT AUTO_INCREMENT PRIMARY KEY,
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(120) NOT NULL UNIQUE,
    staff_role    VARCHAR(30)  NOT NULL,
    CONSTRAINT chk_staff_role CHECK (staff_role IN ('warehouse_manager', 'admin'))
);

-- פריטי ציוד (U4 – קטלוג)
CREATE TABLE items (
    item_id       INT AUTO_INCREMENT PRIMARY KEY,
    barcode       VARCHAR(30)  NOT NULL UNIQUE,           -- S2.1 – סריקת ברקוד
    name          VARCHAR(100) NOT NULL,
    category_id   INT          NOT NULL,
    status        VARCHAR(20)  NOT NULL DEFAULT 'ok',
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_items_category FOREIGN KEY (category_id) REFERENCES categories (category_id),
    CONSTRAINT chk_item_status   CHECK (status IN ('ok', 'in_inspection', 'retired'))  -- S2.3, U4
);

-- הזמנות והשאלות (U1, U2)
CREATE TABLE loans (
    loan_id       INT AUTO_INCREMENT PRIMARY KEY,
    student_id    INT          NOT NULL,
    item_id       INT          NOT NULL,
    pickup_date   DATE         NOT NULL,
    return_date   DATE         NOT NULL,
    status        VARCHAR(30)  NOT NULL DEFAULT 'awaiting_pickup',
    picked_up_at  DATETIME     NULL,
    picked_up_by  INT          NULL,                      -- S2.1 שם המנהל
    returned_at   DATETIME     NULL,
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_loans_student FOREIGN KEY (student_id)   REFERENCES students (student_id),
    CONSTRAINT fk_loans_item    FOREIGN KEY (item_id)      REFERENCES items (item_id),
    CONSTRAINT fk_loans_staff   FOREIGN KEY (picked_up_by) REFERENCES staff (staff_id),
    CONSTRAINT chk_loan_status  CHECK (status IN ('awaiting_pickup',          -- S1.2 ממתינה לאיסוף
                                                  'on_loan',                  -- S2.1 מושאל
                                                  'returned',                 -- S2.3 הוחזר
                                                  'cancelled_not_collected',  -- S1.3 בוטלה – לא נאסף
                                                  'cancelled')),
    -- S1.2: עד 7 ימי השאלה
    CONSTRAINT chk_loan_dates   CHECK (return_date >= pickup_date),
    CONSTRAINT chk_max_7_days   CHECK (DATEDIFF(return_date, pickup_date) <= 7),
    -- S2.1: השאלה פעילה חייבת לכלול מי מסר ומתי
    CONSTRAINT chk_pickup_info  CHECK (status NOT IN ('on_loan', 'returned')
                                       OR (picked_up_at IS NOT NULL AND picked_up_by IS NOT NULL)),
    INDEX idx_loans_item_dates (item_id, pickup_date, return_date),
    INDEX idx_loans_student    (student_id, status)
);

-- רישום החזרה – קשר 1:1 להשאלה (S2.2)
-- loan_id הוא גם המפתח הראשי וגם המפתח הזר, ולכן לכל השאלה יש לכל היותר רישום החזרה אחד
CREATE TABLE returns (
    loan_id        INT          PRIMARY KEY,
    item_condition VARCHAR(20)  NOT NULL,
    description    VARCHAR(500) NULL,                     -- S2.2 עד 500 תווים
    photo_url      VARCHAR(300) NULL,                     -- S2.2 תמונה אופציונלית
    recorded_by    INT          NOT NULL,
    recorded_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_returns_loan  FOREIGN KEY (loan_id)     REFERENCES loans (loan_id),
    CONSTRAINT fk_returns_staff FOREIGN KEY (recorded_by) REFERENCES staff (staff_id),
    CONSTRAINT chk_condition    CHECK (item_condition IN ('ok', 'minor_defect', 'damaged', 'missing_accessory')),
    -- S2.2: מצב שאינו "תקין" מחייב תיאור
    CONSTRAINT chk_description_required CHECK (
        item_condition = 'ok' OR (description IS NOT NULL AND CHAR_LENGTH(TRIM(description)) > 0))
);

-- התראות שנשלחו (U3, S1.3, S2.3)
CREATE TABLE notifications (
    notification_id INT AUTO_INCREMENT PRIMARY KEY,
    loan_id       INT          NOT NULL,
    notify_type   VARCHAR(30)  NOT NULL,
    sent_at       TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_notifications_loan FOREIGN KEY (loan_id) REFERENCES loans (loan_id),
    CONSTRAINT chk_notify_type CHECK (notify_type IN ('reminder',          -- U3 יום לפני
                                                      'overdue',           -- U3 כל יום איחור
                                                      'cancelled',         -- S1.3
                                                      'return_receipt'))   -- S2.3
);

-- יומן פעולות שאי אפשר לשנות (N3) – בכוונה בלי מפתח זר, כדי לשמור היסטוריה
CREATE TABLE audit_log (
    log_id        BIGINT AUTO_INCREMENT PRIMARY KEY,
    table_name    VARCHAR(30)  NOT NULL,
    record_id     INT          NOT NULL,
    action        VARCHAR(10)  NOT NULL,
    details       JSON         NULL,
    logged_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_items_category ON items (category_id, status);

-- ---------------------------------------------------------------------
-- כללים עסקיים (טריגרים ופרוצדורות)
-- ---------------------------------------------------------------------

DELIMITER //

-- בדיקות לפני יצירת הזמנה: S1.1, S1.2, U5
CREATE TRIGGER trg_check_new_loan
BEFORE INSERT ON loans
FOR EACH ROW
BEGIN
    -- U5: סטודנט חסום או עם השאלה באיחור לא יכול להזמין
    IF EXISTS (SELECT 1 FROM students WHERE student_id = NEW.student_id AND is_blocked) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student is blocked';
    END IF;
    IF EXISTS (SELECT 1 FROM loans
               WHERE student_id = NEW.student_id
                 AND status = 'on_loan'
                 AND return_date < CURRENT_DATE) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student has an overdue loan';
    END IF;

    -- S1.1: אפשר להזמין רק פריט בסטטוס "תקין"
    IF NOT EXISTS (SELECT 1 FROM items WHERE item_id = NEW.item_id AND status = 'ok') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item is not available (status is not ok)';
    END IF;

    -- S1.2: עד 3 פריטים פעילים לסטודנט
    IF (SELECT COUNT(*) FROM loans
        WHERE student_id = NEW.student_id
          AND status IN ('awaiting_pickup', 'on_loan')) >= 3 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Student already holds 3 active items';
    END IF;

    -- S1.1 / S1.2: אין חפיפה עם הזמנה או השאלה פעילה של אותו פריט
    IF EXISTS (SELECT 1 FROM loans
               WHERE item_id = NEW.item_id
                 AND status IN ('awaiting_pickup', 'on_loan')
                 AND pickup_date <= NEW.return_date
                 AND return_date >= NEW.pickup_date) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item is already booked for these dates';
    END IF;
END//

-- לפני רישום החזרה: אפשר להחזיר רק השאלה שנמצאת כרגע אצל סטודנט
CREATE TRIGGER trg_check_return
BEFORE INSERT ON returns
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM loans WHERE loan_id = NEW.loan_id AND status = 'on_loan') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan is not currently on loan';
    END IF;
END//

-- אחרי רישום החזרה: S2.3
CREATE TRIGGER trg_apply_return
AFTER INSERT ON returns
FOR EACH ROW
BEGIN
    UPDATE loans
       SET status = 'returned', returned_at = NEW.recorded_at
     WHERE loan_id = NEW.loan_id;

    -- תקין → פנוי מיד; כל מצב אחר → בבדיקה
    UPDATE items
       SET status = IF(NEW.item_condition = 'ok', 'ok', 'in_inspection')
     WHERE item_id = (SELECT item_id FROM loans WHERE loan_id = NEW.loan_id);

    -- אישור החזרה לסטודנט
    INSERT INTO notifications (loan_id, notify_type) VALUES (NEW.loan_id, 'return_receipt');

    -- יומן פעולות (N3)
    INSERT INTO audit_log (table_name, record_id, action, details)
    VALUES ('returns', NEW.loan_id, 'INSERT',
            JSON_OBJECT('item_condition', NEW.item_condition,
                        'description',    NEW.description,
                        'recorded_by',    NEW.recorded_by));
END//

-- יומן פעולות על השאלות (N3)
CREATE TRIGGER trg_audit_loans_insert
AFTER INSERT ON loans
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (table_name, record_id, action, details)
    VALUES ('loans', NEW.loan_id, 'INSERT',
            JSON_OBJECT('student_id', NEW.student_id, 'item_id', NEW.item_id,
                        'pickup_date', NEW.pickup_date, 'return_date', NEW.return_date,
                        'status', NEW.status));
END//

CREATE TRIGGER trg_audit_loans_update
AFTER UPDATE ON loans
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (table_name, record_id, action, details)
    VALUES ('loans', NEW.loan_id, 'UPDATE',
            JSON_OBJECT('old_status', OLD.status, 'new_status', NEW.status,
                        'picked_up_by', NEW.picked_up_by));
END//

-- היומן לקריאה בלבד: אסור לעדכן או למחוק (N3)
CREATE TRIGGER trg_audit_no_update
BEFORE UPDATE ON audit_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'audit_log is append-only';
END//

CREATE TRIGGER trg_audit_no_delete
BEFORE DELETE ON audit_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'audit_log is append-only';
END//

-- S1.1: אילו פריטים פנויים בטווח תאריכים (p_category = NULL לכל הקטגוריות)
-- שימוש: CALL available_items('2026-12-01', '2026-12-03', NULL);
CREATE PROCEDURE available_items(IN p_from DATE, IN p_to DATE, IN p_category INT)
BEGIN
    SELECT i.item_id, i.barcode, i.name, c.name AS category
    FROM items i
    JOIN categories c ON c.category_id = i.category_id
    WHERE i.status = 'ok'
      AND (p_category IS NULL OR i.category_id = p_category)
      AND NOT EXISTS (
          SELECT 1 FROM loans l
          WHERE l.item_id = i.item_id
            AND l.status IN ('awaiting_pickup', 'on_loan')
            AND l.pickup_date <= p_to
            AND l.return_date >= p_from)
    ORDER BY c.name, i.name;
END//

-- S1.3: ביטול הזמנות שלא נאספו (להריץ כל יום בסוף שעות הפעילות)
-- שימוש: CALL cancel_uncollected();
CREATE PROCEDURE cancel_uncollected()
BEGIN
    INSERT INTO notifications (loan_id, notify_type)
    SELECT loan_id, 'cancelled'
    FROM loans
    WHERE status = 'awaiting_pickup' AND pickup_date <= CURRENT_DATE;

    UPDATE loans
       SET status = 'cancelled_not_collected'
     WHERE status = 'awaiting_pickup' AND pickup_date <= CURRENT_DATE;

    SELECT ROW_COUNT() AS cancelled_count;
END//

DELIMITER ;

-- ---------------------------------------------------------------------
-- תצוגות (Views)
-- ---------------------------------------------------------------------

-- U3: השאלות שצריך לשלוח עליהן תזכורת (מחר) או התראת איחור
CREATE VIEW loans_to_notify AS
SELECT l.loan_id, s.full_name, s.email, i.name AS item_name, l.return_date,
       IF(l.return_date = CURRENT_DATE + INTERVAL 1 DAY, 'reminder', 'overdue') AS notify_type
FROM loans l
JOIN students s ON s.student_id = l.student_id
JOIN items    i ON i.item_id    = l.item_id
WHERE l.status = 'on_loan'
  AND (l.return_date = CURRENT_DATE + INTERVAL 1 DAY OR l.return_date < CURRENT_DATE);

-- U2: מי מחזיק מה עכשיו
CREATE VIEW current_loans AS
SELECT l.loan_id, s.full_name AS student, i.barcode, i.name AS item,
       l.pickup_date, l.return_date,
       (l.return_date < CURRENT_DATE) AS is_overdue
FROM loans l
JOIN students s ON s.student_id = l.student_id
JOIN items    i ON i.item_id    = l.item_id
WHERE l.status = 'on_loan';

-- ---------------------------------------------------------------------
-- נתוני דוגמה
-- ---------------------------------------------------------------------

INSERT INTO categories (name) VALUES
    ('מחשב נייד'), ('מצלמה'), ('חצובה'), ('אחר');

INSERT INTO staff (full_name, email, staff_role) VALUES
    ('מנהל המחסן', 'warehouse@college.ac.il', 'warehouse_manager');

INSERT INTO students (national_id, full_name, email) VALUES
    ('123456782', 'סטודנט א', 'student.a@college.ac.il'),
    ('234567891', 'סטודנט ב', 'student.b@college.ac.il');

INSERT INTO items (barcode, name, category_id) VALUES
    ('LAP-001', 'Dell Latitude 5440', 1),
    ('LAP-002', 'Dell Latitude 5440', 1),
    ('CAM-001', 'Canon EOS 250D',     2),
    ('TRI-001', 'Manfrotto Compact',  3);

-- ======================= חלק 2: נתוני דוגמה נוספים (add_data.sql) =======================
USE equipment_loans;

INSERT INTO students (national_id, full_name, email) VALUES
('200000017', 'נועה כהן',      'noa.cohen@student.college.ac.il'),
('200000025', 'איתי לוי',      'itay.levi@student.college.ac.il'),
('200000033', 'מאיה מזרחי',    'maya.mizrahi@student.college.ac.il'),
('200000041', 'דניאל פרץ',     'daniel.peretz@student.college.ac.il'),
('200000058', 'שירה ביטון',    'shira.biton@student.college.ac.il'),
('200000066', 'עומר אברהם',    'omer.avraham@student.college.ac.il'),
('200000074', 'יעל דהן',       'yael.dahan@student.college.ac.il'),
('200000082', 'אורי אזולאי',   'ori.azulay@student.college.ac.il'),
('200000090', 'תמר פרידמן',    'tamar.friedman@student.college.ac.il'),
('200000108', 'רועי גבאי',     'roi.gabay@student.college.ac.il');

INSERT INTO categories (name) VALUES
('מקרן'), ('ציוד שמע'), ('ציוד מדידה'), ('ערכת פיתוח'), ('טאבלט');

INSERT INTO items (barcode, name, category_id)
SELECT v.barcode, v.name, c.category_id
FROM (
    SELECT 'LAP-003' AS barcode, 'Lenovo ThinkPad E14' AS name, 'מחשב נייד' AS cat UNION ALL
    SELECT 'LAP-004', 'Lenovo ThinkPad E14',            'מחשב נייד'  UNION ALL
    SELECT 'LAP-005', 'MacBook Air M2',                 'מחשב נייד'  UNION ALL
    SELECT 'CAM-002', 'Sony ZV-E10',                    'מצלמה'      UNION ALL
    SELECT 'CAM-003', 'GoPro HERO12',                   'מצלמה'      UNION ALL
    SELECT 'TRI-002', 'Manfrotto Befree',               'חצובה'      UNION ALL
    SELECT 'PRJ-001', 'Epson EB-W51',                   'מקרן'       UNION ALL
    SELECT 'PRJ-002', 'BenQ MW560',                     'מקרן'       UNION ALL
    SELECT 'AUD-001', 'מיקרופון אלחוטי Rode Wireless GO II', 'ציוד שמע' UNION ALL
    SELECT 'AUD-002', 'רמקול נייד JBL Charge 5',        'ציוד שמע'   UNION ALL
    SELECT 'MES-001', 'מולטימטר Fluke 117',             'ציוד מדידה' UNION ALL
    SELECT 'MES-002', 'אוסצילוסקופ Rigol DS1054Z',      'ציוד מדידה' UNION ALL
    SELECT 'MES-003', 'ספק כוח מעבדתי Korad KA3005D',   'ציוד מדידה' UNION ALL
    SELECT 'DEV-001', 'ערכת Arduino Uno Starter',       'ערכת פיתוח' UNION ALL
    SELECT 'DEV-002', 'ערכת Arduino Uno Starter',       'ערכת פיתוח' UNION ALL
    SELECT 'DEV-003', 'Raspberry Pi 5 Kit',             'ערכת פיתוח' UNION ALL
    SELECT 'TAB-001', 'iPad 10th Gen',                  'טאבלט'      UNION ALL
    SELECT 'TAB-002', 'Samsung Galaxy Tab S9 FE',       'טאבלט'      UNION ALL
    SELECT 'OTH-001', 'כבל HDMI 5 מטר',                 'אחר'        UNION ALL
    SELECT 'OTH-002', 'מפצל USB-C',                     'אחר'
) v
JOIN categories c ON c.name = v.cat;

SELECT (SELECT COUNT(*) FROM students) AS students,
       (SELECT COUNT(*) FROM categories) AS categories,
       (SELECT COUNT(*) FROM items) AS items;

-- ======================= חלק 3: השאלות, החזרות ומצבים לדוגמה =======================
USE equipment_loans;

-- אנשי צוות נוספים (שני התפקידים שמוגדרים ב-chk_staff_role)
INSERT INTO staff (full_name, email, staff_role) VALUES
    ('יוסי מנהל מחסן', 'yossi.wh@college.ac.il', 'warehouse_manager'),
    ('רונית מנהלת מערכת', 'ronit.admin@college.ac.il', 'admin');

SET @wh := (SELECT staff_id FROM staff WHERE email = 'warehouse@college.ac.il');

-- הזמנות (כולן נכנסות כ-awaiting_pickup, והטריגר trg_check_new_loan בודק כל אחת)
INSERT INTO loans (student_id, item_id, pickup_date, return_date)
SELECT s.student_id, i.item_id, CURRENT_DATE + INTERVAL v.p DAY, CURRENT_DATE + INTERVAL v.r DAY
FROM (
    SELECT '200000017' AS nid, 'LAP-003' AS bc,  -5 AS p,  1 AS r UNION ALL  -- נועה: מושאל, מחזירה מחר → תזכורת
    SELECT '200000025',        'CAM-002',        -7,      -2       UNION ALL  -- איתי: מושאל, באיחור → התראת איחור
    SELECT '200000033',        'CAM-003',       -10,      -6       UNION ALL  -- מאיה: הוחזר תקין
    SELECT '200000041',        'PRJ-001',        -9,      -4       UNION ALL  -- דניאל: הוחזר פגום → פריט בבדיקה
    SELECT '200000058',        'TAB-001',         0,       3       UNION ALL  -- שירה: ממתינה לאיסוף היום (לבדיקת מסירה)
    SELECT '200000066',        'DEV-001',         2,       5       UNION ALL  -- עומר: הזמנה עתידית
    SELECT '200000074',        'AUD-001',        -1,       2       UNION ALL  -- יעל: לא נאספה אתמול → תבוטל ב-cancel_uncollected
    SELECT '200000082',        'MES-001',         3,       6       UNION ALL  -- אורי: 3 הזמנות פעילות (המקסימום)
    SELECT '200000082',        'MES-002',         3,       6       UNION ALL
    SELECT '200000082',        'DEV-003',         3,       6
) v
JOIN students s ON s.national_id = v.nid
JOIN items    i ON i.barcode     = v.bc;

-- מסירה (S2.1): ארבע ההשאלות הראשונות נאספו בתאריך האיסוף
UPDATE loans l JOIN items i USING (item_id)
   SET l.status = 'on_loan', l.picked_up_at = TIMESTAMP(l.pickup_date, '09:30:00'), l.picked_up_by = @wh
 WHERE i.barcode IN ('LAP-003', 'CAM-002', 'CAM-003', 'PRJ-001');

-- החזרות (S2.2 / S2.3): הטריגר trg_apply_return מעדכן השאלה, פריט, התראה ויומן
-- (מזהה ההשאלה נשמר קודם במשתנה: אסור ש-INSERT ... SELECT יקרא מ-loans כשהטריגר מעדכן אותה)
SET @loan_ok  := (SELECT l.loan_id FROM loans l JOIN items i USING (item_id) WHERE i.barcode = 'CAM-003');
SET @loan_bad := (SELECT l.loan_id FROM loans l JOIN items i USING (item_id) WHERE i.barcode = 'PRJ-001');

INSERT INTO returns (loan_id, item_condition, description, recorded_by, recorded_at) VALUES
    (@loan_ok, 'ok', NULL, @wh, TIMESTAMP(CURRENT_DATE - INTERVAL 6 DAY, '12:00:00'));
INSERT INTO returns (loan_id, item_condition, description, recorded_by, recorded_at) VALUES
    (@loan_bad, 'damaged', 'העדשה של המקרן סדוקה, כבל החשמל תקין', @wh, TIMESTAMP(CURRENT_DATE - INTERVAL 4 DAY, '15:45:00'));

-- U5: סטודנטית חסומה ידנית; U4: פריט שהוצא משימוש
UPDATE students SET is_blocked = TRUE WHERE national_id = '200000090';   -- תמר פרידמן
UPDATE items    SET status = 'retired' WHERE barcode = 'OTH-002';

-- סיכום
SELECT status, COUNT(*) AS loans FROM loans GROUP BY status ORDER BY status;
SELECT status, COUNT(*) AS items FROM items GROUP BY status ORDER BY status;
SELECT * FROM loans_to_notify;

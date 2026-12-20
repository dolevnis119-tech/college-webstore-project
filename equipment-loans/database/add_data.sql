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

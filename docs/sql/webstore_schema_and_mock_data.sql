-- =====================================================================
-- WebStore – מבנה בסיס הנתונים + נתוני דמה (MySQL 8)
-- המבנה תואם בדיוק לישויות JPA בקוד (com.example.sapir.webstore.entity),
-- כפי ש-Hibernate יוצר אותן עם spring.jpa.hibernate.ddl-auto=update.
--
-- הרצה:  mysql -u root -p < webstore_schema_and_mock_data.sql
--   או: לפתוח ב-MySQL Workbench ולהריץ את כל הקובץ (⚡).
--
-- הסקריפט בטוח להרצה חוזרת: הוא לא מוחק טבלאות ולא דורס נתונים קיימים
-- (CREATE ... IF NOT EXISTS ו-INSERT IGNORE עם מזהים קבועים).
-- אחרי ההרצה אפשר להפעיל את האפליקציה (פורט 8080) והיא תעבוד מול הנתונים האלה.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS webstore CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE webstore;

-- ---------------------------------------------------------------------
-- טבלאות
-- ---------------------------------------------------------------------

-- Category.java
CREATE TABLE IF NOT EXISTS categories (
    id    BIGINT AUTO_INCREMENT PRIMARY KEY,
    name  VARCHAR(255) NOT NULL,
    CONSTRAINT uk_categories_name UNIQUE (name)
);

-- Product.java
CREATE TABLE IF NOT EXISTS products (
    id              BIGINT AUTO_INCREMENT PRIMARY KEY,
    name            VARCHAR(120)   NOT NULL,
    description     VARCHAR(1000)  NULL,
    price           DECIMAL(10,2)  NOT NULL,
    stock_quantity  INT            NOT NULL,
    CONSTRAINT chk_products_price CHECK (price >= 0),          -- @DecimalMin("0.00")
    CONSTRAINT chk_products_stock CHECK (stock_quantity >= 0)  -- @Min(0)
);

-- Product.categories  (@ManyToMany  →  טבלת קישור)
CREATE TABLE IF NOT EXISTS product_categories (
    product_id   BIGINT NOT NULL,
    category_id  BIGINT NOT NULL,
    PRIMARY KEY (product_id, category_id),
    CONSTRAINT fk_pc_product  FOREIGN KEY (product_id)  REFERENCES products (id),
    CONSTRAINT fk_pc_category FOREIGN KEY (category_id) REFERENCES categories (id)
);

-- StoreUser.java
CREATE TABLE IF NOT EXISTS store_users (
    id        BIGINT AUTO_INCREMENT PRIMARY KEY,
    username  VARCHAR(60)  NOT NULL,
    email     VARCHAR(150) NOT NULL,
    CONSTRAINT uk_store_users_username UNIQUE (username),
    CONSTRAINT uk_store_users_email    UNIQUE (email)
);

-- ShoppingCart.java  (עגלה אחת לכל משתמש: user_id ייחודי → קשר 1:1)
CREATE TABLE IF NOT EXISTS shopping_carts (
    id       BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id  BIGINT NOT NULL,
    CONSTRAINT uk_shopping_carts_user UNIQUE (user_id),
    CONSTRAINT fk_cart_user FOREIGN KEY (user_id) REFERENCES store_users (id)
);

-- CartItem.java
CREATE TABLE IF NOT EXISTS cart_items (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    cart_id     BIGINT NOT NULL,
    product_id  BIGINT NOT NULL,
    quantity    INT    NOT NULL,
    CONSTRAINT chk_cart_items_qty CHECK (quantity >= 1),       -- @Min(1)
    CONSTRAINT fk_cart_items_cart    FOREIGN KEY (cart_id)    REFERENCES shopping_carts (id),
    CONSTRAINT fk_cart_items_product FOREIGN KEY (product_id) REFERENCES products (id)
);

-- CustomerOrder.java  (status = OrderStatus.java, נשמר כטקסט)
CREATE TABLE IF NOT EXISTS customer_orders (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id     BIGINT      NOT NULL,
    created_at  DATETIME(6) NOT NULL,
    status      ENUM('PENDING','PAID','SHIPPED','CANCELLED') NOT NULL DEFAULT 'PENDING',
    CONSTRAINT fk_orders_user FOREIGN KEY (user_id) REFERENCES store_users (id)
);

-- OrderItem.java  (price_at_purchase = המחיר ביום הקנייה, לא משתנה אם מחיר המוצר משתנה)
CREATE TABLE IF NOT EXISTS order_items (
    id                 BIGINT AUTO_INCREMENT PRIMARY KEY,
    order_id           BIGINT        NOT NULL,
    product_id         BIGINT        NOT NULL,
    quantity           INT           NOT NULL,
    price_at_purchase  DECIMAL(10,2) NOT NULL,
    CONSTRAINT chk_order_items_qty   CHECK (quantity >= 1),
    CONSTRAINT chk_order_items_price CHECK (price_at_purchase >= 0),
    CONSTRAINT fk_order_items_order   FOREIGN KEY (order_id)   REFERENCES customer_orders (id),
    CONSTRAINT fk_order_items_product FOREIGN KEY (product_id) REFERENCES products (id)
);

-- ---------------------------------------------------------------------
-- נתוני דמה
-- ---------------------------------------------------------------------

INSERT IGNORE INTO categories (id, name) VALUES
    (1, 'רהיטים'),
    (2, 'מטבח'),
    (3, 'עיצוב הבית'),
    (4, 'גינה'),
    (5, 'מבצעים');

INSERT IGNORE INTO products (id, name, description, price, stock_quantity) VALUES
    (1,  'שולחן אוכל מעץ אלון',   'שולחן מלא מעץ אלון, 180x90 ס"מ, ל-6 סועדים',       2490.00, 4),
    (2,  'כיסא עץ מרופד',         'כיסא אוכל מעץ בוק עם ריפוד בד אפור',              349.90, 24),
    (3,  'מדף קיר צף',            'מדף עץ אגוז 80 ס"מ, כולל ברגים',                  129.00, 40),
    (4,  'קרש חיתוך מעץ זית',     'קרש חיתוך בעבודת יד, 40x25 ס"מ',                   159.00, 15),
    (5,  'סט כפות עץ לבישול',     '5 כפות עץ במבוק',                                  59.90,  60),
    (6,  'קערת הגשה מעץ',         'קערת סלט מעץ מנגו, קוטר 30 ס"מ',                   119.00, 0),
    (7,  'מנורת שולחן עץ',        'מנורת לילה עם בסיס עץ ואהיל פשתן',                 229.00, 9),
    (8,  'מסגרת תמונה עץ',        'מסגרת 30x40 מעץ טבעי',                             79.00,  33),
    (9,  'ספסל גינה',             'ספסל עץ טיק לחוץ, 150 ס"מ',                        1290.00, 3),
    (10, 'עציץ עץ מוגבה',         'ארגז שתילה מוגבה מעץ אורן מטופל',                  399.00, 7),
    (11, 'שידת לילה',             'שידה עם מגירה אחת, עץ אלון',                       690.00, 2),
    (12, 'מגש הגשה עם ידיות',     'מגש עץ שיטה 45 ס"מ',                               99.00,  1);

INSERT IGNORE INTO product_categories (product_id, category_id) VALUES
    (1, 1), (2, 1), (3, 3), (4, 2), (5, 2), (5, 5), (6, 2),
    (7, 3), (8, 3), (8, 5), (9, 4), (9, 1), (10, 4), (11, 1), (12, 2), (12, 5);

INSERT IGNORE INTO store_users (id, username, email) VALUES
    (1, 'dana',   'dana@example.com'),
    (2, 'yossi',  'yossi@example.com'),
    (3, 'michal', 'michal@example.com'),
    (4, 'avi',    'avi@example.com'),
    (5, 'noa',    'noa@example.com');

-- עגלות: לכל משתמש לכל היותר עגלה אחת
INSERT IGNORE INTO shopping_carts (id, user_id) VALUES
    (1, 1), (2, 2), (3, 3), (4, 4);

INSERT IGNORE INTO cart_items (id, cart_id, product_id, quantity) VALUES
    (1, 1, 2, 4),    -- דנה: 4 כיסאות
    (2, 1, 1, 1),    -- דנה: שולחן
    (3, 2, 5, 2),    -- יוסי: 2 סטים של כפות
    (4, 3, 12, 3);   -- מיכל: 3 מגשים, אבל במלאי יש רק 1 → הזמנה מהעגלה תיכשל (409)
-- עגלה 4 (אבי) ריקה → הזמנה ממנה תיכשל (400)

INSERT IGNORE INTO customer_orders (id, user_id, created_at, status) VALUES
    (1, 2, NOW() - INTERVAL 20 DAY, 'SHIPPED'),
    (2, 3, NOW() - INTERVAL 6 DAY,  'PAID'),
    (3, 5, NOW() - INTERVAL 1 DAY,  'PENDING'),
    (4, 1, NOW() - INTERVAL 40 DAY, 'CANCELLED');

INSERT IGNORE INTO order_items (id, order_id, product_id, quantity, price_at_purchase) VALUES
    (1, 1, 3, 2, 119.00),   -- המחיר היום 129, ביום הקנייה היה 119
    (2, 1, 8, 1, 79.00),
    (3, 2, 9, 1, 1290.00),
    (4, 3, 4, 1, 159.00),
    (5, 3, 5, 3, 59.90),
    (6, 4, 7, 1, 229.00);

-- סיכום
SELECT (SELECT COUNT(*) FROM products)        AS products,
       (SELECT COUNT(*) FROM categories)      AS categories,
       (SELECT COUNT(*) FROM store_users)     AS users,
       (SELECT COUNT(*) FROM shopping_carts)  AS carts,
       (SELECT COUNT(*) FROM customer_orders) AS orders;

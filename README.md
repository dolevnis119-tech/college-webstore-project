# WebStore & Equipment Loans

Two Spring Boot + MySQL college projects in one repository:

- **WebStore** (repository root, port 8080): a REST API for an online store with products, categories, shopping carts and orders, plus a single-page front end.
- **Equipment Loans** (`equipment-loans/`, port 8081): a Hebrew (RTL) system for the college equipment warehouse. Students book equipment, and the warehouse manager hands it over and receives it back. All loan rules (7 days at most, 3 items at most, no overlapping bookings, blocked or late students) are enforced in MySQL triggers and stored procedures.

<div align="center">
	<code><img width="50" src="https://raw.githubusercontent.com/marwin1991/profile-technology-icons/refs/heads/main/icons/java.png" alt="Java" title="Java"/></code>
	<code><img width="50" src="https://raw.githubusercontent.com/marwin1991/profile-technology-icons/refs/heads/main/icons/spring_boot.png" alt="Spring Boot" title="Spring Boot"/></code>
	<code><img width="50" src="https://raw.githubusercontent.com/marwin1991/profile-technology-icons/refs/heads/main/icons/rest.png" alt="REST" title="REST"/></code>
	<code><img width="50" src="https://raw.githubusercontent.com/marwin1991/profile-technology-icons/refs/heads/main/icons/mysql.png" alt="MySQL" title="MySQL"/></code>
</div>

## Documentation

[`docs/index.html`](docs/index.html) is the full project documentation in Hebrew: entity relationship diagrams, the endpoint list, the permissions table, the traceability matrix and the test plan. Download it and open it in a browser.

## Run locally on Windows

Install Java 21 and MySQL 8.0.16 or newer.

### 1. Create the databases

```powershell
mysql -u root -p < docs\sql\webstore_schema_and_mock_data.sql
mysql -u root -p < docs\sql\equipment_loans_full.sql
```

`webstore_schema_and_mock_data.sql` is safe to run again: it never drops or overwrites data. `equipment_loans_full.sql` **drops and recreates** the `equipment_loans` database, so run it on a test machine.

### 2. Set the database password

Copy `.env.example` to `.env` in the repository root and in `equipment-loans/`, and write your MySQL root password after `DB_PASSWORD=`. The `.env` files are git-ignored.

### 3. Start the apps

```powershell
# WebStore
.\mvnw.cmd spring-boot:run
```

Open [WebStore](http://localhost:8080).

```powershell
# Equipment Loans, in a second PowerShell window
cd equipment-loans
.\mvnw.cmd spring-boot:run
```

Open [Equipment Loans](http://localhost:8081) and choose **סטודנט** (student) or **מנהל מחסן** (warehouse manager) at the top.

## WebStore API

| Method | Path | Description |
|---|---|---|
| GET | `/api/products` | All products |
| GET | `/api/products/{id}` | One product |
| POST | `/api/products` | Create a product |
| PUT | `/api/products/{id}` | Update a product |
| DELETE | `/api/products/{id}` | Delete a product |
| POST | `/api/products/{productId}/categories/{categoryId}` | Add a product to a category |
| GET | `/api/categories` | All categories |
| POST | `/api/categories` | Create a category |

Shopping carts and orders have service logic (`ShoppingCartService`, `CustomerOrderService`) but no controller yet.

## Equipment Loans API

| Method | Path | Description |
|---|---|---|
| GET | `/api/items/available?from&to&category` | Items free for a date range |
| POST | `/api/loans` | Book an item |
| GET | `/api/loans?studentId` | All loans, or one student's |
| POST | `/api/loans/pickup` | Hand over by barcode and student ID |
| POST | `/api/loans/{id}/return` | Record a return with the item's condition |
| GET | `/api/notifications/due` | Reminders and overdue notices for today |
| POST | `/api/loans/cancel-uncollected` | Cancel bookings nobody collected (also runs Sun–Thu at 20:05) |
| GET / POST / PATCH | `/api/items` | Equipment catalog |

A rule the database rejects comes back as HTTP 400 with `{"error": "..."}`.

## Verification

Run the database rule tests after creating `equipment_loans`. Ten of the fourteen checks are expected to fail with the message written next to them.

```powershell
mysql -u root -p --force equipment_loans < docs\sql\equipment_loans_tests.sql
```

## Not included yet

- Sign-in and role-based permissions (the roles exist in the `staff` table, but nothing checks them).
- Sending e-mail reminders: the app lists them instead.
- REST endpoints for WebStore carts, orders and users.

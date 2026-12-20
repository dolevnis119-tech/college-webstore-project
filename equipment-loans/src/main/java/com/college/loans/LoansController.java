package com.college.loans;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

import org.springframework.dao.DataAccessException;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.web.bind.annotation.*;

// The business rules (7 days, 3 items, no overlap, required description, item status after
// return, audit log) live in the database triggers of equipment_loans. This class only
// passes requests through and turns a rejected rule into a 400 with its message.
@RestController
@RequestMapping("/api")
public class LoansController {

    private final JdbcTemplate db;

    public LoansController(JdbcTemplate db) {
        this.db = db;
    }

    record NewLoan(int studentId, int itemId, LocalDate pickupDate, LocalDate returnDate) {}
    record Pickup(String barcode, String nationalId, int staffId) {}
    record Return(String condition, String description, int staffId) {}
    record NewItem(String barcode, String name, int categoryId) {}
    record ItemStatus(String status) {}

    @GetMapping("/categories")
    public List<Map<String, Object>> categories() {
        return db.queryForList("SELECT category_id, name FROM categories ORDER BY name");
    }

    @GetMapping("/students")
    public List<Map<String, Object>> students() {
        return db.queryForList("SELECT student_id, national_id, full_name FROM students ORDER BY full_name");
    }

    @GetMapping("/staff")
    public List<Map<String, Object>> staff() {
        return db.queryForList("SELECT staff_id, full_name FROM staff ORDER BY full_name");
    }

    // U1 / S1.1: what is free for these dates
    @GetMapping("/items/available")
    public List<Map<String, Object>> available(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) Integer category) {
        return db.queryForList("CALL available_items(?, ?, ?)", from, to, category);
    }

    // U4: catalog
    @GetMapping("/items")
    public List<Map<String, Object>> items() {
        return db.queryForList("""
                SELECT i.item_id, i.barcode, i.name, i.status, c.name AS category
                FROM items i JOIN categories c USING (category_id)
                ORDER BY c.name, i.name""");
    }

    @PostMapping("/items")
    public void addItem(@RequestBody NewItem item) {
        db.update("INSERT INTO items (barcode, name, category_id) VALUES (?, ?, ?)",
                item.barcode(), item.name(), item.categoryId());
    }

    @PatchMapping("/items/{id}")
    public void setItemStatus(@PathVariable int id, @RequestBody ItemStatus body) {
        db.update("UPDATE items SET status = ? WHERE item_id = ?", body.status(), id);
    }

    // U1 / S1.2: book (the trigger rejects >7 days, >3 items, overlaps, blocked or late students)
    @PostMapping("/loans")
    public void book(@RequestBody NewLoan loan) {
        db.update("INSERT INTO loans (student_id, item_id, pickup_date, return_date) VALUES (?, ?, ?, ?)",
                loan.studentId(), loan.itemId(), loan.pickupDate(), loan.returnDate());
    }

    @GetMapping("/loans")
    public List<Map<String, Object>> loans(@RequestParam(required = false) Integer studentId) {
        return db.queryForList("""
                SELECT l.loan_id, s.full_name AS student, s.national_id, i.barcode, i.name AS item,
                       DATE_FORMAT(l.pickup_date, '%Y-%m-%d') AS pickup_date,
                       DATE_FORMAT(l.return_date, '%Y-%m-%d') AS return_date,
                       l.status, (l.status = 'on_loan' AND l.return_date < CURRENT_DATE) AS overdue
                FROM loans l
                JOIN students s USING (student_id)
                JOIN items i USING (item_id)
                WHERE (? IS NULL OR l.student_id = ?)
                ORDER BY l.pickup_date DESC, l.loan_id DESC""", studentId, studentId);
    }

    // S2.1: hand over by barcode + student ID, only for a booking that starts today
    @PostMapping("/loans/pickup")
    public void pickup(@RequestBody Pickup p) {
        int updated = db.update("""
                UPDATE loans l
                JOIN items i USING (item_id)
                JOIN students s USING (student_id)
                SET l.status = 'on_loan', l.picked_up_at = NOW(), l.picked_up_by = ?
                WHERE i.barcode = ? AND s.national_id = ?
                  AND l.status = 'awaiting_pickup' AND l.pickup_date = CURRENT_DATE""",
                p.staffId(), p.barcode(), p.nationalId());
        if (updated == 0) {
            throw new IllegalArgumentException("אין הזמנה תואמת להיום עבור הפריט והסטודנט האלה");
        }
    }

    // S2.2 / S2.3: the trigger marks the loan returned, sets the item status and queues the receipt
    @PostMapping("/loans/{id}/return")
    public void giveBack(@PathVariable int id, @RequestBody Return r) {
        String description = r.description() == null || r.description().isBlank() ? null : r.description();
        db.update("INSERT INTO returns (loan_id, item_condition, description, recorded_by) VALUES (?, ?, ?, ?)",
                id, r.condition(), description, r.staffId());
    }

    // U3: who needs a reminder (tomorrow) or an overdue notice today.
    // shortcut: shows the list instead of sending e-mail, add SMTP when the college gives a mail account
    @GetMapping("/notifications/due")
    public List<Map<String, Object>> due() {
        return db.queryForList("""
                SELECT loan_id, full_name, email, item_name,
                       DATE_FORMAT(return_date, '%Y-%m-%d') AS return_date, notify_type
                FROM loans_to_notify ORDER BY return_date""");
    }

    // S1.3: cancel bookings nobody collected. Runs by itself Sun-Thu at 20:05, after closing time.
    @PostMapping("/loans/cancel-uncollected")
    public Map<String, Object> cancelUncollected() {
        return db.queryForMap("CALL cancel_uncollected()");
    }

    @Scheduled(cron = "0 5 20 * * SUN-THU")
    public void cancelUncollectedNightly() {
        cancelUncollected();
    }

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<Map<String, String>> rejected(DataAccessException e) {
        return ResponseEntity.badRequest().body(Map.of("error", e.getMostSpecificCause().getMessage()));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> badRequest(IllegalArgumentException e) {
        return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
    }
}

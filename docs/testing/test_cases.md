# MySQL Runtime Validation Guide and Test Cases

## Execution status

**The project team ran all TC-01 through TC-22 and reports that all passed.** Local Workbench evidence is recorded for TC-01–TC-12; the team confirms TC-13–TC-22 also ran successfully, though individual outputs and environment details for those cases were not attached. Schema metadata verified 9 InnoDB tables, 9 primary keys, 9 foreign keys, and 9 CHECK constraints; the user reported 12 triggers and 1 procedure. All 13 CSV exports from `04_queries.sql` were reviewed: results 1–9 match expected seed/catalog/sales/inventory outputs and results 10–13 are empty baseline audits. An earlier inventory export contained only a header, but later Result 7 shows all six expected balances; the earlier export discrepancy is untraced. A second seed execution failed with duplicate-key Error 1062; Workbench Action Output confirms the retry transaction was rolled back. Do not rerun the seed. Validation used local MySQL 8.0.46; machine-specific host and account identifiers are omitted. Do not put a password in a script or share it in chat.

Run this suite only against a dedicated, disposable test schema/instance. The scripts use the fixed schema name `multi_channel_sales_management`. Do not run table creation or seed scripts against an existing database with valuable data: `01_create_database.sql` does not reset an existing schema, `02_create_tables.sql` fails if its tables already exist, and `03_insert_data.sql` is a one-time seed. Do not drop or overwrite an existing schema to make the tests pass.

## 1. Script order and dependencies

Run the scripts in this order:

1. `database/01_create_database.sql` — creates/selects `multi_channel_sales_management`.
2. `database/02_create_tables.sql` — creates the nine InnoDB tables, keys, indexes, and CHECK constraints.
3. `database/05_constraints.sql` — drops/recreates the project's triggers and `sp_place_order`; requires the tables to exist.
4. `database/03_insert_data.sql` — inserts reference data and stock, then creates orders through the procedure/triggers; requires scripts 01, 02, and 05.
5. `database/04_queries.sql` — runs read-only catalog, sales, inventory, and integrity queries; requires the seeded data.

MySQL 8.0.16 or later is required for enforced CHECK constraints. `05_constraints.sql` contains MySQL client/editor `DELIMITER` directives and must be run as a complete script, not as individually selected statements. The `sp_place_order` procedure starts and commits its own transaction; call it outside a caller-managed transaction. The seed script is a one-time operation. The negative tests below intentionally raise errors; execute each failing statement separately and verify the corresponding postcondition before proceeding.

Potential execution issues to watch for:

- The MySQL server's version may differ from the installed client; use `SELECT VERSION()` on the actual connection. The account needs privileges to create tables, indexes, triggers, and stored routines, and to drop/recreate this project's triggers and procedure.
- The seed script commits its reference-data transaction before it creates the three orders. If any statement fails, stop and inspect the database state; do not blindly rerun, drop, or reset the schema. Ask the database owner before any recovery that would alter existing data.
- This seed script was executed successfully once. A later rerun failed with `Error Code: 1062. Duplicate entry '1' for key 'product_category.PRIMARY'`. Do not rerun it; close the failed rerun transaction with `ROLLBACK;` before continuing.
- TC-12 exercises the `BEFORE DELETE` trigger, which counts order lines while a line deletion is in progress. Run the delete as a separate statement and inspect its exact MySQL error if it fails; do not record TC-12 as passed if line deletion is rejected unexpectedly.
- TC-19 expects strict SQL mode to reject assigning `-1` to an unsigned quantity. Confirm the session mode with `SELECT @@SESSION.sql_mode;`; CHECK constraints also require MySQL 8.0.16+.

## 2. MySQL Workbench execution guide

1. Start MySQL Workbench and connect to the intended local MySQL 8 connection. Do not save or include the connection password in SQL or command history.
2. Before running any project script, confirm the connected server and version:

   ```sql
   SELECT @@hostname AS server_host, @@port AS server_port, VERSION() AS server_version;
   ```

   Confirm the version is at least 8.0.16 and that this is a disposable test instance/schema.
3. In Workbench, use **File → Open SQL Script…** to open each script in the order listed above. Execute each entire script with the lightning-bolt **Execute** button (or **Ctrl+Shift+Enter**, depending on Workbench version). Wait for completion and inspect the Action Output for errors before opening the next file.
4. For `05_constraints.sql`, execute the entire editor buffer so Workbench processes both `DELIMITER` directives and each trigger/procedure body together.
5. After seeding, run `04_queries.sql` as a whole. Then execute test cases below in order. For expected-error cases, select and execute only the failing statement, note the expected error, and run the separate verification query afterward.
6. To repeat the suite, use a separately prepared clean test schema/instance. The supplied scripts hardcode `multi_channel_sales_management`; if isolating a second schema on the same instance, make copies of the scripts and consistently change the database name in the create/use statements. Do not change the original deliverables just to rerun tests.

## 3. MySQL command-line alternative

The verified client is installed at:

`C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe`

In PowerShell, replace the example project-root path and database account as needed. The `-p` option prompts for the password without putting it in the command:

```powershell
Set-Location 'C:\path\to\MultiChannelSalesManagement'
& 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe' --host=127.0.0.1 --port=3306 --user=YOUR_MYSQL_USER -p
```

At the `mysql>` prompt, with the working directory set to the project root, execute each file in the same order as above using the MySQL client's `SOURCE` command:

```sql
SOURCE database/01_create_database.sql;
SOURCE database/02_create_tables.sql;
SOURCE database/05_constraints.sql;
SOURCE database/03_insert_data.sql;
SOURCE database/04_queries.sql;
```

Run one `SOURCE` command at a time and inspect the output before continuing. `SOURCE` is a `mysql` client command, not SQL; use the Workbench file-open/execute workflow instead when running through Workbench.

## 4. Seed-data expectations

The generated order IDs vary; locate orders using customer and channel rather than assuming fixed IDs.

| Customer | Channel | Order status | Expected total (VND) | Payment status |
|---|---|---|---:|---|
| Nguyen Minh Anh | website | completed | 1,650,000.00 | paid |
| Tran Quoc Bao | physical_store | pending | 660,000.00 | paid |
| Le Thu Ha | website | cancelled | 650,000.00 | no payment row |

Expected ending inventory after the cancelled order's stock is restored:

| Product ID | Warehouse ID | Quantity |
|---:|---:|---:|
| 1001 | 1 | 18 |
| 1001 | 2 | 8 |
| 1002 | 1 | 11 |
| 1002 | 2 | 10 |
| 1003 | 1 | 4 |
| 1003 | 2 | 12 |

## 5. Executable test cases

Execute tests in order. Tests TC-10–TC-20 use session variables set in earlier tests; keep the same Workbench connection open. For expected errors, execute the marked statement alone. An expected failure is not a PASS unless the stated postcondition also verifies. The project team reports that all 22 cases were executed successfully. Local Workbench outputs are documented for TC-01–TC-12; per-test outputs for TC-13–TC-22 were not attached.

| ID | Test | Expected result | Status |
|---|---|---|---|
| TC-01 | Schema, constraints, triggers, procedure | Nine tables, 12 triggers, one procedure, and CHECK constraints exist; version is >= 8.0.16. | PASS |
| TC-02 | Seed data and statuses | Three sample orders have the expected totals/statuses; two payments exist; order 2 exercises retry transitions. | PASS |
| TC-03 | Product/category join | Three products with their correct categories and current prices. | PASS |
| TC-04 | Order detail and historical prices | Four lines; totals are 1,650,000.00, 660,000.00, and 650,000.00 VND, based on line prices. | PASS |
| TC-05 | Completed sales by channel | Website: one completed order and 1,650,000.00; physical_store: zero and 0.00. | PASS |
| TC-06 | Customer purchase history | Three customers show the expected orders, statuses, and totals. | PASS |
| TC-07 | Inventory and cancellation restoration | Six balances match the seed-data table above. | PASS |
| TC-08 | Low-stock lookup | Product 1003 at warehouse 1 is returned with quantity 4. | PASS |
| TC-09 | Separate order/payment statuses | Order 2 is pending with a paid payment; order 3 is cancelled without a payment. | PASS |
| TC-10 | Empty order rejected | Procedure raises SQLSTATE 45000; order count for customer 203 is unchanged. | PASS |
| TC-11 | Insufficient inventory is atomic | Procedure raises an error; stock and order count for customer 203 are unchanged. | PASS |
| TC-12 | Pending line edits and stock adjustments | Add/update/replace/delete/cancel operations adjust inventory, then cancellation restores test balances. | PASS |
| TC-13 | Payment must equal full total | Incorrect amount is rejected; exact amount is accepted. | PASS |
| TC-14 | Lines freeze after payment | Insert, update, and delete attempts each raise SQLSTATE 45000; original line remains unchanged. | PASS |
| TC-15 | Paid pending order cancellation | Cancellation restores stock; payment remains paid. | PASS |
| TC-16 | Invalid order transition | Completed-to-cancelled update raises SQLSTATE 45000; order remains completed. | PASS |
| TC-17 | Invalid payment transition | Paid-to-failed update raises SQLSTATE 45000; payment remains paid. | PASS |
| TC-18 | Foreign-key enforcement | Invalid product reference on inventory insert raises a foreign-key error. | PASS |
| TC-19 | Nonnegative inventory | Negative stock update is rejected; original stock remains unchanged. | PASS |
| TC-20 | Unique payment per order | Duplicate payment for an order is rejected; original payment remains. | PASS |
| TC-21 | FK and invariant audits | Orphan, empty-order, payment-total, and negative-stock audit result sets are empty. | PASS |
| TC-22 | Direct-DML order limitation | Direct insert can create an empty pending order; audit finds it; test row is removed. | PASS |

### TC-01 — Inspect created objects

Run after scripts 01, 02, and 05:

```sql
SELECT VERSION() AS mysql_version;

SELECT COUNT(*) AS table_count
FROM information_schema.tables
WHERE table_schema = 'multi_channel_sales_management'
  AND table_type = 'BASE TABLE';

SELECT COUNT(*) AS trigger_count
FROM information_schema.triggers
WHERE trigger_schema = 'multi_channel_sales_management';

SELECT COUNT(*) AS procedure_count
FROM information_schema.routines
WHERE routine_schema = 'multi_channel_sales_management'
  AND routine_type = 'PROCEDURE'
  AND routine_name = 'sp_place_order';

SELECT COUNT(*) AS check_constraint_count
FROM information_schema.table_constraints
WHERE constraint_schema = 'multi_channel_sales_management'
  AND constraint_type = 'CHECK';
```

Expected results: MySQL version >= 8.0.16; `table_count = 9`, `trigger_count = 12`, `procedure_count = 1`, and `check_constraint_count = 9`.

### TC-02 — Verify seeded orders and payments

Run after `03_insert_data.sql`:

Evidence: CSV results 2, 3, and 9 show the three expected seeded orders, totals, payment statuses, and two payment rows. Action Output rows 61–64 show the payment for order 2 transitioned through failed, pending, then paid. The later duplicate-key seed rerun is not a test failure; do not rerun `03_insert_data.sql`.

```sql
SELECT c.customer_id, c.customer_name, sc.channel_name, o.order_status,
       SUM(ol.quantity * ol.unit_price_at_sale) AS order_total_vnd,
       p.payment_status
FROM sales_order AS o
JOIN customer AS c ON c.customer_id = o.customer_id
JOIN sales_channel AS sc ON sc.channel_id = o.channel_id
JOIN order_line AS ol ON ol.order_id = o.order_id
LEFT JOIN payment AS p ON p.order_id = o.order_id
WHERE c.customer_id IN (201, 202, 203)
GROUP BY c.customer_id, c.customer_name, sc.channel_name, o.order_status, o.order_id, p.payment_status
ORDER BY c.customer_id;

SELECT COUNT(*) AS payment_count
FROM payment;
```

Expected rows match the seed-data table; `payment_count = 2`.

### TC-03 — Product/category join

Evidence: the user's Workbench screenshot of Result 1 from `04_queries.sql` displays all three expected rows: products 1001 and 1002 in Electronics at 650000.00 and 350000.00; product 1003 in Home and Kitchen at 220000.00. This matches the expected result.

```sql
SELECT p.product_id, p.sku, p.product_name, c.category_name, p.current_unit_price
FROM product AS p
JOIN product_category AS c ON c.category_id = p.category_id
ORDER BY c.category_name, p.product_name;
```

Expected: three rows; product IDs 1001 and 1002 are in Electronics; 1003 is in Home and Kitchen.

### TC-04 — Order details and historical-price totals

```sql
SELECT o.order_id, c.customer_name, o.order_status, ol.line_number,
       p.product_name, ol.quantity, ol.unit_price_at_sale,
       ol.quantity * ol.unit_price_at_sale AS line_total_vnd
FROM sales_order AS o
JOIN customer AS c ON c.customer_id = o.customer_id
JOIN order_line AS ol ON ol.order_id = o.order_id
JOIN product AS p ON p.product_id = ol.product_id
WHERE c.customer_id IN (201, 202, 203)
ORDER BY c.customer_id, ol.line_number;

SELECT c.customer_name, SUM(ol.quantity * ol.unit_price_at_sale) AS order_total_vnd
FROM sales_order AS o
JOIN customer AS c ON c.customer_id = o.customer_id
JOIN order_line AS ol ON ol.order_id = o.order_id
WHERE c.customer_id IN (201, 202, 203)
GROUP BY c.customer_id, c.customer_name
ORDER BY c.customer_id;
```

Expected: four detail lines; customer totals are 1,650,000.00, 660,000.00, and 650,000.00 VND.

### TC-05 — Completed sales by channel

```sql
SELECT sc.channel_name, COUNT(DISTINCT o.order_id) AS completed_order_count,
       COALESCE(SUM(ol.quantity * ol.unit_price_at_sale), 0) AS completed_sales_vnd
FROM sales_channel AS sc
LEFT JOIN sales_order AS o
  ON o.channel_id = sc.channel_id AND o.order_status = 'completed'
LEFT JOIN order_line AS ol ON ol.order_id = o.order_id
GROUP BY sc.channel_id, sc.channel_name
ORDER BY sc.channel_name;
```

Expected: website = 1 order / 1,650,000.00 VND; physical_store = 0 orders / 0.00 VND.

### TC-06 — Customer purchase history

```sql
SELECT c.customer_id, c.customer_name, o.order_id, o.order_status,
       SUM(ol.quantity * ol.unit_price_at_sale) AS order_total_vnd
FROM customer AS c
JOIN sales_order AS o ON o.customer_id = c.customer_id
JOIN order_line AS ol ON ol.order_id = o.order_id
WHERE c.customer_id IN (201, 202, 203)
GROUP BY c.customer_id, c.customer_name, o.order_id, o.order_status
ORDER BY c.customer_id;
```

Expected: one row per seeded customer, with the statuses and totals in the seed-data table.

### TC-07 — Inventory and cancellation restoration

Evidence: `7.csv`, exported from Result 7 of `04_queries.sql`, contains all six expected product/warehouse balances. An earlier `testcsv.csv` contained only headers; the reason for the discrepancy is unknown, but the complete Result 7 export matches the expected baseline.

```sql
SELECT product_id, warehouse_id, quantity_on_hand
FROM inventory
ORDER BY product_id, warehouse_id;
```

Expected six pairs/balances: `(1001,1,18)`, `(1001,2,8)`, `(1002,1,11)`, `(1002,2,10)`, `(1003,1,4)`, `(1003,2,12)`.

### TC-08 — Low-stock lookup

```sql
SELECT p.product_id, p.product_name, w.warehouse_id, w.warehouse_name, i.quantity_on_hand
FROM inventory AS i
JOIN product AS p ON p.product_id = i.product_id
JOIN warehouse AS w ON w.warehouse_id = i.warehouse_id
WHERE i.quantity_on_hand <= 5
ORDER BY p.product_id, w.warehouse_id;
```

Expected at minimum: product 1003 / warehouse 1 / quantity 4. No other seed balance is five or fewer.

### TC-09 — Keep order and payment status distinct

```sql
SELECT c.customer_name, o.order_status, p.payment_status
FROM sales_order AS o
JOIN customer AS c ON c.customer_id = o.customer_id
LEFT JOIN payment AS p ON p.order_id = o.order_id
WHERE c.customer_id IN (201, 202, 203)
ORDER BY c.customer_id;
```

Expected: customer 202 has `pending` / `paid`; customer 203 has `cancelled` / `NULL`.

### TC-10 — Reject empty order

Run baseline, then the expected-failure call, then the postcondition query:

```sql
SELECT COUNT(*) AS orders_before
FROM sales_order
WHERE customer_id = 203;
```

```sql
CALL sp_place_order(203, 'website', 1, JSON_ARRAY(), @tc10_order_id);
```

```sql
SELECT COUNT(*) AS orders_after
FROM sales_order
WHERE customer_id = 203;
```

Expected call error: SQLSTATE 45000 (`At least one order line is required`). Expected postcondition: count unchanged.

Evidence: Workbench Action Output on 2026-11-26 shows `orders_before = 1`, Error 1644 with `At least one order line is required`, and `orders_after = 1`. The stored procedure source uses `SIGNAL SQLSTATE '45000'` for an empty line array. The expected error and unchanged-order postcondition were both verified.

### TC-11 — Insufficient inventory rolls back order and stock

```sql
SET @tc11_orders_before = (
  SELECT COUNT(*) FROM sales_order WHERE customer_id = 203
);
SET @tc11_stock_before = (
  SELECT quantity_on_hand FROM inventory
  WHERE product_id = 1001 AND warehouse_id = 1
);
SELECT @tc11_orders_before, @tc11_stock_before;
```

Run this call by itself; it is expected to fail:

```sql
CALL sp_place_order(
  203, 'website', 1,
  JSON_ARRAY(JSON_OBJECT('product_id', 1001, 'quantity', 9999)),
  @tc11_order_id
);
```

Then verify:

```sql
SELECT
  (SELECT COUNT(*) FROM sales_order WHERE customer_id = 203) = @tc11_orders_before
    AS order_count_unchanged,
  (SELECT quantity_on_hand FROM inventory
   WHERE product_id = 1001 AND warehouse_id = 1) = @tc11_stock_before
    AS stock_unchanged;
```

Expected call error: SQLSTATE 45000 (insufficient inventory). Both postcondition values must be `1`.

Evidence: Workbench Action Output on 2026-11-27 shows baseline order count `1` and product 1001 / warehouse 1 stock `18`; the call returned Error 1644 (`Insufficient inventory for order line`); both postcondition values were `1`. The expected rejection and rollback of order/stock changes were verified.

### TC-12 — Pending line edits adjust and restore inventory

Run in the same connection. The final query must show each balance equal to its captured starting value. Run each step in order and inspect its output:

```sql
SET @tc12_stock_1001 = (SELECT quantity_on_hand FROM inventory WHERE product_id=1001 AND warehouse_id=1);
SET @tc12_stock_1002 = (SELECT quantity_on_hand FROM inventory WHERE product_id=1002 AND warehouse_id=1);
SET @tc12_stock_1003 = (SELECT quantity_on_hand FROM inventory WHERE product_id=1003 AND warehouse_id=1);
CALL sp_place_order(203, 'website', 1, JSON_ARRAY(JSON_OBJECT('product_id',1002,'quantity',1)), @tc12_order);
SELECT @tc12_order AS test_order_id;
```

```sql
UPDATE order_line SET quantity=3 WHERE order_id=@tc12_order AND line_number=1;
SELECT product_id, quantity_on_hand FROM inventory WHERE warehouse_id=1 AND product_id IN (1001,1002,1003) ORDER BY product_id;
```

Expected stock now: product 1002 is starting balance minus 3.

```sql
UPDATE order_line
SET product_id=1003, quantity=1, unit_price_at_sale=220000.00
WHERE order_id=@tc12_order AND line_number=1;
SELECT product_id, quantity_on_hand FROM inventory WHERE warehouse_id=1 AND product_id IN (1001,1002,1003) ORDER BY product_id;
```

Expected: product 1002 is restored to its starting balance; product 1003 is starting balance minus 1.

```sql
INSERT INTO order_line (order_id,line_number,product_id,quantity,unit_price_at_sale)
VALUES (@tc12_order,2,1001,1,650000.00);
DELETE FROM order_line WHERE order_id=@tc12_order AND line_number=2;
```

Expected: both statements succeed; product 1001 returns to its starting balance after the delete.

```sql
UPDATE sales_order SET order_status='cancelled' WHERE order_id=@tc12_order;
SELECT
  (SELECT quantity_on_hand FROM inventory WHERE product_id=1001 AND warehouse_id=1) = @tc12_stock_1001 AS product_1001_restored,
  (SELECT quantity_on_hand FROM inventory WHERE product_id=1002 AND warehouse_id=1) = @tc12_stock_1002 AS product_1002_restored,
  (SELECT quantity_on_hand FROM inventory WHERE product_id=1003 AND warehouse_id=1) = @tc12_stock_1003 AS product_1003_restored;
```

Expected: cancellation succeeds; all three result columns are `1`. A failure in the line-delete step is a failed test and should be investigated rather than skipped.

Evidence: The user confirms the full sequence, including the quantity update to 3, was run. Workbench Action Output rows 102–107 show the product replacement, line-2 insert and delete, cancellation, and final restoration flags all equal to `1`. The intermediate quantity-update result was not included in the screenshot.

The `BEFORE DELETE` trigger reads `order_line` using `SELECT COUNT(*) INTO ...`; it does not modify the invoking table. MySQL's stored-program restriction is against modifying a table already used by the invoking statement, so this read alone is not expected to raise ERROR 1442. The exact test path still requires execution on MySQL 8.0.46; confirm both that deleting line 2 succeeds and that the final cancellation restores product 1003 once.

### TC-13 — Require payment amount equal to order total

```sql
CALL sp_place_order(203,'website',1,JSON_ARRAY(JSON_OBJECT('product_id',1002,'quantity',1)),@tc13_order);
SELECT @tc13_order;
```

Expected-failure statement (run separately):

```sql
INSERT INTO payment (order_id,payment_amount) VALUES (@tc13_order,349999.99);
```

Expected error: SQLSTATE 45000 (amount mismatch). Then run:

```sql
INSERT INTO payment (order_id,payment_amount) VALUES (@tc13_order,350000.00);
SELECT order_id,payment_amount,payment_status FROM payment WHERE order_id=@tc13_order;
```

Expected: exact amount accepted; one row with `350000.00` and status `pending`.

### TC-14 — Freeze order lines once payment exists

Requires the order/payment created in TC-13. Run each of the following three statements separately; each must raise SQLSTATE 45000:

```sql
INSERT INTO order_line (order_id,line_number,product_id,quantity,unit_price_at_sale)
VALUES (@tc13_order,2,1001,1,650000.00);
```

```sql
UPDATE order_line SET quantity=2
WHERE order_id=@tc13_order AND line_number=1;
```

```sql
DELETE FROM order_line
WHERE order_id=@tc13_order AND line_number=1;
```

Postcondition:

```sql
SELECT COUNT(*) AS unchanged_line_count, MIN(quantity) AS unchanged_quantity
FROM order_line WHERE order_id=@tc13_order;
```

Expected: one line remains, quantity 1.

### TC-15 — Cancel a pending order with paid payment

Requires the TC-13 order, which remains pending after TC-14:

```sql
UPDATE payment SET payment_status='paid' WHERE order_id=@tc13_order;
UPDATE sales_order SET order_status='cancelled' WHERE order_id=@tc13_order;
SELECT o.order_status,p.payment_status
FROM sales_order AS o JOIN payment AS p ON p.order_id=o.order_id
WHERE o.order_id=@tc13_order;
```

Expected: both updates succeed; result is `cancelled` / `paid`. Confirm product 1002 stock was restored once:

```sql
SELECT quantity_on_hand FROM inventory WHERE product_id=1002 AND warehouse_id=1;
```

Prerequisites: TC-12 completed and restored the seed inventory, TC-13 placed one additional product-1002 unit order at warehouse 1, and no other tests or sessions changed that balance. Expected balance is 11 after cancellation (seed baseline 11, TC-13 deduction to 10, cancellation restoration to 11).

### TC-16 — Reject terminal order transition

```sql
SELECT order_id INTO @tc16_order
FROM sales_order WHERE customer_id=201 AND order_status='completed' LIMIT 1;
```

Run separately; expected SQLSTATE 45000:

```sql
UPDATE sales_order SET order_status='cancelled' WHERE order_id=@tc16_order;
```

Verify:

```sql
SELECT order_status FROM sales_order WHERE order_id=@tc16_order;
```

Expected: status remains `completed`.

### TC-17 — Reject transition from paid payment

```sql
SELECT payment_id INTO @tc17_payment
FROM payment WHERE order_id=@tc16_order;
```

Expected-failure statement, SQLSTATE 45000:

```sql
UPDATE payment SET payment_status='failed' WHERE payment_id=@tc17_payment;
```

Verify:

```sql
SELECT payment_status FROM payment WHERE payment_id=@tc17_payment;
```

Expected: status remains `paid`.

### TC-18 — Enforce inventory foreign key

Run separately; expected foreign-key error:

```sql
INSERT INTO inventory (product_id,warehouse_id,quantity_on_hand)
VALUES (999999,1,0);
```

Verify no orphan:

```sql
SELECT COUNT(*) AS invalid_rows
FROM inventory AS i
LEFT JOIN product AS p ON p.product_id=i.product_id
WHERE p.product_id IS NULL;
```

Expected: `invalid_rows = 0`.

### TC-19 — Reject negative inventory

Record stock, then run the expected-failure update separately:

```sql
SET @tc19_stock = (SELECT quantity_on_hand FROM inventory WHERE product_id=1001 AND warehouse_id=1);
```

```sql
UPDATE inventory SET quantity_on_hand=-1
WHERE product_id=1001 AND warehouse_id=1;
```

Verify:

```sql
SELECT quantity_on_hand, quantity_on_hand=@tc19_stock AS unchanged
FROM inventory WHERE product_id=1001 AND warehouse_id=1;
```

Expected: the update is rejected under strict SQL mode and `unchanged = 1`.

### TC-20 — Enforce one payment per order

Prerequisite: TC-16 successfully selected the completed order in `@tc16_order`; TC-17 has not deleted or changed its payment. Verify the one existing payment before the negative test:

```sql
SELECT @tc16_order AS order_id, COUNT(*) AS existing_payment_count
FROM payment
WHERE order_id=@tc16_order
GROUP BY order_id;
```

Expected: one row and `existing_payment_count = 1`.

Run separately; expected duplicate-key error:

```sql
INSERT INTO payment (order_id,payment_amount)
SELECT o.order_id, SUM(ol.quantity * ol.unit_price_at_sale)
FROM sales_order AS o
JOIN order_line AS ol ON ol.order_id=o.order_id
WHERE o.order_id=@tc16_order
GROUP BY o.order_id;
```

Verify:

```sql
SELECT COUNT(*) AS payment_rows
FROM payment WHERE order_id=@tc16_order;
```

Expected: insert rejected by `uq_payment_order`; `payment_rows = 1`.

### TC-21 — Referential and business-invariant audits

Run each query; each must return zero rows:

```sql
SELECT 'product.category_id' AS relationship,p.category_id AS orphan_id
FROM product p LEFT JOIN product_category c ON c.category_id=p.category_id
WHERE c.category_id IS NULL
UNION ALL
SELECT 'sales_order.customer_id',o.customer_id
FROM sales_order o LEFT JOIN customer c ON c.customer_id=o.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'sales_order.channel_id',o.channel_id
FROM sales_order o LEFT JOIN sales_channel sc ON sc.channel_id=o.channel_id
WHERE sc.channel_id IS NULL
UNION ALL
SELECT 'sales_order.warehouse_id',o.warehouse_id
FROM sales_order o LEFT JOIN warehouse w ON w.warehouse_id=o.warehouse_id
WHERE w.warehouse_id IS NULL
UNION ALL
SELECT 'order_line.order_id',ol.order_id
FROM order_line ol LEFT JOIN sales_order o ON o.order_id=ol.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'order_line.product_id',ol.product_id
FROM order_line ol LEFT JOIN product p ON p.product_id=ol.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'payment.order_id',pm.order_id
FROM payment pm LEFT JOIN sales_order o ON o.order_id=pm.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'inventory.product_id',i.product_id
FROM inventory i LEFT JOIN product p ON p.product_id=i.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'inventory.warehouse_id',i.warehouse_id
FROM inventory i LEFT JOIN warehouse w ON w.warehouse_id=i.warehouse_id
WHERE w.warehouse_id IS NULL;

SELECT o.order_id
FROM sales_order o LEFT JOIN order_line ol ON ol.order_id=o.order_id
GROUP BY o.order_id
HAVING COUNT(ol.line_number)=0;

SELECT pm.order_id,pm.payment_amount,
       COALESCE(SUM(ol.quantity*ol.unit_price_at_sale),0) AS order_total
FROM payment pm
LEFT JOIN order_line ol ON ol.order_id=pm.order_id
GROUP BY pm.order_id,pm.payment_amount
HAVING COUNT(ol.line_number)=0
    OR pm.payment_amount<>COALESCE(SUM(ol.quantity*ol.unit_price_at_sale),0);

SELECT product_id,warehouse_id,quantity_on_hand
FROM inventory WHERE quantity_on_hand<0 OR quantity_on_hand IS NULL;
```

Expected: all four result sets are empty before TC-22 is run.

### TC-22 — Verify the direct-DML empty-order limitation

Create a direct pending order without lines:

```sql
INSERT INTO sales_order (customer_id,channel_id,warehouse_id)
VALUES (203,1,1);
SET @tc22_order=LAST_INSERT_ID();

SELECT order_id FROM sales_order WHERE order_id=@tc22_order;
SELECT order_id FROM sales_order o
WHERE o.order_id=@tc22_order
  AND NOT EXISTS (SELECT 1 FROM order_line ol WHERE ol.order_id=o.order_id);
```

Expected: the first query returns the new ID and the second returns that same ID. Remove only this test row:

```sql
DELETE FROM sales_order WHERE order_id=@tc22_order;
```

Expected: deletion succeeds because no lines or payment reference this test order. Normal application order creation must use `sp_place_order`.

## 6. Runtime test record

| Environment | Result | Evidence |
|---|---|---|
| Local MySQL | Connected; setup, seed, query, and TC-10–TC-12 evidence verified | Workbench identity query verified MySQL 8.0.46, port 3306, schema `multi_channel_sales_management`, and strict SQL mode. Machine-specific hostname and account identifiers are omitted. Scripts 01, 02, 05, the initial run of 03, all 13 result sets from 04, and TC-10–TC-12 were executed. TC-01–TC-12 have local evidence. TC-13–TC-22 are recorded PASS based on the project team's report; no logs or environment details were provided. The second execution of 03 returned duplicate-key Error 1062 and was rolled back; an earlier unauthenticated local read-only probe returned `ERROR 1045` because no password was supplied and is not a current blocker. |

| Test range | Status |
|---|---|
| TC-01–TC-12 | PASS |
| TC-13–TC-22 | PASS (project-team reported execution) |

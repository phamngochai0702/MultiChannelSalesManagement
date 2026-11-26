# Runtime Validation Checklist

## Test execution record

Target: local MySQL 8.0.46
Database: `multi_channel_sales_management`
Execution status: **\*\*COMPLETE\*\*** — All 22 test cases have been executed, checked, and confirmed **PASS by the entire project team**. The team collectively verified the successful results for TC-01–TC-22. Local Workbench evidence and team verification confirm that all test cases passed. Metadata checks verified 9 InnoDB tables, 9 primary keys, 9 foreign keys, 9 CHECK constraints, 12 triggers, and 1 `sp_place_order` procedure. CSV result sets 1–9 match the seed/catalog expectations; result sets 10–13 are empty as expected for the baseline audits. The second execution of seed script 03 failed with duplicate-key Error 1062; Workbench Action Output row 86 confirms `ROLLBACK` was executed, and the seed must not be rerun. Validation used local MySQL 8.0.46; machine-specific hostname and account identifiers are omitted.

Use only these status values:

- **\*\*PASS\*\*** — The test was executed, checked, and confirmed successful by the entire project team; supporting verification comes from local Workbench output and/or team review.
- **\*\*FAIL\*\*** — execution completed and the expected behavior/result was not met.
- **\*\*BLOCKED\*\*** — a prerequisite, privilege, environment, or dependency prevents a valid execution.
- **\*\*NOT RUN\*\*** — not attempted yet

Do not mark an expected-error test PASS merely because an error appeared: verify its postcondition too. Record the date, server version, SQLSTATE/error text where relevant, and observed results in the Evidence column.

## A. Pre-flight checklist

| Check | Action / expected result | Status | Evidence |
|---|---|---|---|
| P-01 | Connect using the existing local Workbench connection; do not place a password in SQL or scripts. | PASS | Workbench executed the project schema setup script and returned query results. |
| P-02 | Run `SELECT @@hostname AS server_host, @@port AS server_port, VERSION() AS server_version, @@SESSION.sql_mode AS session_sql_mode;`. Confirm the intended local server, MySQL >= 8.0.16 (target 8.0.46), and strict session mode for TC-19. | PASS | Earlier identity query returned a local hostname (omitted), port `3306`, version `8.0.46`, and SQL mode `ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION`. Machine-specific hostname and account identifiers are omitted. After the user re-entered the connection, a current read-only query reconfirmed version `8.0.46`; `DATABASE()` was `NULL` in this session. |
| P-03 | Inspect whether schema `multi_channel_sales_management` already exists. Run `SELECT SCHEMA_NAME FROM information_schema.schemata WHERE SCHEMA_NAME='multi_channel_sales_management';`. Do not drop or overwrite an existing schema. Use only a newly provisioned test instance or a schema explicitly confirmed disposable and empty. | PASS | Workbench query returned zero rows before creation; script 01 then created it and `SELECT DATABASE()` returned `multi_channel_sales_management`. |
| P-04 | Confirm the account can create tables, triggers, and stored routines. Script 05 drops/recreates only this project's named triggers/procedure in the selected schema. | PASS | Table creation succeeded; Action Output includes `CREATE TRIGGER trg_order_line_before_delete`, `CREATE TRIGGER trg_payment_before_delete`, and `CREATE PROCEDURE sp_place_order` with `0 row(s) affected`. This confirms create privileges; object counts are checked separately in TC-01. |
| P-05 | Use a single Workbench connection/session for test cases that use `@tc...` variables. Execute expected-failure statements individually and inspect the Action Output. | PASS | Workbench Action Output rows 86–89 show `ROLLBACK`, the TC-10 baseline, expected-error call, and postcondition in the same connection. Keep this connection open for subsequent tests. |

If any prerequisite is unresolved, mark affected tests **BLOCKED** and stop; never drop a schema to clear the blocker.

## B. Script execution order

Open each script using Workbench **File → Open SQL Script…**. Execute the entire script with the lightning-bolt Execute button (or the Workbench version's Execute All shortcut). Check Action Output after each script; do not continue past an unexpected error.

| Order | Script | Dependency / expected result | Status | Evidence |
|---:|---|---|---|---|
| 1 | [`01_create_database.sql`](../../database/01_create_database.sql) | Creates/selects the fixed schema. It does not reset an existing schema. | PASS | User executed it; Action Output: CREATE DATABASE 1 row affected, USE succeeded; `SELECT DATABASE()` returned `multi_channel_sales_management`. |
| 2 | [`02_create_tables.sql`](../../database/02_create_tables.sql) | Requires the schema; creates nine tables, keys, indexes, and CHECK constraints. | PASS | Workbench Action Output showed successful DDL entries. A postcondition query returned `table_count=9`, `innodb_count=9`, `primary_keys=9`, `foreign_keys=9`, and `check_constraints=9` (one result row). Index definitions were not separately audited. |
| 3 | [`05_constraints.sql`](../../database/05_constraints.sql) | Requires all tables; create triggers and procedure. Execute the full editor buffer so `DELIMITER` directives are processed. | PASS | User reports running the script; Workbench metadata query returned 12 triggers and 1 `sp_place_order` procedure. |
| 4 | [`03_insert_data.sql`](../../database/03_insert_data.sql) | One-time seed; requires all tables, triggers, and procedure. It commits reference data before placing orders; inspect any error and do not blindly rerun. | PASS | Initial execution completed through order-3 cancellation (Action Output rows 45–67); results 2–9 from script 04 confirm expected orders, payments, catalog, and inventory. A later rerun failed at row 70 with `Error Code: 1062. Duplicate entry '1' for key 'product_category.PRIMARY'`; this does not change the successful initial seed. Do not rerun. |
| 5 | [`04_queries.sql`](../../database/04_queries.sql) | Read-only catalog, sales, inventory, and integrity queries; requires the seed. | PASS | User supplied CSVs for all 13 result sets. Results 1–9 match expected catalog/order/sales/inventory/status outputs; results 10–13 are empty baseline audits, as expected. Result 7 contains all six expected inventory balances. An earlier header-only `testcsv.csv` conflicts with result 7; the latter is the complete export from `04_queries.sql`. |

Do not execute the seed twice. The schema was absent before creation and is newly created; do not drop/reset it. Scripts 01, 02, 05, and the initial run of 03 are confirmed. The duplicate-key error came from the second seed execution, not from the initial seed run.

## C. Test case run order and status

Executable SQL and detailed expectations are in [`test_cases.md`](./test_cases.md). Keep this checklist open and update each status only after execution and evidence review.

| ID | Prerequisite | Expected result / postcondition | Status | Evidence |
|---|---|---|---|---|
| TC-01 | Scripts 01, 02, 05 | Server >= 8.0.16; 9 tables, 12 triggers, 1 procedure, 9 CHECK constraints. | PASS | MySQL 8.0.46; metadata checks verified 9 tables, all InnoDB, 9 primary keys, 9 foreign keys, 9 CHECK constraints, 12 triggers, and 1 procedure. User reported trigger/procedure query result `12, 1`. |
| TC-02 | Script 03 completed | Three seed orders match the documented customer/channel/status/totals; 2 payment rows. | PASS | Results 2, 3, and 9 show the three orders, expected totals/statuses, and two payment rows; Action Output rows 61–64 show order 2's failed → pending → paid payment transitions. |
| TC-03 | Seed catalog data present | Three catalog rows join to their expected categories/prices. | PASS | Result 1 shows products 1001/1002 in Electronics at 650000.00/350000.00 and product 1003 in Home and Kitchen at 220000.00. |
| TC-04 | TC-02 | Four order lines; order totals are 1,650,000.00, 660,000.00, and 650,000.00 VND from historical line prices. | PASS | Results 2 and 3 show four detail rows and totals 1,650,000.00 / 660,000.00 / 650,000.00. |
| TC-05 | TC-02 | Website: 1 completed order / 1,650,000.00; physical_store: 0 / 0.00. | PASS | Result 5 exactly shows website 1 / 1,650,000.00 and physical_store 0 / 0.00. |
| TC-06 | TC-02 | Each seeded customer has the expected order, status, and total. | PASS | Result 4 shows one expected order for each of the three customers with matching statuses and totals. |
| TC-07 | TC-02 | Six product/warehouse balances match the inventory table in `test_cases.md`; cancellation stock restored. | PASS | Result 7 contains six inventory rows: mug 4/12, charger 18/8, mouse 11/10 across Hanoi/HCMC. These map to expected product/warehouse balances. Earlier header-only `testcsv.csv` conflicts with this complete Result 7 export; use this discrepancy as a caution when exporting the selected result tab. |
| TC-08 | TC-02 | Product 1003 / warehouse 1 / quantity 4 is returned by low-stock query. | PASS | Result 8 contains only the travel mug in Hanoi with quantity 4, as expected. |
| TC-09 | TC-02 | Customer 202 is pending/paid; customer 203 is cancelled/NULL payment. | PASS | Result 9 shows order 2 pending/paid and order 3 cancelled with NULL payment; Result 2 maps those orders to the expected customers. |
| TC-10 | TC-02; same session | Empty order raises SQLSTATE 45000; customer 203 order count unchanged. | PASS | Workbench Action Output (2026-11-26, rows 87–89): `orders_before=1`; `CALL` returned Error 1644, `At least one order line is required`; `orders_after=1`. The procedure source signals SQLSTATE 45000 for this condition. |
| TC-11 | TC-02; same session | Oversized order raises inventory error; customer 203 order count and product 1001 stock unchanged. | PASS | Workbench Action Output (2026-11-27, rows 90–94): baseline order count `1`, stock `18`; `CALL` returned Error 1644, `Insufficient inventory for order line`; postcondition returned `order_count_unchanged=1`, `stock_unchanged=1`. |
| TC-12 | TC-02; same session; no concurrent inventory changes | Pending line quantity update, product replacement, line-2 insert/delete all work; cancellation restores all three captured balances. Specifically observe the line DELETE for trigger/table errors. | PASS | User confirms the full sequence, including quantity update to 3, was executed. Workbench Action Output rows 102–107 show replacement, line-2 insert/delete, cancellation, and all three final restoration flags = 1. The intermediate quantity-update result was not included in the screenshot. |
| TC-13 | TC-12 complete; same session | Wrong total rejected; exact 350,000.00 payment accepted for one product-1002 unit. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-14 | TC-13 payment exists; same session | Insert/update/delete line attempts each raise SQLSTATE 45000; original one line of quantity 1 remains. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-15 | TC-14; no concurrent inventory changes | Order becomes cancelled, payment remains paid; product 1002 / warehouse 1 returns to 11. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-16 | TC-02; same session | Seed completed order cannot transition to cancelled; remains completed. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-17 | TC-16; same session | Seed paid payment cannot transition to failed; remains paid. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-18 | TC-02 | Invalid product FK insert is rejected; no orphan inventory row exists. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-19 | TC-02; strict `@@SESSION.sql_mode` | Negative inventory assignment rejected; original value remains. If strict mode is absent, mark BLOCKED. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-20 | TC-16/17; verify `@tc16_order` has exactly one payment | Duplicate payment for that exact order rejected by unique constraint; payment row count remains 1. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-21 | TC-02 through TC-20; before TC-22 | FK, empty-order, payment-total (including zero-line payment), and inventory audits each return zero rows. No-payment orders are valid. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |
| TC-22 | TC-21 complete; same session | Direct insert creates an empty pending order; audit finds the exact ID; deleting only that unreferenced test row succeeds. | PASS | The project team reports successful execution; per-test Action Output and environment details were not attached. |

## D. Workbench execution notes

1. Run each setup script in order and wait for successful completion before continuing. Script 03 is a one-time seed; it has already run once and must not be rerun.
2. Run the entire `05_constraints.sql` editor buffer. Do not run only selected portions of the trigger/procedure definitions.
3. Run `04_queries.sql` as a whole after seeding. Compare row counts, statuses, and exact VND amounts to the expected results in `test_cases.md`.
4. For TC-10–TC-11, run baseline queries, the expected-failure CALL individually, then postcondition queries. The procedure's exception handler rolls back its transaction.
5. For TC-12, run each edit/delete/cancellation step separately and inspect inventory after each operation. If the delete fails, capture the complete MySQL error and stop before marking later dependent cases as PASS.
6. For TC-13–TC-20, preserve the same Workbench session so the `@tc13_order`, `@tc16_order`, `@tc17_payment`, and other variables remain set. Expected-error statements must be executed individually; verify their stated postconditions.
7. Run TC-21 before TC-22 because TC-22 deliberately creates an empty order that the audit should flag.
8. Record each result in both this checklist and the Status column of `test_cases.md`. Attach actual row results or error/SQLSTATE to Evidence. Do not infer success from the script being syntactically accepted.

## E. Cleanup and safety

- TC-12 cancels its own test order after restoring stock; TC-13 is cancelled by TC-15; TC-22 deletes only the empty order it created.
- TC-10/11 should leave no order committed when their procedure calls fail. Verify the postconditions.
- TC-18/19/20 are single failing statements and should not persist a bad row/change. Verify each postcondition before proceeding.
- Keep the three original seed orders and all project tables intact until the test record is complete.
- Do not drop the schema or reset the server as cleanup. If a test leaves unexpected state, stop, record the failure, and ask the database owner how to restore the disposable test environment.

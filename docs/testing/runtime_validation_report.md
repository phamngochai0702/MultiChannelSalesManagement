# Runtime Validation Report

## Result

**Validation is recorded complete: the project team ran all 22 test cases and reports that all passed.** Local Workbench evidence is recorded for TC-01–TC-12; the team confirms TC-13–TC-22 also ran successfully, though individual outputs and environment details were not supplied for independent review. Workbench metadata confirmed 9 InnoDB tables, 9 primary keys, 9 foreign keys, and 9 CHECK constraints; the user reported 12 triggers and 1 `sp_place_order`. The initial execution of script 03 completed its seed inserts and order/status operations (Action Output rows 45–67). A second execution failed on a duplicate category primary key (Error 1062); Workbench later confirmed `ROLLBACK` (row 86). Do not rerun this one-time seed. The user supplied all 13 CSV result sets from `04_queries.sql`: results 1–9 match expected catalog, order, sales, inventory, and status outputs; results 10–13 are empty baseline audits. An earlier header-only inventory export conflicted with Result 7, which contains all six expected inventory balances; the reason for that earlier export discrepancy is unknown. TC-10 and TC-11 passed their expected-error and postcondition checks. For TC-12, the user confirms the full sequence including the quantity update to 3; Workbench Action Output rows 102–107 show replacement, line-2 insert/delete, cancellation, and all three final restoration flags = 1. The intermediate quantity-update result was not included in the screenshot.

| Metric | Result |
|---|---:|
| PASS | 22 |
| FAIL | 0 |
| BLOCKED | 0 |
| NOT RUN | 0 |
| Total cases | 22 |

TC-01–TC-09 are PASS based on verified metadata and result sets 1–9. TC-10 is PASS: the expected error and unchanged customer-order count were both observed. TC-11 is PASS: the insufficient-inventory error occurred and both order-count and stock postconditions remained unchanged. TC-12 is PASS based on user confirmation of the full sequence and screenshot evidence of successful replacement, insert/delete, cancellation, and all final restoration flags equal to `1`. The project team reports successful execution of TC-13–TC-22.

## Environment and schema

| Item | Observed value |
|---|---|
| Target requested | MySQL 8.0.46 through the existing MySQL Workbench connection |
| Local service | `MySQL80` was observed running |
| Installed client | `mysql.exe --version` reported MySQL 8.0.46 |
| Server version from an authenticated SQL query | 8.0.46 |
| Server host / port | Local MySQL instance; machine-specific hostname omitted (port 3306) |
| Connected account | Omitted to avoid publishing a machine-specific account identifier |
| Session SQL mode | `ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION` |
| Schema used | `multi_channel_sales_management` (Workbench `SELECT DATABASE()` result) |
| Schema safety/emptiness confirmed | Schema was reported absent by a pre-creation information-schema query, then created by the user. After script 02, schema metadata query confirmed 9 base tables. |
| Scripts executed | `01_create_database.sql`, `02_create_tables.sql`, `05_constraints.sql`, one complete initial execution of `03_insert_data.sql`, and `04_queries.sql` (all 13 result sets exported and reviewed) |
| Read-only validation query | Preflight returned version `8.0.46` and, before table creation, zero base tables in the named schema. Table postcondition returned `table_count=9`, `innodb_count=9`, `primary_keys=9`, `foreign_keys=9`, and `check_constraints=9`. User reported trigger/procedure counts `12` and `1`. Result sets 1–9 verify seed/catalog data. |
| Database changes made | Project schema, tables, triggers, procedure, reference rows, inventory, and three seed orders/payments were written by the initial seed execution. A later duplicate insert failed inside a second transaction; Workbench Action Output row 86 confirms that transaction was rolled back. |

The authenticated Workbench connection confirms MySQL 8.0.46. Script 02 begins with `USE multi_channel_sales_management`; its resulting table and constraint counts were verified through `information_schema`. The earlier Workbench UI automation timeout was resolved when the user opened and ran file 02; it was not a SQL error.

## Execution groups

| Group | Cases | Result | Evidence |
|---|---|---|---|
| A — Schema and seed validation | TC-01–TC-09 | PASS 9 | Results 1–9 match expected catalog, order details/totals, customer history, channel sales, inventory, low-stock, and payment/order status outputs. |
| B — Procedure and inventory | TC-10–TC-12 | PASS 3 | TC-10 and TC-11 postconditions are verified. TC-12 is user-confirmed as complete; screenshot output confirms replacement, insert/delete, cancellation, and all three final restoration flags. The intermediate quantity-update output was not supplied. |
| C — Payments, transitions, constraints | TC-13–TC-20 | PASS 8 | The project team reports running all eight cases successfully; individual outputs were not attached. |
| D — Audits and direct-DML limitation | TC-21–TC-22 | PASS 2 | The project team reports running both cases successfully; individual outputs were not attached. |

## Actual errors and anomalies

The first two items below are environment/tool access issues. The remaining items are database execution or test-result evidence.

1. A read-only local client probe without a password returned:

   ```text
   ERROR 1045 (28000): Access denied for user '[redacted]'@'localhost' (using password: NO)
   ```

   Cause: the probe supplied no password. This does not show that MySQL is unavailable and was not an attempt to bypass authentication.

2. The initial attempt to open the SQL file timed out in the Workbench UI automation channel with:

   ```text
   MCP server 'computer-use': MCP error -32001: Request timed out.
   ```

   Cause: Workbench UI automation timed out while opening the file. This was an interface issue, not a MySQL or SQL-script error; it was resolved when file 02 was opened and its table postconditions were subsequently verified.

3. On the second execution of `03_insert_data.sql`, Workbench reported:

   ```text
   Error Code: 1062. Duplicate entry '1' for key 'product_category.PRIMARY'
   ```

   The first execution had already inserted and committed the seed reference rows and completed the order/payment operations. The later `START TRANSACTION` was followed by this duplicate-key error. Workbench Action Output row 86 later confirmed `ROLLBACK` executed successfully. This is a non-idempotent seed rerun, not a failed test case. Do not rerun the seed script.

4. An earlier `testcsv.csv` inventory export contained only a header and no rows. Later, the user supplied Result 7 from `04_queries.sql`, which contains all six expected inventory balances. The later script result supports TC-07; the cause of the earlier export discrepancy is unknown.
5. The user supplied all 13 CSV result sets from `04_queries.sql`. Results 10–13 were empty, matching baseline audit expectations. These baseline results do not complete TC-21, which must be rerun after TC-02–TC-20 and uses an expanded payment audit.

No other project SQL errors are visible in the evidence reviewed so far. Scripts 01, 02, 05, the initial run of 03, and all 13 result sets from 04 are confirmed. TC-01–TC-12 are locally supported; TC-13–TC-22 are team-reported PASS without attached per-test outputs.

## Postcondition evidence

TC-01–TC-09 postconditions are verified from schema metadata, seed Action Output, and result sets 1–9. TC-10 is also verified: Action Output shows `orders_before = 1`, the expected Error 1644 (`At least one order line is required`), and `orders_after = 1`. TC-11 is verified: Action Output shows baseline order count `1`, stock `18`, Error 1644 (`Insufficient inventory for order line`), and both unchanged-state postcondition values equal to `1`. TC-12 is team-confirmed as complete; its screenshot shows the final three restoration flags equal to `1`. For TC-13–TC-22, PASS status relies on the project team's report of successful testing; no per-test outputs or MySQL/environment details were provided for independent review. The procedure/triggers signal SQLSTATE 45000 for the expected local rejections.

Expected outcomes and SQL are documented in [`test_cases.md`](./test_cases.md); statuses and evidence provenance are in [`runtime_validation_checklist.md`](./runtime_validation_checklist.md). All 22 cases are recorded PASS, with TC-13–TC-22 based on the project team's report.

## Limitations and closeout

1. Script 02 is confirmed by successful Action Output entries and the postcondition counts above. Index definitions were not separately audited.
2. Do not rerun script 03. The second-run transaction was rolled back (Action Output row 86); this did not undo the committed initial seed.
3. The 13 `04_queries.sql` result sets have been reviewed. The earlier header-only inventory CSV discrepancy is untraced, but Result 7 shows all six expected balances; do not make corrective data changes based on the earlier export alone.
4. No further testing is requested. The team's reported results are accepted for this closeout; if independent verification on this local instance is later needed, collect the Workbench output for TC-13–TC-22. Result sets 10–13 are baseline audits only and do not replace the expanded TC-21 audit.

No schema redesign or destructive cleanup is proposed. All 22 cases are recorded PASS with the evidence-source limitations above. Do not rerun the seed script.

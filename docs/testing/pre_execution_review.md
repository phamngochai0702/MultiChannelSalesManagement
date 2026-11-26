# Pre-Execution Technical Review (Historical Snapshot)

## Review scope and result

Reviewed the actual contents of:

- `database/01_create_database.sql`
- `database/02_create_tables.sql`
- `database/03_insert_data.sql`
- `database/04_queries.sql`
- `database/05_constraints.sql`
- `docs/testing/test_cases.md`
- `docs/requirements/requirements.md`
- `docs/requirements/relational_schema.md`

**Historical disposition:** At the time of this static review, runtime validation had not started. The project was subsequently executed and all 22 cases are recorded as **PASS**; see [`runtime_validation_report.md`](./runtime_validation_report.md) and [`runtime_validation_checklist.md`](./runtime_validation_checklist.md) for the current results and evidence provenance. This file preserves the pre-execution findings and must not be used as the current test-status record.

The local `MySQL80` service was observed running, and the installed client reported MySQL 8.0.46. A connection probe without a password returned `ERROR 1045`; that was an authentication failure, not evidence that MySQL was unavailable. The project team later used its Workbench connection for runtime validation. No credentials were requested or recorded.

## Findings

| ID | Severity | Affected files / tests | Finding | Correction / disposition |
|---|---|---|---|---|
| R-01 | Medium | `docs/testing/test_cases.md`, TC-02 | The seed verification query ordered by `customer_id` without selecting or grouping it. With `ONLY_FULL_GROUP_BY`, this may fail even though the grouped data is otherwise valid. | Corrected the test query to select and group by `customer_id`. No schema SQL change. |
| R-02 | Medium | `docs/testing/test_cases.md`, TC-12, `database/05_constraints.sql` | The `BEFORE DELETE` trigger reads `order_line` while a delete statement is active. The actual statement is `SELECT COUNT(*) INTO v_line_count`, which consumes the scalar result and only reads the table; it does not return a result set or modify `order_line`. MySQL's trigger restriction concerns modifying a table already used by the invoking statement, so this is not by itself an ERROR 1442 defect. | No SQL correction was indicated by the static review. TC-12 was subsequently run and recorded PASS; the user confirmed the full sequence and supplied final restoration evidence. The intermediate quantity-update output was not supplied; see the runtime report for this evidence limitation. |
| R-03 | Low | `docs/testing/test_cases.md`, TC-15 | The expected warehouse-1 product-1002 balance of 11 depends on earlier TC-12 restoring the seeded balance and TC-13 deducting one unit before TC-15 cancellation. Without that sequence, the literal expected value is not valid. | Added explicit prerequisites and the 11 → 10 → 11 stock derivation. |
| R-04 | Low | `docs/testing/test_cases.md`, TC-20 | TC-20 needs to prove the selected order has a payment before attempting a duplicate. TC-16 obtains the completed seeded order and TC-17 references its payment, but the prior duplicate insert was selected by customer rather than explicitly tied to `@tc16_order`. | Changed the duplicate attempt to target `@tc16_order` and added a one-row existing-payment precondition. The unique constraint is `uq_payment_order`; the postcondition checks exactly one payment remains. |
| R-05 | Low | `docs/testing/test_cases.md`, TC-21 | An inner join in the payment-total audit omitted a payment whose order had zero lines. A separate empty-order audit would report that order, but the payment audit should also cover its own invariant directly. | Changed the payment audit to `LEFT JOIN` and flag zero lines or a mismatched full total. Orders with no payment remain valid; the audit does not require every order to have a payment. |
| R-06 | Low | `docs/requirements/requirements.md` | At the time of review, the phase-gate note did not reflect the available local service/client. | The requirements phase gate has since been updated to reflect completed implementation and runtime validation; see the current status at the top of that document. |
| R-07 | Low | `docs/testing/test_cases.md`, TC-19 | Testing assignment of `-1` to an unsigned quantity depends on strict SQL mode. With non-strict mode, conversion behavior may differ and the postcondition would not test the intended failure. | The guide requires checking `@@SESSION.sql_mode`; if strict mode is not active, mark TC-19 BLOCKED rather than changing global server configuration. |

### Mutating-table and ERROR 1442 assessment

The delete trigger performs:

```sql
SELECT COUNT(*)
  INTO v_line_count
  FROM order_line
 WHERE order_id = OLD.order_id;
```

It reads the invoking table and writes no row in that table. The MySQL stored-program restriction is worded around a trigger or stored function **modifying** a table already used by its invoking statement. A result-consuming `SELECT ... INTO` is distinct from returning a result set from a trigger. The script does not use a bare `SELECT` that returns a result set.

MySQL documentation: [Restrictions for Stored Programs](https://dev.mysql.com/doc/refman/8.0/en/stored-program-restrictions.html) and [Trigger Syntax and Examples](https://dev.mysql.com/doc/refman/8.0/en/trigger-syntax.html). MySQL 8.0.46 test-suite evidence for a trigger reading its own table with a consumed scalar value: [trigger.test](https://github.com/mysql/mysql-server/blob/mysql-8.0.46/mysql-test/t/trigger.test#L3741-L3754). That example was not the exact BEFORE DELETE scenario, so runtime validation was still required at the time of this review; TC-12 was subsequently executed and recorded PASS as described in the runtime report.

## Implementation and test-case consistency review

- **Creation order:** database → tables → triggers/procedure → seed → read-only queries. Dependencies align with the script contents.
- **Inventory placement:** the procedure inserts the order and each line in one transaction. The line AFTER INSERT trigger deducts stock with an atomic guarded update; a failure signals and the procedure handler rolls back.
- **Pending line update:** quantity increases deduct only the delta; quantity decreases restore only the delta; product replacement restores the old product and deducts the new one. A trigger failure aborts the statement, allowing InnoDB to roll back the statement's related changes.
- **Line deletion:** the BEFORE DELETE trigger checks pending status, no payment, and line count; the AFTER DELETE trigger restores the deleted quantity and signals if no inventory row was updated. TC-12 verifies a non-final line deletion and subsequent cancellation.
- **Cancellation:** only `pending → cancelled` is allowed. The AFTER UPDATE trigger restores aggregated per-product quantities at the order warehouse and checks the updated-row count. A failed check signals, so the status-changing statement must not be recorded as successful.
- **TC-15 inventory:** starting after TC-12, product 1002 / warehouse 1 is 11. TC-13 places one unit (10); TC-15 cancellation restores it to 11 exactly once. Payment status remains paid.
- **Payment rules:** the BEFORE INSERT trigger requires a nonempty order and exact derived total; line triggers freeze order lines once the payment exists. The unique key enforces one payment row per order. TC-20 now explicitly tests the seed order/payment pair selected by TC-16.
- **TC-21 audits:** FK checks cover product/category, order/customer/channel/warehouse, line/order/product, payment/order, and inventory/product/warehouse. Empty orders are checked separately. Payment totals now include zero-line payments. No payment is not an integrity failure because orders may be unpaid.
- **Isolation and state:** use a dedicated clean schema. TC-10/11 procedure failures roll back; TC-12 and TC-13 test orders are cancelled by their flows; TC-22 removes only its own unreferenced test order. TC-18/19/20 expected-failure statements are individually atomic. Do not rerun the non-idempotent seed script in a populated schema.
- **Environment:** MySQL 8.0.46 is the target. TC-19 requires strict session SQL mode; the server's actual version/mode and Workbench connection must be checked before execution.

## SQL change decision

No confirmed schema/trigger implementation defect was found in the reviewed source that required a SQL change before runtime testing. The confirmed corrections were limited to test documentation: the TC-02 query was corrected, and TC-20/TC-21 targeting was tightened. TC-12 was subsequently executed and recorded PASS; the available evidence and its limitation are documented in the runtime report.

## Historical blockers at the time of review

These were pre-execution prerequisites, not current blockers. The runtime checklist records that the intended MySQL 8.0.46 Workbench connection was used, the schema was confirmed absent before creation, the required objects were created, and TC-19 was reported as passed. Current outcomes and evidence qualifications are maintained in the runtime report and checklist.

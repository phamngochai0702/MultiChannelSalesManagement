# Multi-channel Sales Management System

## Project report

### 1. Overview

The Multi-channel Sales Management System is a basic, database-only project implemented for MySQL 8.x. It stores sales made through a website or a physical store and supports product catalog, customer, order, payment, warehouse, and inventory data. The deliverable is a relational database and its documentation; it does not include a frontend, backend, or external service integration.

### 2. Scope and objectives

The database is designed to:

- Keep sales and stock data for both supported sales channels.
- Preserve the unit price charged on each order line.
- Track current stock by product and warehouse and prevent negative balances.
- Keep order status separate from payment status.
- Support order details, customer purchase history, sales summaries, and inventory lookups.

Purchasing, suppliers, stock transfers, returns, refunds, reservations, promotions, tax, shipping, and inventory movement history are outside the approved basic scope.

### 3. Business rules

- Each order belongs to one customer, one sales channel, and one warehouse.
- The supported channel values are `website` and `physical_store`.
- An order is normally created with one or more lines through `sp_place_order`.
- Each order line references a product and stores a positive quantity and the historical sale-time unit price.
- Order total is derived from `SUM(quantity * unit_price_at_sale)`; it is not stored separately.
- An order has zero or one payment record. A payment must equal the full derived order total.
- Order statuses are `pending`, `completed`, and `cancelled`; payment statuses are `pending`, `paid`, and `failed`. Their transitions are separate.
- Stock is deducted when order lines are placed, adjusted for edits to pending orders, and restored when a pending order is cancelled.
- Historical references use restrictive delete behavior; sales history is not removed by cascading deletes.
- Currency is VND. Taxes, shipping fees, and discounts are not modeled.

### 4. Conceptual and logical design

The model has nine relations:

| Relation | Purpose | Primary key |
|---|---|---|
| `product_category` | Product categories | `category_id` |
| `product` | Catalog products and current prices | `product_id` |
| `customer` | Customers placing orders | `customer_id` |
| `sales_channel` | Website and physical-store channels | `channel_id` |
| `warehouse` | Stock locations | `warehouse_id` |
| `sales_order` | Order header and customer/channel/warehouse references | `order_id` |
| `order_line` | Product, quantity, and sale-time price per order line | `(order_id, line_number)` |
| `payment` | One payment lifecycle per order | `payment_id` |
| `inventory` | Current product balance at a warehouse | `(product_id, warehouse_id)` |

Category-to-product, customer-to-order, channel-to-order, warehouse-to-order, order-to-line, and product/warehouse-to-inventory relationships are one-to-many. Product-to-order is resolved through `order_line`; product-to-warehouse is resolved through `inventory`. An order has zero or one payment, enforced by the unique constraint on `payment.order_id`.

The conceptual ERD uses Chen-style entities and relationships. The relational and physical diagrams show keys, attributes, and implementation constraints:

- [Conceptual ERD (PNG)](diagrams/conceptual_erd.png) | [editable source](diagrams/conceptual_erd.drawio)
- [Logical schema (PNG)](diagrams/logical_schema.png) | [editable source](diagrams/logical_schema.drawio)
- [Physical schema (PNG)](diagrams/physical_schema.png) | [editable source](diagrams/physical_schema.drawio)

### 5. Normalization

The design follows 1NF by storing individual facts in rows and resolving repeating order products into `order_line`. It follows 2NF for the composite keys in `order_line` and `inventory`: their non-key attributes depend on the complete key. It follows 3NF by keeping category, customer, channel, warehouse, product, order, and payment facts in their own relations. Order total is derived from order lines instead of duplicated as a stored value.

The full analysis is in [normalization.md](requirements/normalization.md), and the attribute/key definitions are in [relational_schema.md](requirements/relational_schema.md).

### 6. Physical implementation

The schema uses InnoDB, `utf8mb4`, unsigned integer identifiers, `DECIMAL(15,2)` monetary values, foreign keys with `RESTRICT`, and CHECK constraints for status and numeric domains. The implementation contains:

- 9 tables, 9 primary keys, 9 foreign keys, and 9 CHECK constraints.
- 8 explicit secondary indexes for category, order, line, payment, and inventory lookups.
- 12 triggers for status validation, order-line stock adjustments, cancellation restoration, payment rules, and historical-data protection.
- 1 stored procedure, `sp_place_order`, which validates JSON order lines and creates an order in a transaction.
- No views or table partitioning; neither is required for this basic scope.

`02_create_tables.sql` creates the tables and indexes. `05_constraints.sql` creates the triggers and procedure. MySQL 8.0.16 or later is required for enforced CHECK constraints.

Direct SQL can insert an empty pending row into `sales_order`; MySQL foreign keys cannot enforce the existence of child rows. The normal creation path, `sp_place_order`, requires at least one line and creates the order and lines transactionally. The test suite also documents this direct-DML limitation.

### 7. Scripts and sample data

The scripts are in [`database/`](../database/):

1. `01_create_database.sql` creates/selects the schema.
2. `02_create_tables.sql` creates tables, keys, indexes, and CHECK constraints.
3. `05_constraints.sql` installs triggers and `sp_place_order`.
4. `03_insert_data.sql` loads sample categories, customers, channels, warehouses, products, inventory, and three orders.
5. `04_queries.sql` contains catalog, order, sales, customer-history, inventory, and integrity queries.

The seed is intentionally a one-time script and is not idempotent. It must not be rerun against the populated schema.

### 8. Testing and evidence

The project documents 22 test cases covering schema objects, seeded results, joins and aggregates, inventory, order placement, payment rules, state transitions, foreign keys, and audit queries. All 22 are recorded as PASS:

- TC-01–TC-12 have local Workbench evidence documented in the runtime checklist/report.
- TC-13–TC-22 are recorded as successful based on the project team's report; individual outputs were not supplied for independent review.

A second execution of the seed script produced duplicate-key Error 1062 and was rolled back. This does not change the successful initial seed execution. Do not rerun the seed. See [test_cases.md](testing/test_cases.md), [runtime_validation_checklist.md](testing/runtime_validation_checklist.md), and [runtime_validation_report.md](testing/runtime_validation_report.md) for the detailed test record and limitations.

### 9. Limitations

- The project manages current inventory balances, not an inventory movement ledger.
- There are no suppliers, purchasing, transfers, reservations, returns, refunds, taxes, shipping charges, or discounts.
- Direct database writes can bypass the normal procedure-based order creation path; an empty-order audit is included.
- Runtime evidence for TC-13–TC-22 is team-reported rather than attached per-test output.
- The database is not connected to a frontend, backend, payment gateway, marketplace, or shipping service.

### 10. Reproduction

Use MySQL 8.0.16 or later and run the five scripts in the order listed in the [README](../README.md). Run `03_insert_data.sql` only once against a new or explicitly disposable schema.

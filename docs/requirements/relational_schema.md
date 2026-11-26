# Relational Schema
## Phase 3 — Logical Design

**Status:** Logical design approved and implemented in the MySQL scripts; runtime validation is recorded complete. See `docs/testing/runtime_validation_report.md` for results and evidence provenance.
**Naming convention:** Lowercase `snake_case`; singular business concepts use descriptive relation names. No SQL or physical data types are specified here.

## 1. Relations

`PK` = primary key, `FK` = foreign key, `UQ` = alternate/unique key, `NN` = mandatory attribute.

### `product_category`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `category_id` | PK | Category identifier |
| `category_name` | NN, UQ | Category name |

### `product`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `product_id` | PK | Product identifier |
| `category_id` | FK → `product_category.category_id`, NN | The product's single category |
| `sku` | NN, UQ | Product stock-keeping identifier |
| `product_name` | NN | Display/business name |
| `current_unit_price` | NN, nonnegative | Current catalog price; not used to rewrite past sales |

### `customer`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `customer_id` | PK | Customer identifier |
| `customer_name` | NN | Customer name |
| `phone` | Optional | Customer contact number |
| `email` | Optional | Customer email |

### `sales_channel`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `channel_id` | PK | Channel identifier |
| `channel_name` | NN, UQ | One of the two supported values: `website`, `physical_store` |

### `warehouse`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `warehouse_id` | PK | Warehouse identifier |
| `warehouse_name` | NN | Warehouse name |
| `location` | Optional | Human-readable location |

### `sales_order`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `order_id` | PK | Order identifier |
| `customer_id` | FK → `customer.customer_id`, NN | Customer placing the order |
| `channel_id` | FK → `sales_channel.channel_id`, NN | Website or physical-store channel |
| `warehouse_id` | FK → `warehouse.warehouse_id`, NN | The single warehouse assigned to the order |
| `order_date` | NN | Date/time the order was created |
| `order_status` | NN, constrained domain | `pending`, `completed`, or `cancelled`; new orders are `pending` |

`order_total` is deliberately not stored. It is derived as `SUM(order_line.quantity × order_line.unit_price_at_sale)` for the order.

### `order_line`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `order_id` | PK part; FK → `sales_order.order_id`, NN | Parent order |
| `line_number` | PK part | Line sequence within the order |
| `product_id` | FK → `product.product_id`, NN | Product sold |
| `quantity` | NN, positive | Number of units on this line |
| `unit_price_at_sale` | NN, nonnegative | Sale-time unit price snapshot in VND |

The composite key `(order_id, line_number)` permits a product to appear on multiple distinct lines if needed, without losing line identity. The order/product many-to-many relationship is resolved by this relation.

### `payment`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `payment_id` | PK | Payment-record identifier |
| `order_id` | FK → `sales_order.order_id`, NN, UQ | Parent order; uniqueness enforces at most one payment record per order |
| `payment_amount` | NN, nonnegative | Amount recorded for the payment |
| `payment_status` | NN, constrained domain | `pending`, `paid`, or `failed` |
| `payment_date` | NN | Date/time of the payment record |

An unpaid order has no payment row. Payment retries change the status of the existing row; they do not create additional payment rows. Partial payments and refunds are outside the approved scope.

### `inventory`

| Attribute | Key/constraint | Meaning |
|---|---|---|
| `product_id` | PK part; FK → `product.product_id`, NN | Stocked product |
| `warehouse_id` | PK part; FK → `warehouse.warehouse_id`, NN | Stock location |
| `quantity_on_hand` | NN, nonnegative | Current stock balance |

The composite key `(product_id, warehouse_id)` resolves the product/warehouse many-to-many relationship and permits one balance per pair. Inventory movement history is out of scope.

## 2. Relationship cardinalities

| Parent/relationship | Child | Cardinality and participation |
|---|---|---|
| `product_category` groups `product` | `product` | One category has zero or many products; each product has exactly one category. |
| `customer` places `sales_order` | `sales_order` | One customer has zero or many orders; each order has exactly one customer. |
| `sales_channel` originates `sales_order` | `sales_order` | One channel has zero or many orders; each order has exactly one channel. |
| `warehouse` fulfills `sales_order` | `sales_order` | One warehouse fulfills zero or many orders; each order uses exactly one warehouse. |
| `sales_order` contains `order_line` | `order_line` | One order has one or more lines; each line belongs to exactly one order. |
| `product` appears on `order_line` | `order_line` | One product appears on zero or many lines; each line references exactly one product. |
| `sales_order` has `payment` | `payment` | One order has zero or one payment; each payment belongs to exactly one order. |
| `product` stocked at `warehouse` | `inventory` | Product and warehouse are many-to-many, resolved by one inventory row per product/warehouse pair. |

## 3. Status domains and transition rules

Allowed values and transition behavior are separate constraints:

- **Order status:** `pending`, `completed`, `cancelled`. New order status is `pending`. Only `pending → completed` and `pending → cancelled` are allowed. `completed` and `cancelled` are terminal.
- **Payment status:** `pending`, `paid`, `failed`. New payment status is `pending`. Allowed transitions are `pending → paid`, `pending → failed`, `failed → pending`, and `failed → paid`. `paid` is terminal. A retry updates the same payment row.
- Order status and payment status are independent. For example, an order's status is not a substitute for its payment status.
- Cancelling a pending order restores its stock. A pending order's line additions, updates, or deletions adjust inventory atomically; lines cannot be edited once the order is completed, cancelled, or has a payment record.
- A pending order may be cancelled after its payment is paid. The payment remains `paid`; no refund is recorded because refunds are out of scope.
- Each payment amount must equal the order total derived from its historical lines. Creating any payment freezes those lines so the amount cannot become stale.

The MySQL design enforces valid status values with `CHECK` constraints (on MySQL 8.0.16 or later) and enforces old-to-new transition rules with `BEFORE UPDATE` triggers that reject invalid transitions. A value-domain check alone does not enforce the transition graph.

## 4. Integrity and implementation notes

- Foreign keys should use restrictive deletion behavior for referenced historical data; cascading deletes must not erase sales history.
- Uniqueness of `payment.order_id` enforces zero-or-one payment per order. A foreign key alone would not enforce this upper bound.
- Positive order-line quantity, nonnegative prices/stock/payment amounts, and allowed status values are domain constraints.
- A `CHECK` on `inventory.quantity_on_hand` prevents a negative stored balance, but does not by itself make order placement safe under concurrent transactions. Inventory deduction must be atomic, verify sufficient stock, and prevent competing orders from consuming the same units.
- A foreign key cannot enforce that an order has at least one line. `sp_place_order` creates an order and its lines atomically; direct inserts into `sales_order` can still create an empty pending order, so normal order creation must use the procedure.
- Triggers in `database/05_constraints.sql` enforce status transitions, deduct stock on line insertion, adjust stock for pending-line edits/deletions, and restore stock on cancellation. Failed stock updates raise errors and roll back the statement. Cancellation restoration runs once; terminal status and line-edit rules prevent double restoration.
- A payment insert locks the order, requires at least one line, and requires the exact derived order total. Line changes are rejected once a payment record exists.
- A product's current price and `order_line.unit_price_at_sale` have different meanings. The latter is a historical fact and must not be updated when the catalog price changes.
- Order total is a derived aggregate, not a stored duplicate. Currency is VND; tax, shipping, and discounts are excluded.

## 5. Documented modeling assumptions

- `customer_name`, `product_name`, category/channel/warehouse names, SKU, order date, and payment date are required. Customer phone/email and warehouse location are optional descriptive attributes; phone/email are not assumed unique.
- SKU, category name, and channel name are treated as alternate keys. Only the two confirmed channel values are supported.
- A payment row records the single payment lifecycle for its order. It does not record a separate row for each retry.
- The order's customer and channel, and a payment's amount and date, are immutable historical facts.
- `payment_amount` is recorded but the model does not add a separate fee, tax, shipping, discount, or refund relation.
- Referenced products, customers, channels, warehouses, and orders are retained; they are not cascade-deleted.

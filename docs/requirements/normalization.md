# Normalization Analysis
## Phase 3 — Logical Design

This analysis applies to the approved basic sales model described in [relational_schema.md](./relational_schema.md). It focuses on the relations and functional dependencies implied by the documented business rules; it does not claim that normalization alone enforces transactional business rules.

## 1. First Normal Form (1NF)

Each relation has a primary key and each attribute stores one value from its domain:

- Product, customer, category, channel, warehouse, order, and payment facts are represented as separate rows rather than packed into repeating lists.
- An order's products are represented by multiple `order_line` rows, not a delimited product list or repeated columns on `sales_order`.
- Stock is represented by one `inventory` row for each `(product_id, warehouse_id)` pair.
- Contact fields (`phone`, `email`) are separate attributes; multiple contact values, if later required, would need a separate relation rather than a list stored in either field.
- Status attributes contain one status value per order or payment record.

## 2. Second Normal Form (2NF)

Every non-key attribute depends on the whole candidate key:

- Most relations use a single-attribute primary key, so partial dependency on part of a composite key does not arise.
- In `order_line`, `quantity`, `product_id`, and `unit_price_at_sale` describe the complete line identified by `(order_id, line_number)`. They do not depend on only `order_id` or only `line_number`.
- In `inventory`, `quantity_on_hand` depends on the complete pair `(product_id, warehouse_id)`. Product alone or warehouse alone cannot identify a balance.

## 3. Third Normal Form (3NF)

Non-key attributes describe the key, the whole key, and nothing but the key:

- Category names reside in `product_category`, not repeated on every product or order line.
- Customer, sales-channel, and warehouse descriptions are stored with their own identifiers and referenced from orders.
- Product catalog facts are stored with `product`; historical sale-time price is separately recorded on `order_line` because it describes the sale event, not the current product.
- Payment attributes depend on the payment record; `order_id` is unique so at most one payment row is associated with an order.
- `sales_order` does not duplicate product-line details or store a manually maintained order total. The total is derived from line quantity and sale-time unit price.
- Inventory is keyed by the product/warehouse pair, avoiding repeated copies of product or warehouse names in balance records.

## 4. Associative relations and controlled derivations

`order_line` resolves the conceptual many-to-many relationship between orders and products and carries the event attributes quantity and sale-time unit price. `inventory` resolves the many-to-many relationship between products and warehouses and carries the current quantity.

`order_total` is derived from order lines. It should not be stored as an independently updated value in this basic design, avoiding update anomalies when a line is added or corrected. The model intentionally does not store a separate `available_quantity` because the approved scope tracks a single on-hand balance and deducts it at order placement.

## 5. Limits and future re-evaluation

The model does not include stock movement history, split fulfillment, partial payments, refunds, discounts, tax, shipping, or multiple currencies. Adding these capabilities would introduce new relations and dependencies and would require a new normalization review. The schema's current-balance inventory also cannot explain historical stock changes; that is an accepted scope limitation, not an audit ledger.

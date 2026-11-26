# Multi-channel Sales Management System
## Phase 1 — Requirements Analysis

**Status:** Requirements and schema design approved; SQL implementation and runtime validation complete. All 22 test cases are recorded as PASS; see `docs/testing/runtime_validation_report.md` for evidence provenance.
**Project scope:** BASIC
**Target database:** MySQL 8.x

## 1. System overview

The system will provide a relational data store for recording and querying sales made through a website and physical stores. It will maintain product and category data, customer data, sales channels, orders and their product lines, payment records, warehouses, and stock by product and warehouse.

The database is expected to protect referential and quantity integrity and support common academic queries, including order details, sales summaries, customer purchase history, and inventory availability. This phase defines business needs only; it does not prescribe tables, columns, SQL, or a physical implementation.

### Objectives

- Keep sales and inventory data for the supported channels in one consistent database.
- Preserve the price charged on each order line as historical transaction data.
- Track stock at warehouse level and prevent negative quantities.
- Keep order progress distinct from payment progress.
- Support basic operational lookups and summary reporting.

## 2. Scope definition

### In scope

- Website and physical-store sales channels.
- Product catalog and product categories.
- Customer records.
- Sales orders and their product line items.
- Payment records associated with orders.
- Warehouses and inventory quantities by product and warehouse.
- Referential, domain, and business-integrity rules appropriate to the confirmed scope.
- SQL scripts and documentation for a MySQL 8.x database project in later phases.

### Out of scope unless explicitly added

- Frontend, backend/API, authentication, user roles, and application deployment.
- Live website, point-of-sale, marketplace, payment-gateway, shipping-carrier, or accounting integrations.
- Purchasing, suppliers, replenishment, stock transfers, returns, loyalty, promotions, and discount campaigns.
- Lot/serial tracking, reservations, multi-step fulfillment, and advanced inventory valuation.
- Tax, invoicing, or regulatory requirements not yet specified.

## 3. Functional requirements

| ID | Requirement |
|---|---|
| FR-01 | Record products with an identifier and the product information needed to distinguish and sell them. |
| FR-02 | Organize products into categories. |
| FR-03 | Record customer information and associate every sale with one customer. |
| FR-04 | Represent each order as belonging to one of the supported channels: website or physical store. |
| FR-05 | Record orders and one or more product line items, including quantity and the unit price agreed at the time of sale. |
| FR-06 | Record at most one payment per order and support queries that distinguish payment progress from order progress. |
| FR-07 | Record warehouses and the quantity of each product held at each warehouse. |
| FR-08 | Support basic retrieval of product/category, order/detail, payment, warehouse/inventory, and customer purchase-history information. |
| FR-09 | Support sales and inventory summaries using filtering, joins, grouping, and aggregate calculations. |
| FR-10 | Preserve valid relationships among records and reject invalid references or quantities as defined by the approved business rules. |
| FR-11 | Assign each order to exactly one warehouse and deduct its ordered quantities at order placement. |

## 4. Non-functional requirements

- **Platform compatibility:** The eventual implementation must use features supported by MySQL 8.x and be usable in MySQL Workbench.
- **Data integrity:** Primary/foreign-key relationships and appropriate domain constraints must prevent orphaned records and invalid values.
- **Historical accuracy:** Changes to current product pricing must not rewrite the price recorded for a past order line.
- **Consistency:** Conceptual, logical, physical, and test documentation must describe the same approved business rules.
- **Understandability:** Names and relationships should be clear and suitable for an academic database project; the design should avoid unnecessary complexity.
- **Queryability:** Common sales, purchase-history, and inventory questions should be answerable with ordinary SQL queries.
- **Maintainability:** The design and scripts should be organized and documented so the database can be recreated and reviewed.
- **Security/privacy:** Store only customer data necessary for the agreed use. Do not place plaintext credentials or payment-card secrets in the database. Specific privacy, retention, and access-control requirements remain to be confirmed.

## 5. Business rules

The following baseline rules reflect the project brief and confirmed review decisions. Details explicitly marked **pending** remain open:

1. Every order is associated with one of the two supported sales channels: website or physical store.
2. An order consists of order line items; each line refers to one valid product and records a positive quantity.
3. Each order line preserves its sale-time unit price. The current catalog price is not the source for historical order totals.
4. Order progress and payment progress are separate concepts and must not be conflated.
5. Inventory is tracked for a product at a warehouse. A product may be stocked at multiple warehouses, and a warehouse may stock multiple products.
6. Every order must identify one customer and is fulfilled from exactly one warehouse.
7. Inventory is deducted when an order is placed. The available quantity must not become negative; reservation/fulfillment workflow is not part of this basic scope.
8. Each order has at most one payment record, allowing an order to remain unpaid while pending. Payment progress remains distinct from order progress; refunds are out of scope.
9. Each product belongs to exactly one category. The supported channel set is limited to website and physical store.
10. Order status is pending, completed, or cancelled. New orders start pending; pending may transition to completed or cancelled; completed and cancelled are terminal.
11. Payment status is pending, paid, or failed. New payments start pending; pending may transition to paid or failed; failed may transition to pending for retry or to paid after a successful retry; paid is terminal. A retry updates the same payment record.
12. Cancelling a pending order restores its ordered quantities to the assigned warehouse. Order-line additions, updates, or deletions are allowed only while pending, before a payment record exists, and adjust inventory atomically.
13. A pending order may be cancelled even if its payment is already paid. The payment remains paid; no refund is recorded because refunds are out of scope.
14. Order total is the sum of each line's quantity multiplied by its sale-time unit price. VND is the currency; tax, shipping fees, and discounts are excluded.
15. Monetary values use exact decimal representation, never floating-point types.
16. Historical sales data must be retained; referenced records are not deleted by cascading actions. The accepted retention policy is documented below.

## 6. Initial entity candidates

These are business concepts, not a finalized relational schema.

| Candidate | Purpose |
|---|---|
| Product Category | Groups related products. |
| Product | Identifies an item offered for sale and potentially stocked. |
| Customer | Identifies the buyer associated with each order. |
| Sales Channel | Identifies the source/type of sale, including website and physical store. |
| Sales Order | Represents a sale/order made through one channel. |
| Order Line | Records a product, quantity, and historical sale price within an order. |
| Payment | Records payment activity related to an order. |
| Warehouse | Identifies a stock-holding location. |
| Inventory | Associates a product with a warehouse and its stock quantity. |

### Initial relationship expectations

- Product Category to Product: one category may group many products; each product belongs to exactly one category.
- Customer to Sales Order: one customer may have many orders; each order belongs to exactly one customer.
- Sales Channel to Sales Order: one channel may have many orders; each order has one channel.
- Sales Order to Order Line: one order has one or more lines; each line belongs to one order.
- Product to Order Line: one product may appear on many order lines; each line refers to one product. This resolves the order/product many-to-many relationship.
- Sales Order to Payment: an order has zero or one payment record; a payment record belongs to one order. Zero permits an order to remain unpaid while pending.
- Product to Inventory and Warehouse to Inventory: each is one-to-many to Inventory; together Product and Warehouse have a many-to-many relationship resolved by Inventory.
- Warehouse to Sales Order: one warehouse may fulfill many orders; each order is assigned to exactly one warehouse.

## 7. Review decisions

### Confirmed in review

- Every order must identify a customer; anonymous/guest orders are not required.
- There is at most one payment record per order. Partial payments, retries as separate payment records, and refunds are excluded.
- Each order is assigned to exactly one warehouse. Inventory is deducted at order placement.
- Each product belongs to exactly one category.
- The supported channels are only website and physical store.
- Inventory is represented as current balances per product/warehouse; movement history is not required.
- Currency is VND. Taxes, shipping fees, and discounts are excluded. The order total is quantity × unit price summed across order lines.
- Use a simple order lifecycle: pending, completed, cancelled.
- Order transitions: pending → completed or cancelled; completed/cancelled are terminal.
- Payment statuses: pending, paid, failed. Transitions: pending → paid/failed; failed → pending/paid; paid is terminal. A retry updates the existing payment record.
- Cancelling a pending order restores its stock. Pending order-line edits adjust stock atomically; completed/cancelled orders cannot be edited.
- A pending paid order may be cancelled; its payment remains paid and no refund is created.
- A payment covers the full derived order total. Once a payment record exists, the order's lines cannot be added, edited, or deleted.
- Monetary values must use DECIMAL, not FLOAT or DOUBLE.

### Accepted assumption

- **Deletion and retention:** Retain historical orders and their line/payment data; prevent deletion of referenced products, customers, channels, and warehouses rather than cascading deletion into sales history. Catalog records may be marked inactive in a later design if needed.
- **Historical order/payment facts:** The order's customer and channel, and a payment's amount and date, are immutable. The amount of a new payment must equal the order total derived from its lines.

## Phase gate

Requirements, conceptual/logical/physical design, and the MySQL scripts are complete. Runtime validation is recorded as 22 PASS cases in `docs/testing/runtime_validation_report.md`: TC-01–TC-12 have local Workbench evidence, while TC-13–TC-22 are reported as successful by the project team without individual outputs attached. The pre-execution technical review is a historical review; the runtime report and checklist contain the current validation status.

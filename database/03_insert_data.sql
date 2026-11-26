-- Install order/inventory constraints first:
-- 01_create_database.sql, 02_create_tables.sql, 05_constraints.sql, then this file.
-- Run this seed once against an empty project database.
USE multi_channel_sales_management;

START TRANSACTION;

INSERT INTO product_category (category_id, category_name) VALUES
    (1, 'Electronics'),
    (2, 'Home and Kitchen');

INSERT INTO customer (customer_id, customer_name, phone, email) VALUES
    (201, 'Nguyen Minh Anh', '+84901000001', 'minh.anh@example.test'),
    (202, 'Tran Quoc Bao', '+84901000002', 'quoc.bao@example.test'),
    (203, 'Le Thu Ha', '+84901000003', 'thu.ha@example.test');

INSERT INTO sales_channel (channel_id, channel_name) VALUES
    (1, 'website'),
    (2, 'physical_store');

INSERT INTO warehouse (warehouse_id, warehouse_name, location) VALUES
    (1, 'Hanoi Main Warehouse', 'Hanoi'),
    (2, 'Ho Chi Minh Store Stockroom', 'Ho Chi Minh City');

INSERT INTO product (
    product_id,
    category_id,
    sku,
    product_name,
    current_unit_price
) VALUES
    (1001, 1, 'ELEC-CHG-065', 'USB-C Charger 65W', 650000.00),
    (1002, 1, 'ELEC-MOU-001', 'Wireless Mouse', 350000.00),
    (1003, 2, 'HOME-MUG-500', 'Stainless Travel Mug 500ml', 220000.00);

INSERT INTO inventory (product_id, warehouse_id, quantity_on_hand) VALUES
    (1001, 1, 20),
    (1001, 2, 8),
    (1002, 1, 12),
    (1002, 2, 10),
    (1003, 1, 4),
    (1003, 2, 15);

COMMIT;

CALL sp_place_order(
    201,
    'website',
    1,
    JSON_ARRAY(
        JSON_OBJECT('product_id', 1001, 'quantity', 2),
        JSON_OBJECT('product_id', 1002, 'quantity', 1)
    ),
    @order_1
);

START TRANSACTION;
INSERT INTO payment (order_id, payment_amount)
SELECT @order_1, SUM(quantity * unit_price_at_sale)
FROM order_line
WHERE order_id = @order_1;
UPDATE payment
SET payment_status = 'paid'
WHERE order_id = @order_1;
UPDATE sales_order
SET order_status = 'completed'
WHERE order_id = @order_1;
COMMIT;

CALL sp_place_order(
    202,
    'physical_store',
    2,
    JSON_ARRAY(
        JSON_OBJECT('product_id', 1003, 'quantity', 3)
    ),
    @order_2
);

START TRANSACTION;
INSERT INTO payment (order_id, payment_amount)
SELECT @order_2, SUM(quantity * unit_price_at_sale)
FROM order_line
WHERE order_id = @order_2;
UPDATE payment
SET payment_status = 'failed'
WHERE order_id = @order_2;
UPDATE payment
SET payment_status = 'pending'
WHERE order_id = @order_2;
UPDATE payment
SET payment_status = 'paid'
WHERE order_id = @order_2;
COMMIT;

CALL sp_place_order(
    203,
    'website',
    1,
    JSON_ARRAY(
        JSON_OBJECT('product_id', 1001, 'quantity', 1)
    ),
    @order_3
);

UPDATE sales_order
SET order_status = 'cancelled'
WHERE order_id = @order_3;

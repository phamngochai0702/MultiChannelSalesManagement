USE multi_channel_sales_management;

-- Product catalog with its category.
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.current_unit_price
FROM product AS p
JOIN product_category AS c
    ON c.category_id = p.category_id
ORDER BY c.category_name, p.product_name;

-- Order detail with customer, channel, warehouse, lines, and calculated total.
SELECT
    o.order_id,
    o.order_date,
    o.order_status,
    c.customer_name,
    sc.channel_name,
    w.warehouse_name,
    ol.line_number,
    p.sku,
    p.product_name,
    ol.quantity,
    ol.unit_price_at_sale,
    ol.quantity * ol.unit_price_at_sale AS line_total
FROM sales_order AS o
JOIN customer AS c
    ON c.customer_id = o.customer_id
JOIN sales_channel AS sc
    ON sc.channel_id = o.channel_id
JOIN warehouse AS w
    ON w.warehouse_id = o.warehouse_id
JOIN order_line AS ol
    ON ol.order_id = o.order_id
JOIN product AS p
    ON p.product_id = ol.product_id
ORDER BY o.order_id, ol.line_number;

-- Order totals are calculated from historical line prices, never current catalog prices.
SELECT
    o.order_id,
    o.order_status,
    SUM(ol.quantity * ol.unit_price_at_sale) AS order_total_vnd
FROM sales_order AS o
JOIN order_line AS ol
    ON ol.order_id = o.order_id
GROUP BY o.order_id, o.order_status
ORDER BY o.order_id;

-- Customer purchase history.
SELECT
    c.customer_id,
    c.customer_name,
    o.order_id,
    o.order_date,
    o.order_status,
    SUM(ol.quantity * ol.unit_price_at_sale) AS order_total_vnd
FROM customer AS c
JOIN sales_order AS o
    ON o.customer_id = c.customer_id
JOIN order_line AS ol
    ON ol.order_id = o.order_id
GROUP BY c.customer_id, c.customer_name, o.order_id, o.order_date, o.order_status
ORDER BY c.customer_id, o.order_date DESC;

-- Completed-order sales by channel; cancelled and pending orders are not counted here.
SELECT
    sc.channel_name,
    COUNT(DISTINCT o.order_id) AS completed_order_count,
    COALESCE(SUM(ol.quantity * ol.unit_price_at_sale), 0) AS completed_sales_vnd
FROM sales_channel AS sc
LEFT JOIN sales_order AS o
    ON o.channel_id = sc.channel_id
   AND o.order_status = 'completed'
LEFT JOIN order_line AS ol
    ON ol.order_id = o.order_id
GROUP BY sc.channel_id, sc.channel_name
ORDER BY completed_sales_vnd DESC, sc.channel_name;

-- Sales totals by order status and channel.
SELECT
    sc.channel_name,
    o.order_status,
    COUNT(DISTINCT o.order_id) AS order_count,
    SUM(ol.quantity * ol.unit_price_at_sale) AS order_value_vnd
FROM sales_order AS o
JOIN sales_channel AS sc
    ON sc.channel_id = o.channel_id
JOIN order_line AS ol
    ON ol.order_id = o.order_id
GROUP BY sc.channel_name, o.order_status
ORDER BY sc.channel_name, o.order_status;

-- Current inventory balance by product and warehouse.
SELECT
    p.sku,
    p.product_name,
    w.warehouse_name,
    i.quantity_on_hand
FROM inventory AS i
JOIN product AS p
    ON p.product_id = i.product_id
JOIN warehouse AS w
    ON w.warehouse_id = i.warehouse_id
ORDER BY p.product_name, w.warehouse_name;

-- Example low-stock lookup using a query threshold of five units.
SELECT
    p.sku,
    p.product_name,
    w.warehouse_name,
    i.quantity_on_hand
FROM inventory AS i
JOIN product AS p
    ON p.product_id = i.product_id
JOIN warehouse AS w
    ON w.warehouse_id = i.warehouse_id
WHERE i.quantity_on_hand <= 5
ORDER BY i.quantity_on_hand, p.product_name;

-- Payment and order statuses are shown separately.
SELECT
    o.order_id,
    o.order_status,
    p.payment_amount,
    p.payment_status,
    p.payment_date
FROM sales_order AS o
LEFT JOIN payment AS p
    ON p.order_id = o.order_id
ORDER BY o.order_id;

-- Foreign-key validation: each result should return zero rows.
SELECT 'product.category_id' AS relationship, p.category_id AS orphan_id
FROM product AS p
LEFT JOIN product_category AS c
    ON c.category_id = p.category_id
WHERE c.category_id IS NULL
UNION ALL
SELECT 'sales_order.customer_id', o.customer_id
FROM sales_order AS o
LEFT JOIN customer AS c
    ON c.customer_id = o.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'sales_order.channel_id', o.channel_id
FROM sales_order AS o
LEFT JOIN sales_channel AS sc
    ON sc.channel_id = o.channel_id
WHERE sc.channel_id IS NULL
UNION ALL
SELECT 'sales_order.warehouse_id', o.warehouse_id
FROM sales_order AS o
LEFT JOIN warehouse AS w
    ON w.warehouse_id = o.warehouse_id
WHERE w.warehouse_id IS NULL
UNION ALL
SELECT 'order_line.order_id', ol.order_id
FROM order_line AS ol
LEFT JOIN sales_order AS o
    ON o.order_id = ol.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'order_line.product_id', ol.product_id
FROM order_line AS ol
LEFT JOIN product AS p
    ON p.product_id = ol.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'payment.order_id', pm.order_id
FROM payment AS pm
LEFT JOIN sales_order AS o
    ON o.order_id = pm.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'inventory.product_id', i.product_id
FROM inventory AS i
LEFT JOIN product AS p
    ON p.product_id = i.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'inventory.warehouse_id', i.warehouse_id
FROM inventory AS i
LEFT JOIN warehouse AS w
    ON w.warehouse_id = i.warehouse_id
WHERE w.warehouse_id IS NULL;

-- Database-level invariant checks: each result should return zero rows.
SELECT o.order_id
FROM sales_order AS o
LEFT JOIN order_line AS ol
    ON ol.order_id = o.order_id
GROUP BY o.order_id
HAVING COUNT(ol.line_number) = 0;

SELECT pm.order_id, pm.payment_amount, SUM(ol.quantity * ol.unit_price_at_sale) AS order_total
FROM payment AS pm
JOIN order_line AS ol
    ON ol.order_id = pm.order_id
GROUP BY pm.order_id, pm.payment_amount
HAVING pm.payment_amount <> SUM(ol.quantity * ol.unit_price_at_sale);

-- Constraint validation: each result should return zero rows.
SELECT product_id, warehouse_id, quantity_on_hand
FROM inventory
WHERE quantity_on_hand < 0
UNION ALL
SELECT product_id, warehouse_id, quantity_on_hand
FROM inventory
WHERE quantity_on_hand IS NULL;

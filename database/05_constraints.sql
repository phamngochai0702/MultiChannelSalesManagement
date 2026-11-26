-- Install after 01_create_database.sql and 02_create_tables.sql, before 03_insert_data.sql.
-- sp_place_order owns its transaction; call it outside a caller-managed transaction.
USE multi_channel_sales_management;

DROP TRIGGER IF EXISTS trg_sales_order_before_insert;
DROP TRIGGER IF EXISTS trg_sales_order_before_update;
DROP TRIGGER IF EXISTS trg_sales_order_after_update;
DROP TRIGGER IF EXISTS trg_order_line_before_insert;
DROP TRIGGER IF EXISTS trg_order_line_after_insert;
DROP TRIGGER IF EXISTS trg_order_line_before_update;
DROP TRIGGER IF EXISTS trg_order_line_after_update;
DROP TRIGGER IF EXISTS trg_order_line_before_delete;
DROP TRIGGER IF EXISTS trg_order_line_after_delete;
DROP TRIGGER IF EXISTS trg_payment_before_insert;
DROP TRIGGER IF EXISTS trg_payment_before_update;
DROP TRIGGER IF EXISTS trg_payment_before_delete;
DROP PROCEDURE IF EXISTS sp_place_order;

DELIMITER $$

CREATE TRIGGER trg_sales_order_before_insert
BEFORE INSERT ON sales_order
FOR EACH ROW
BEGIN
    IF NEW.order_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'New orders must start in pending status';
    END IF;
END$$

CREATE TRIGGER trg_sales_order_before_update
BEFORE UPDATE ON sales_order
FOR EACH ROW
BEGIN
    DECLARE v_line_count BIGINT UNSIGNED DEFAULT 0;

    IF NEW.customer_id <> OLD.customer_id
       OR NEW.channel_id <> OLD.channel_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order customer and channel are historical facts';
    END IF;

    IF NEW.warehouse_id <> OLD.warehouse_id THEN
        SELECT COUNT(*)
          INTO v_line_count
          FROM order_line
         WHERE order_id = OLD.order_id;

        IF v_line_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Warehouse cannot change after order lines exist';
        END IF;
    END IF;

    IF NEW.order_status <> OLD.order_status THEN
        IF OLD.order_status <> 'pending'
           OR NEW.order_status NOT IN ('completed', 'cancelled') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Invalid order status transition';
        END IF;

        SELECT COUNT(*)
          INTO v_line_count
          FROM order_line
         WHERE order_id = OLD.order_id;

        IF v_line_count = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'An order must have at least one line before completion or cancellation';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_sales_order_after_update
AFTER UPDATE ON sales_order
FOR EACH ROW
BEGIN
    DECLARE v_expected_rows BIGINT UNSIGNED DEFAULT 0;

    IF OLD.order_status = 'pending' AND NEW.order_status = 'cancelled' THEN
        SELECT COUNT(DISTINCT product_id)
          INTO v_expected_rows
          FROM order_line
         WHERE order_id = NEW.order_id;

        UPDATE inventory AS i
        JOIN (
            SELECT product_id, SUM(quantity) AS quantity_to_restore
              FROM order_line
             WHERE order_id = NEW.order_id
             GROUP BY product_id
        ) AS lines_to_restore
          ON lines_to_restore.product_id = i.product_id
         AND i.warehouse_id = NEW.warehouse_id
           SET i.quantity_on_hand =
               i.quantity_on_hand + lines_to_restore.quantity_to_restore;

        IF ROW_COUNT() <> v_expected_rows THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Could not restore all cancelled-order inventory';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_order_line_before_insert
BEFORE INSERT ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_order_status VARCHAR(16);
    DECLARE v_payment_count BIGINT UNSIGNED DEFAULT 0;

    SELECT order_status
      INTO v_order_status
      FROM sales_order
     WHERE order_id = NEW.order_id
     FOR UPDATE;

    IF v_order_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order lines can only be added to pending orders';
    END IF;

    SELECT COUNT(*)
      INTO v_payment_count
      FROM payment
     WHERE order_id = NEW.order_id;

    IF v_payment_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order lines cannot change after a payment record exists';
    END IF;
END$$

CREATE TRIGGER trg_order_line_after_insert
AFTER INSERT ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_warehouse_id BIGINT UNSIGNED;

    SELECT warehouse_id
      INTO v_warehouse_id
      FROM sales_order
     WHERE order_id = NEW.order_id;

    UPDATE inventory
       SET quantity_on_hand = quantity_on_hand - NEW.quantity
     WHERE product_id = NEW.product_id
       AND warehouse_id = v_warehouse_id
       AND quantity_on_hand >= NEW.quantity;

    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient inventory for order line';
    END IF;
END$$

CREATE TRIGGER trg_order_line_before_update
BEFORE UPDATE ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_order_status VARCHAR(16);
    DECLARE v_payment_count BIGINT UNSIGNED DEFAULT 0;

    IF NEW.order_id <> OLD.order_id
       OR NEW.line_number <> OLD.line_number THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order-line identity cannot be changed';
    END IF;

    SELECT order_status
      INTO v_order_status
      FROM sales_order
     WHERE order_id = OLD.order_id
     FOR UPDATE;

    IF v_order_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only pending order lines can be edited';
    END IF;

    SELECT COUNT(*)
      INTO v_payment_count
      FROM payment
     WHERE order_id = OLD.order_id;

    IF v_payment_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order lines cannot change after a payment record exists';
    END IF;
END$$

CREATE TRIGGER trg_order_line_after_update
AFTER UPDATE ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_warehouse_id BIGINT UNSIGNED;
    DECLARE v_quantity_delta INT UNSIGNED;

    SELECT warehouse_id
      INTO v_warehouse_id
      FROM sales_order
     WHERE order_id = NEW.order_id;

    IF NEW.product_id = OLD.product_id THEN
        IF NEW.quantity > OLD.quantity THEN
            SET v_quantity_delta = NEW.quantity - OLD.quantity;

            UPDATE inventory
               SET quantity_on_hand = quantity_on_hand - v_quantity_delta
             WHERE product_id = NEW.product_id
               AND warehouse_id = v_warehouse_id
               AND quantity_on_hand >= v_quantity_delta;

            IF ROW_COUNT() <> 1 THEN
                SIGNAL SQLSTATE '45000'
                    SET MESSAGE_TEXT = 'Insufficient inventory for increased order quantity';
            END IF;
        ELSEIF NEW.quantity < OLD.quantity THEN
            UPDATE inventory
               SET quantity_on_hand = quantity_on_hand + (OLD.quantity - NEW.quantity)
             WHERE product_id = OLD.product_id
               AND warehouse_id = v_warehouse_id;

            IF ROW_COUNT() <> 1 THEN
                SIGNAL SQLSTATE '45000'
                    SET MESSAGE_TEXT = 'Could not restore inventory for reduced order quantity';
            END IF;
        END IF;
    ELSE
        UPDATE inventory
           SET quantity_on_hand = quantity_on_hand + OLD.quantity
         WHERE product_id = OLD.product_id
           AND warehouse_id = v_warehouse_id;

        IF ROW_COUNT() <> 1 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Could not restore inventory for replaced order product';
        END IF;

        UPDATE inventory
           SET quantity_on_hand = quantity_on_hand - NEW.quantity
         WHERE product_id = NEW.product_id
           AND warehouse_id = v_warehouse_id
           AND quantity_on_hand >= NEW.quantity;

        IF ROW_COUNT() <> 1 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Insufficient inventory for replacement product';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_order_line_before_delete
BEFORE DELETE ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_order_status VARCHAR(16);
    DECLARE v_line_count BIGINT UNSIGNED DEFAULT 0;
    DECLARE v_payment_count BIGINT UNSIGNED DEFAULT 0;

    SELECT order_status
      INTO v_order_status
      FROM sales_order
     WHERE order_id = OLD.order_id
     FOR UPDATE;

    IF v_order_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only pending order lines can be deleted';
    END IF;

    SELECT COUNT(*)
      INTO v_payment_count
      FROM payment
     WHERE order_id = OLD.order_id;

    IF v_payment_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Order lines cannot change after a payment record exists';
    END IF;

    SELECT COUNT(*)
      INTO v_line_count
      FROM order_line
     WHERE order_id = OLD.order_id;

    IF v_line_count <= 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'An order must retain at least one line';
    END IF;
END$$

CREATE TRIGGER trg_order_line_after_delete
AFTER DELETE ON order_line
FOR EACH ROW
BEGIN
    DECLARE v_warehouse_id BIGINT UNSIGNED;

    SELECT warehouse_id
      INTO v_warehouse_id
      FROM sales_order
     WHERE order_id = OLD.order_id;

    UPDATE inventory
       SET quantity_on_hand = quantity_on_hand + OLD.quantity
     WHERE product_id = OLD.product_id
       AND warehouse_id = v_warehouse_id;

    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Could not restore inventory for deleted order line';
    END IF;
END$$

CREATE TRIGGER trg_payment_before_insert
BEFORE INSERT ON payment
FOR EACH ROW
BEGIN
    DECLARE v_order_id BIGINT UNSIGNED;
    DECLARE v_line_count BIGINT UNSIGNED DEFAULT 0;
    DECLARE v_order_total DECIMAL(65, 2) DEFAULT 0;

    IF NEW.payment_status <> 'pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'New payments must start in pending status';
    END IF;

    SELECT order_id
      INTO v_order_id
      FROM sales_order
     WHERE order_id = NEW.order_id
     FOR UPDATE;

    SELECT COUNT(*), COALESCE(SUM(quantity * unit_price_at_sale), 0)
      INTO v_line_count, v_order_total
      FROM order_line
     WHERE order_id = NEW.order_id;

    IF v_line_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A payment requires an order with at least one line';
    END IF;

    IF NEW.payment_amount <> v_order_total THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment amount must equal the full order total';
    END IF;
END$$

CREATE TRIGGER trg_payment_before_update
BEFORE UPDATE ON payment
FOR EACH ROW
BEGIN
    IF NEW.order_id <> OLD.order_id
       OR NEW.payment_amount <> OLD.payment_amount
       OR NEW.payment_date <> OLD.payment_date THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment identity and amount are immutable';
    END IF;

    IF NEW.payment_status <> OLD.payment_status THEN
        IF NOT (
            (OLD.payment_status = 'pending'
                AND NEW.payment_status IN ('paid', 'failed'))
            OR
            (OLD.payment_status = 'failed'
                AND NEW.payment_status IN ('pending', 'paid'))
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Invalid payment status transition';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_payment_before_delete
BEFORE DELETE ON payment
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Payment history cannot be deleted';
END$$

CREATE PROCEDURE sp_place_order(
    IN p_customer_id BIGINT UNSIGNED,
    IN p_channel_name VARCHAR(30),
    IN p_warehouse_id BIGINT UNSIGNED,
    IN p_lines JSON,
    OUT p_order_id BIGINT UNSIGNED
)
BEGIN
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_line_number INT UNSIGNED;
    DECLARE v_product_id BIGINT UNSIGNED;
    DECLARE v_quantity INT UNSIGNED;
    DECLARE v_unit_price DECIMAL(15, 2);
    DECLARE v_channel_id BIGINT UNSIGNED;

    DECLARE order_lines_cursor CURSOR FOR
        SELECT line_number, product_id, quantity
          FROM JSON_TABLE(
              p_lines,
              '$[*]' COLUMNS (
                  line_number FOR ORDINALITY,
                  product_id BIGINT UNSIGNED PATH '$.product_id'
                      ERROR ON EMPTY ERROR ON ERROR,
                  quantity INT UNSIGNED PATH '$.quantity'
                      ERROR ON EMPTY ERROR ON ERROR
              )
          ) AS requested_lines;

    DECLARE CONTINUE HANDLER FOR NOT FOUND
        SET v_done = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    IF p_lines IS NULL
       OR JSON_TYPE(p_lines) <> 'ARRAY'
       OR JSON_LENGTH(p_lines) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'At least one order line is required';
    END IF;

    SELECT channel_id
      INTO v_channel_id
      FROM sales_channel
     WHERE channel_name = p_channel_name;

    IF v_channel_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Unknown sales channel';
    END IF;

    INSERT INTO sales_order (customer_id, channel_id, warehouse_id)
    VALUES (p_customer_id, v_channel_id, p_warehouse_id);

    SET p_order_id = LAST_INSERT_ID();
    SET v_done = FALSE;

    OPEN order_lines_cursor;

    read_order_lines: LOOP
        FETCH order_lines_cursor
         INTO v_line_number, v_product_id, v_quantity;

        IF v_done THEN
            LEAVE read_order_lines;
        END IF;

        IF v_quantity IS NULL OR v_quantity = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Order-line quantity must be positive';
        END IF;

        SET v_unit_price = NULL;

        SELECT current_unit_price
          INTO v_unit_price
          FROM product
         WHERE product_id = v_product_id;

        IF v_unit_price IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Unknown product in order lines';
        END IF;

        INSERT INTO order_line (
            order_id,
            line_number,
            product_id,
            quantity,
            unit_price_at_sale
        )
        VALUES (
            p_order_id,
            v_line_number,
            v_product_id,
            v_quantity,
            v_unit_price
        );
    END LOOP;

    CLOSE order_lines_cursor;
    COMMIT;
END$$

DELIMITER ;

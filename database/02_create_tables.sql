-- Requires MySQL 8.0.16+ so CHECK constraints are enforced.
-- Install triggers and sp_place_order from database/05_constraints.sql after this file.
USE multi_channel_sales_management;

CREATE TABLE product_category (
    category_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    category_name VARCHAR(100) NOT NULL,
    PRIMARY KEY (category_id),
    CONSTRAINT uq_product_category_name UNIQUE (category_name)
) ENGINE = InnoDB;

CREATE TABLE customer (
    customer_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    customer_name VARCHAR(150) NOT NULL,
    phone VARCHAR(32) NULL,
    email VARCHAR(254) NULL,
    PRIMARY KEY (customer_id)
) ENGINE = InnoDB;

CREATE TABLE sales_channel (
    channel_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    channel_name VARCHAR(30) NOT NULL,
    PRIMARY KEY (channel_id),
    CONSTRAINT uq_sales_channel_name UNIQUE (channel_name),
    CONSTRAINT chk_sales_channel_name
        CHECK (channel_name IN ('website', 'physical_store'))
) ENGINE = InnoDB;

CREATE TABLE warehouse (
    warehouse_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    warehouse_name VARCHAR(150) NOT NULL,
    location VARCHAR(255) NULL,
    PRIMARY KEY (warehouse_id)
) ENGINE = InnoDB;

CREATE TABLE product (
    product_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    category_id BIGINT UNSIGNED NOT NULL,
    sku VARCHAR(64) NOT NULL,
    product_name VARCHAR(200) NOT NULL,
    current_unit_price DECIMAL(15, 2) NOT NULL,
    PRIMARY KEY (product_id),
    CONSTRAINT uq_product_sku UNIQUE (sku),
    CONSTRAINT chk_product_current_unit_price
        CHECK (current_unit_price >= 0),
    INDEX idx_product_category_id (category_id),
    CONSTRAINT fk_product_category
        FOREIGN KEY (category_id)
        REFERENCES product_category (category_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE sales_order (
    order_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    customer_id BIGINT UNSIGNED NOT NULL,
    channel_id BIGINT UNSIGNED NOT NULL,
    warehouse_id BIGINT UNSIGNED NOT NULL,
    order_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    order_status VARCHAR(16) NOT NULL DEFAULT 'pending',
    PRIMARY KEY (order_id),
    CONSTRAINT chk_sales_order_status
        CHECK (order_status IN ('pending', 'completed', 'cancelled')),
    INDEX idx_sales_order_customer_date (customer_id, order_date),
    INDEX idx_sales_order_channel_date (channel_id, order_date),
    INDEX idx_sales_order_warehouse_date (warehouse_id, order_date),
    INDEX idx_sales_order_status_date (order_status, order_date),
    CONSTRAINT fk_sales_order_customer
        FOREIGN KEY (customer_id)
        REFERENCES customer (customer_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,
    CONSTRAINT fk_sales_order_channel
        FOREIGN KEY (channel_id)
        REFERENCES sales_channel (channel_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,
    CONSTRAINT fk_sales_order_warehouse
        FOREIGN KEY (warehouse_id)
        REFERENCES warehouse (warehouse_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE order_line (
    order_id BIGINT UNSIGNED NOT NULL,
    line_number INT UNSIGNED NOT NULL,
    product_id BIGINT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    unit_price_at_sale DECIMAL(15, 2) NOT NULL,
    PRIMARY KEY (order_id, line_number),
    CONSTRAINT chk_order_line_number
        CHECK (line_number > 0),
    CONSTRAINT chk_order_line_quantity
        CHECK (quantity > 0),
    CONSTRAINT chk_order_line_unit_price
        CHECK (unit_price_at_sale >= 0),
    INDEX idx_order_line_product_id (product_id),
    CONSTRAINT fk_order_line_order
        FOREIGN KEY (order_id)
        REFERENCES sales_order (order_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,
    CONSTRAINT fk_order_line_product
        FOREIGN KEY (product_id)
        REFERENCES product (product_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE payment (
    payment_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    order_id BIGINT UNSIGNED NOT NULL,
    payment_amount DECIMAL(15, 2) NOT NULL,
    payment_status VARCHAR(16) NOT NULL DEFAULT 'pending',
    payment_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (payment_id),
    CONSTRAINT uq_payment_order UNIQUE (order_id),
    CONSTRAINT chk_payment_amount
        CHECK (payment_amount >= 0),
    CONSTRAINT chk_payment_status
        CHECK (payment_status IN ('pending', 'paid', 'failed')),
    INDEX idx_payment_status (payment_status),
    CONSTRAINT fk_payment_order
        FOREIGN KEY (order_id)
        REFERENCES sales_order (order_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE = InnoDB;

CREATE TABLE inventory (
    product_id BIGINT UNSIGNED NOT NULL,
    warehouse_id BIGINT UNSIGNED NOT NULL,
    quantity_on_hand INT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (product_id, warehouse_id),
    CONSTRAINT chk_inventory_quantity
        CHECK (quantity_on_hand >= 0),
    INDEX idx_inventory_warehouse_product (warehouse_id, product_id),
    CONSTRAINT fk_inventory_product
        FOREIGN KEY (product_id)
        REFERENCES product (product_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT,
    CONSTRAINT fk_inventory_warehouse
        FOREIGN KEY (warehouse_id)
        REFERENCES warehouse (warehouse_id)
        ON UPDATE RESTRICT
        ON DELETE RESTRICT
) ENGINE = InnoDB;

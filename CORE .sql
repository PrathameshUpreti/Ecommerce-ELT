USE WAREHOUSE ECOM_TRANSFORM_WH;
USE SCHEMA ECOMMERCE_DB.CORE;

CREATE OR REPLACE TABLE CORE.DIM_PRODUCTS(
    product_sk NUMBER AUTOINCREMENT PRIMARY KEY,
    product_id NUMBER NOT NULL,
    title VARCHAR,
    price FLOAT,
    category VARCHAR,
    description VARCHAR,
    image_url VARCHAR,
    rating_rate FLOAT,
    rating_count NUMBER,
    eff_start_date  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    eff_end_date    TIMESTAMP_NTZ DEFAULT TO_TIMESTAMP('9999-12-31'),
    is_current      BOOLEAN DEFAULT TRUE
);

CREATE OR REPLACE TABLE CORE.DIM_USERS(
    user_sk NUMBER AUTOINCREMENT PRIMARY KEY,
    user_id NUMBER NOT NULL,
    email VARCHAR,
    username VARCHAR,
    first_name VARCHAR,
    last_name VARCHAR,
    phone VARCHAR,
    street VARCHAR,
    street_number NUMBER,
    city VARCHAR,
    zipcode VARCHAR,
    geo_lat VARCHAR,
    geo_long VARCHAR,
    eff_start_date  TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    eff_end_date    TIMESTAMP_NTZ DEFAULT TO_TIMESTAMP('9999-12-31'),
    is_current      BOOLEAN DEFAULT TRUE
);

CREATE OR REPLACE TABLE CORE.FACT_CARTS(
    cart_sk NUMBER AUTOINCREMENT PRIMARY KEY,
    cart_id NUMBER,
    user_fk NUMBER,
    product_fk NUMBER,
    cart_date TIMESTAMP_NTZ,
    quantity NUMBER,
    loaded_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- =============================================
-- SCD TYPE 2 MERGE: DIM_PRODUCTS
-- =============================================
MERGE INTO ECOMMERCE_DB.CORE.DIM_PRODUCTS AS tgt
USING ECOMMERCE_DB.STAGING.STG_PRODUCTS AS src
ON tgt.product_id = src.product_id AND tgt.is_current = TRUE
WHEN MATCHED AND (
    tgt.title != src.title OR
    tgt.price != src.price OR
    tgt.category != src.category OR
    tgt.description != src.description OR
    tgt.image_url != src.image_url OR
    tgt.rating_rate != src.rating_rate OR
    tgt.rating_count != src.rating_count
) THEN UPDATE SET
    tgt.is_current = FALSE,
    tgt.eff_end_date = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (product_id, title, price, category, description, image_url, rating_rate, rating_count, eff_start_date, eff_end_date, is_current)
VALUES (src.product_id, src.title, src.price, src.category, src.description, src.image_url, src.rating_rate, src.rating_count, CURRENT_TIMESTAMP(), '9999-12-31', TRUE);

INSERT INTO ECOMMERCE_DB.CORE.DIM_PRODUCTS (product_id, title, price, category, description, image_url, rating_rate, rating_count, eff_start_date, eff_end_date, is_current)
SELECT src.product_id, src.title, src.price, src.category, src.description, src.image_url, src.rating_rate, src.rating_count, CURRENT_TIMESTAMP(), '9999-12-31', TRUE
FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS src
JOIN ECOMMERCE_DB.CORE.DIM_PRODUCTS tgt
    ON src.product_id = tgt.product_id
    AND tgt.is_current = FALSE
    AND tgt.eff_end_date = (SELECT MAX(eff_end_date) FROM ECOMMERCE_DB.CORE.DIM_PRODUCTS WHERE product_id = src.product_id AND is_current = FALSE)
WHERE NOT EXISTS (
    SELECT 1 FROM ECOMMERCE_DB.CORE.DIM_PRODUCTS
    WHERE product_id = src.product_id AND is_current = TRUE
);

-- =============================================
-- SCD TYPE 2 MERGE: DIM_USERS
-- =============================================
MERGE INTO ECOMMERCE_DB.CORE.DIM_USERS AS tgt
USING ECOMMERCE_DB.STAGING.STG_USERS AS src
ON tgt.user_id = src.user_id AND tgt.is_current = TRUE
WHEN MATCHED AND (
    tgt.email != src.email OR
    tgt.username != src.username OR
    tgt.first_name != src.first_name OR
    tgt.last_name != src.last_name OR
    tgt.phone != src.phone OR
    tgt.street != src.street OR
    tgt.city != src.city OR
    tgt.zipcode != src.zipcode
) THEN UPDATE SET
    tgt.is_current = FALSE,
    tgt.eff_end_date = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (user_id, email, username, first_name, last_name, phone, street, street_number, city, zipcode, geo_lat, geo_long, eff_start_date, eff_end_date, is_current)
VALUES (src.user_id, src.email, src.username, src.first_name, src.last_name, src.phone, src.street, src.street_number, src.city, src.zipcode, src.geo_lat, src.geo_long, CURRENT_TIMESTAMP(), '9999-12-31', TRUE);

INSERT INTO ECOMMERCE_DB.CORE.DIM_USERS (user_id, email, username, first_name, last_name, phone, street, street_number, city, zipcode, geo_lat, geo_long, eff_start_date, eff_end_date, is_current)
SELECT src.user_id, src.email, src.username, src.first_name, src.last_name, src.phone, src.street, src.street_number, src.city, src.zipcode, src.geo_lat, src.geo_long, CURRENT_TIMESTAMP(), '9999-12-31', TRUE
FROM ECOMMERCE_DB.STAGING.STG_USERS src
JOIN ECOMMERCE_DB.CORE.DIM_USERS tgt
    ON src.user_id = tgt.user_id
    AND tgt.is_current = FALSE
    AND tgt.eff_end_date = (SELECT MAX(eff_end_date) FROM ECOMMERCE_DB.CORE.DIM_USERS WHERE user_id = src.user_id AND is_current = FALSE)
WHERE NOT EXISTS (
    SELECT 1 FROM ECOMMERCE_DB.CORE.DIM_USERS
    WHERE user_id = src.user_id AND is_current = TRUE
);

-- =============================================
-- FACT TABLE LOAD: FACT_CARTS
-- =============================================
MERGE INTO ECOMMERCE_DB.CORE.FACT_CARTS AS tgt
USING (
    SELECT
        c.cart_id,
        u.user_sk AS user_fk,
        p.product_sk AS product_fk,
        c.cart_date,
        c.quantity
    FROM ECOMMERCE_DB.STAGING.STG_CARTS c
    LEFT JOIN ECOMMERCE_DB.CORE.DIM_USERS u
        ON c.user_id = u.user_id AND u.is_current = TRUE
    LEFT JOIN ECOMMERCE_DB.CORE.DIM_PRODUCTS p
        ON c.product_id = p.product_id AND p.is_current = TRUE
) AS src
ON tgt.cart_id = src.cart_id AND tgt.product_fk = src.product_fk
WHEN NOT MATCHED THEN INSERT (cart_id, user_fk, product_fk, cart_date, quantity)
VALUES (src.cart_id, src.user_fk, src.product_fk, src.cart_date, src.quantity);

select * from ecommerce_db.core.fact_carts;



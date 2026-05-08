USE WAREHOUSE ECOM_TRANSFORM_WH;
USE SCHEMA ECOMMERCE_DB.RAW;


CREATE OR REPLACE TASK TASK_STG_PRODUCTS
WAREHOUSE=ECOM_TRANSFORM_WH
SCHEDULE='60 MINUTE'
WHEN SYSTEM$STREAM_HAS_DATA('ECOMMERCE_DB.RAW.STREAM_RAW_PRODUCTS')
AS
MERGE INTO STAGING.STG_PRODUCTS AS tgt
USING (
    SELECT 
    f.value:id::NUMBER AS product_id,
    f.value:title::VARCHAR AS title,
    f.value:price::FLOAT AS price,
    f.value:category::VARCHAR AS category,
    f.value:description::VARCHAR AS description,
    f.value:image::VARCHAR AS image_url,
    f.value:rating.rate::FLOAT AS rating_rate,
    f.value:rating.count::NUMBER AS rating_count,
    r.loaded_at AS _loaded_at,
    r.filename AS _source_file
    FROM ECOMMERCE_DB.RAW.STREAM_RAW_PRODUCTS r,
    LATERAL FLATTEN(input => r.payload) f
) AS src
ON tgt.product_id = src.product_id
WHEN NOT MATCHED THEN INSERT (product_id, title, price, category, description, image_url, rating_rate, rating_count, _loaded_at, _source_file)
VALUES (src.product_id, src.title, src.price, src.category, src.description, src.image_url, src.rating_rate, src.rating_count, src._loaded_at, src._source_file);



CREATE OR REPLACE TASK TASK_STG_USERS
WAREHOUSE = ECOM_TRANSFORM_WH
SCHEDULE= '60 MINUTE'
WHEN SYSTEM$STREAM_HAS_DATA('ECOMMERCE_DB.RAW.STREAM_RAW_USERS')

AS
MERGE INTO STAGING.STG_USERS AS stg
USING (
    SELECT
    f.value:id::NUMBER AS user_id,
    f.value:email::VARCHAR AS email,
    f.value:username::VARCHAR AS username,
    f.value:password::VARCHAR AS password_hash,
    f.value:name.firstname::VARCHAR AS first_name,
    f.value:name.lastname::VARCHAR AS last_name,
    f.value:phone::VARCHAR AS phone,
    f.value:address.street::VARCHAR AS street,
    f.value:address.number::NUMBER AS street_number,
    f.value:address.city::VARCHAR AS city,
    f.value:address.zipcode::VARCHAR AS zipcode,
    f.value:address.geolocation.lat::VARCHAR AS geo_lat,
    f.value:address.geolocation.long::VARCHAR AS geo_long,
    r.loaded_at AS _loaded_at,
    r.filename AS _source_file
    FROM ECOMMERCE_DB.RAW.stream_raw_users r,
    LATERAL FLATTEN(input => r.payload) f
) AS src
ON stg.user_id = src.user_id
WHEN NOT MATCHED THEN INSERT (user_id, email, username, password_hash, first_name, last_name, phone, street, street_number, city, zipcode, geo_lat, geo_long, _loaded_at, _source_file)
VALUES (src.user_id, src.email, src.username, src.password_hash, src.first_name, src.last_name, src.phone, src.street, src.street_number, src.city, src.zipcode, src.geo_lat, src.geo_long, src._loaded_at, src._source_file);


CREATE OR REPLACE TASK TASK_STG_CARTS
    WAREHOUSE = ECOM_TRANSFORM_WH
    SCHEDULE  = '60 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('RAW.STREAM_RAW_CARTS')

AS
MERGE INTO STAGING.STG_CARTS as stg 
USING(
SELECT 
 f.value:id::NUMBER as cart_id,
 f.value:userId::NUMBER as user_id,
 f.value:date::TIMESTAMP_NTZ as cart_date,
 p.value:productId::NUMBER as product_id,
 p.value:quantity::NUMBER as quantity,
 r.loaded_at AS _loaded_at,
 r.filename AS _source_file
 from ECOMMERCE_DB.raw.stream_raw_carts r,
 LATERAL FLATTEN(input => r.payload) f,
 LATERAL FLATTEN(input => f.value:products)p
 
)as src

ON stg.cart_id = src.cart_id AND stg.product_id = src.product_id
WHEN NOT MATCHED THEN INSERT (cart_id , user_id , cart_date , product_id , quantity , _loaded_at , _source_file)
VALUES(
src.cart_id , src.user_id , src.cart_date , src.product_id , src.quantity , src._loaded_at , src._source_file
);

ALTER TASK IF EXISTS ECOMMERCE_DB.RAW.TASK_FACT_ORDERS SUSPEND;
ALTER TASK ECOMMERCE_DB.RAW.TASK_STG_CARTS SUSPEND;

CREATE OR REPLACE TASK TASK_FACT_ORDERS
WAREHOUSE = ECOM_TRANSFORM_WH
AFTER TASK_STG_CARTS
AS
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






ALTER TASK ECOMMERCE_DB.RAW.TASK_FACT_ORDERS RESUME;
ALTER TASK ECOMMERCE_DB.RAW.TASK_STG_PRODUCTS RESUME;
ALTER TASK ECOMMERCE_DB.RAW.TASK_STG_USERS RESUME;
ALTER TASK ECOMMERCE_DB.RAW.TASK_STG_CARTS RESUME;


SHOW TASKS IN SCHEMA ECOMMERCE_DB.RAW;


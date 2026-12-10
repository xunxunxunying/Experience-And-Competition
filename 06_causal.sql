-- 06_causal.sql 阶段6 建模宽表：订单级特征 + 客户首单/复购聚合
-- 口径：delivered 且有送达时间；延迟=晚于预计送达(整天)；差评=评分<=2
-- 评价口径：一单多条评价取最新一条；商品品类按 product_id 关联并接英文翻译

-- ========== 1) 订单级建模宽表 ==========
WITH ord AS (
    SELECT order_id, customer_id,
           order_purchase_timestamp,
           order_delivered_customer_date,
           order_estimated_delivery_date
    FROM olist.orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
),
     main_item AS (
         SELECT order_id, product_id, seller_id
         FROM (
                  SELECT order_id, product_id, seller_id,
                         ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_item_id) AS rn
                  FROM olist.order_items
              ) t WHERE rn = 1
     ),
     item_agg AS (
         SELECT order_id,
                COUNT(*)          AS item_cnt,
                SUM(price)        AS item_price,
                SUM(freight_value) AS freight
         FROM olist.order_items
         GROUP BY order_id
     ),
     pay_agg AS (
         SELECT order_id,
                MAX(payment_sequential)   AS pay_cnt,
                MAX(payment_installments) AS max_install,
                SUBSTRING_INDEX(GROUP_CONCAT(payment_type ORDER BY payment_value DESC), ',', 1) AS main_pay
         FROM olist.order_payments
         GROUP BY order_id
     ),
     rv_latest AS (
         SELECT order_id, review_score
         FROM (
                  SELECT order_id, review_score,
                         ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY review_creation_date DESC, review_id DESC) AS rn
                  FROM olist.order_reviews
              ) t WHERE rn = 1
     )
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.customer_state,
    COALESCE(t.product_category_name_english, 'unknown') AS category,
    ia.item_cnt,
    ia.item_price,
    ia.freight,
    pa.max_install,
    pa.main_pay,
    r.review_score,
    CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END AS is_bad,
    CASE WHEN DATEDIFF(o.order_delivered_customer_date,
                       o.order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END AS is_late,
    DATEDIFF(o.order_delivered_customer_date,
             o.order_estimated_delivery_date)        AS late_days,
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month
FROM ord o
         JOIN olist.customers c  ON o.customer_id = c.customer_id
         JOIN main_item mi       ON o.order_id = mi.order_id
         JOIN item_agg ia        ON o.order_id = ia.order_id
         LEFT JOIN pay_agg pa    ON o.order_id = pa.order_id
         LEFT JOIN rv_latest r   ON o.order_id = r.order_id
         LEFT JOIN olist.products p ON mi.product_id = p.product_id
         LEFT JOIN olist.category_translation t
                   ON p.product_category_name = t.product_category_name;

-- ========== 2) 客户级：首单延迟 + 是否复购 ==========
WITH ord_rev AS (
    SELECT o.customer_id, c.customer_unique_id, o.order_id,
           o.order_purchase_timestamp,
           CASE WHEN DATEDIFF(o.order_delivered_customer_date,
                              o.order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END AS is_late
    FROM olist.orders o
             JOIN olist.customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
     ranked AS (
         SELECT *,
                ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                    ORDER BY order_purchase_timestamp) AS rn,
                COUNT(*) OVER (PARTITION BY customer_unique_id) AS cust_orders
         FROM ord_rev
     )
SELECT
    customer_unique_id,
    MAX(CASE WHEN rn = 1 THEN is_late END)            AS first_late,
    MAX(CASE WHEN cust_orders >= 2 THEN 1 ELSE 0 END) AS is_repurchase,
    MAX(cust_orders)                                   AS cust_orders
FROM ranked
GROUP BY customer_unique_id;

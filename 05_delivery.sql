-- ============================================================
-- 阶段5 履约时效与差评归因
-- 口径：成交 = delivered；样本 = delivered 且有完整送达时间
-- 差评 = 平均评分 <= 2；延迟 = 送达日期晚于预计送达日期（按整天）
-- ============================================================


-- ---------- 5-1-1 样本口径 ----------
WITH d AS (
    SELECT order_id, order_delivered_customer_date
    FROM orders
    WHERE order_status = 'delivered'
)
SELECT
    COUNT(*)                                                                     AS 成交订单数,
    SUM(CASE WHEN order_delivered_customer_date IS NOT NULL THEN 1 ELSE 0 END)  AS 有送达时间订单数,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END)      AS 缺送达时间数
FROM d;


-- ---------- 5-1-2 总体履约时效 ----------
WITH d AS (
    SELECT order_purchase_timestamp,
           order_delivered_customer_date,
           order_estimated_delivery_date
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
)
SELECT
    COUNT(*)                                                                              AS 样本订单数,
    ROUND(AVG(DATEDIFF(order_delivered_customer_date, order_purchase_timestamp)), 1)     AS 配送时长均值_天,
    ROUND(AVG(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date)), 1) AS 延迟天数均值,
    SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) <= 0 THEN 1 ELSE 0 END) AS 准时订单数,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) <= 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 准时率百分比,
    SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) AS 延迟订单数,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 延迟率百分比,
    ROUND(MAX(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date)), 0) AS 最大延迟天数
FROM d;


-- ---------- 5-2-1 差评/延迟 按州拆解 ----------
WITH rev_agg AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
     item_agg AS (
         SELECT i.order_id,
                SUM(i.price + i.freight_value) AS order_amt,
                MAX(p.product_category_name)   AS cat_pt
         FROM order_items i
                  LEFT JOIN products p ON i.product_id = p.product_id
         GROUP BY i.order_id
     ),
     base AS (
         SELECT
             c.customer_state            AS state,
             i.order_amt,
             r.score,
             o.order_delivered_customer_date,
             o.order_estimated_delivery_date
         FROM orders o
                  JOIN customers c       ON o.customer_id = c.customer_id
                  LEFT JOIN rev_agg r    ON o.order_id = r.order_id
                  LEFT JOIN item_agg i  ON o.order_id = i.order_id
         WHERE o.order_status = 'delivered'
           AND o.order_delivered_customer_date IS NOT NULL
     )
SELECT
    state                                                          AS 州,
    COUNT(*)                                                       AS 订单数,
    ROUND(AVG(score), 2)                                          AS 平均评分,
    ROUND(SUM(CASE WHEN score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 差评率百分比,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 延迟率百分比
FROM base
GROUP BY state
ORDER BY 差评率百分比 DESC;


-- ---------- 5-2-2 差评/延迟 按品类拆解 ----------
WITH rev_agg AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
     item_agg AS (
         SELECT i.order_id,
                SUM(i.price + i.freight_value) AS order_amt,
                MAX(p.product_category_name)   AS cat_pt
         FROM order_items i
                  LEFT JOIN products p ON i.product_id = p.product_id
         GROUP BY i.order_id
     ),
     base AS (
         SELECT
             COALESCE(t.product_category_name_english, 'unknown') AS category,
             i.order_amt,
             r.score,
             o.order_delivered_customer_date,
             o.order_estimated_delivery_date
         FROM orders o
                  JOIN customers c        ON o.customer_id = c.customer_id
                  LEFT JOIN rev_agg r     ON o.order_id = r.order_id
                  LEFT JOIN item_agg i    ON o.order_id = i.order_id
                  LEFT JOIN category_translation t ON i.cat_pt = t.product_category_name
         WHERE o.order_status = 'delivered'
           AND o.order_delivered_customer_date IS NOT NULL
     )
SELECT
    category                                                       AS 品类,
    COUNT(*)                                                       AS 订单数,
    ROUND(AVG(score), 2)                                          AS 平均评分,
    ROUND(SUM(CASE WHEN score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 差评率百分比,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 延迟率百分比
FROM base
GROUP BY category
ORDER BY 差评率百分比 DESC;


-- ---------- 5-2-3 差评/延迟 按支付方式拆解 ----------
WITH rev_agg AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
     pay_rank AS (
         SELECT order_id, payment_type,
                ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY payment_value DESC) AS rn
         FROM order_payments
     ),
     pay_main AS (SELECT order_id, payment_type FROM pay_rank WHERE rn = 1),
     base AS (
         SELECT
             pm.payment_type             AS pay_type,
             r.score,
             o.order_delivered_customer_date,
             o.order_estimated_delivery_date
         FROM orders o
                  JOIN customers c        ON o.customer_id = c.customer_id
                  LEFT JOIN rev_agg r     ON o.order_id = r.order_id
                  LEFT JOIN pay_main pm   ON o.order_id = pm.order_id
         WHERE o.order_status = 'delivered'
           AND o.order_delivered_customer_date IS NOT NULL
     )
SELECT
    pay_type                                                       AS 支付方式,
    COUNT(*)                                                       AS 订单数,
    ROUND(AVG(score), 2)                                          AS 平均评分,
    ROUND(SUM(CASE WHEN score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 差评率百分比,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 延迟率百分比
FROM base
GROUP BY pay_type
ORDER BY 差评率百分比 DESC;


-- ---------- 5-2-4 差评/延迟 按订单金额四分位拆解 ----------
WITH rev_agg AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
     item_agg AS (
         SELECT order_id, SUM(price + freight_value) AS order_amt
         FROM order_items
         GROUP BY order_id
     ),
     base AS (
         SELECT
             i.order_amt,
             r.score,
             o.order_delivered_customer_date,
             o.order_estimated_delivery_date
         FROM orders o
                  JOIN rev_agg r     ON o.order_id = r.order_id
                  LEFT JOIN item_agg i ON o.order_id = i.order_id
         WHERE o.order_status = 'delivered'
           AND o.order_delivered_customer_date IS NOT NULL
     ),
     bucket AS (
         SELECT *, NTILE(4) OVER (ORDER BY order_amt) AS price_bin
         FROM base
     )
SELECT
    CASE price_bin WHEN 1 THEN 'Q1低价' WHEN 2 THEN 'Q2中低'
                   WHEN 3 THEN 'Q3中高' WHEN 4 THEN 'Q4高价' END AS 价格段,
    COUNT(*)                                                       AS 订单数,
    ROUND(AVG(score), 2)                                          AS 平均评分,
    ROUND(SUM(CASE WHEN score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 差评率百分比,
    ROUND(SUM(CASE WHEN DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 1) AS 延迟率百分比
FROM bucket
GROUP BY price_bin
ORDER BY price_bin;

-- 05b_seller.sql 卖家维度：差评率 / 延迟率 / 评分 拆解 + 差评集中度
-- 口径：delivered 且有送达时间；差评=评分<=2；延迟=送达晚于预计送达(整天)；主卖家=order_item_id=1

WITH ord AS (
    SELECT order_id,
           order_status,
           order_delivered_customer_date,
           order_estimated_delivery_date
    FROM olist.orders
    WHERE order_status = 'delivered'
),
     main_item AS (
         SELECT order_id, seller_id
         FROM (
                  SELECT order_id, seller_id,
                         ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_item_id) AS rn
                  FROM olist.order_items
              ) t
         WHERE rn = 1
     ),
     rv AS (
         SELECT order_id, review_score
         FROM olist.order_reviews
     )
-- 卖家级聚合
SELECT
    i.seller_id,
    COUNT(o.order_id)                                                       AS order_cnt,
    SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END)                   AS bad_cnt,
    AVG(CASE WHEN r.review_score <= 2 THEN 1.0 ELSE 0.0 END)               AS bad_rate,
    AVG(r.review_score)                                                     AS avg_score,
    AVG(CASE WHEN DATEDIFF(o.order_delivered_customer_date,
                           o.order_estimated_delivery_date) > 0 THEN 1.0 ELSE 0.0 END) AS late_rate
FROM ord o
         JOIN main_item i ON o.order_id = i.order_id
         LEFT JOIN rv r   ON o.order_id = r.order_id
WHERE o.order_delivered_customer_date IS NOT NULL
GROUP BY i.seller_id;

-- 差评集中度：差评订单向头部卖家集中的程度（CR5 / CR10 / CR20 / CR50）
WITH seller_agg AS (
    SELECT
        i.seller_id,
        COUNT(o.order_id) AS order_cnt,
        SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) AS bad_cnt
    FROM ord o
             JOIN main_item i ON o.order_id = i.order_id
             LEFT JOIN rv r   ON o.order_id = r.order_id
    WHERE o.order_delivered_customer_date IS NOT NULL
    GROUP BY i.seller_id
),
     ranked AS (
         SELECT seller_id, bad_cnt,
                SUM(bad_cnt) OVER () AS total_bad,
                ROW_NUMBER() OVER (ORDER BY bad_cnt DESC) AS rn
         FROM seller_agg
     )
SELECT
    SUM(CASE WHEN rn <= 5  THEN bad_cnt END) / MAX(total_bad) AS cr5_bad,
    SUM(CASE WHEN rn <= 10 THEN bad_cnt END) / MAX(total_bad) AS cr10_bad,
    SUM(CASE WHEN rn <= 20 THEN bad_cnt END) / MAX(total_bad) AS cr20_bad,
    SUM(CASE WHEN rn <= 50 THEN bad_cnt END) / MAX(total_bad) AS cr50_bad
FROM ranked;

-- 05c_distance.sql 配送距离与延迟/差评关联
-- 口径：delivered 且有送达；主卖家=order_item_id=1；距离为买家-卖家邮编坐标 Haversine 直线距离(km)

WITH geo_zip AS (
    SELECT geolocation_zip_code_prefix AS zip,
           AVG(geolocation_lat)  AS lat,
           AVG(geolocation_lng)  AS lng
    FROM olist.geolocation
    GROUP BY geolocation_zip_code_prefix
),
     main_item AS (
         SELECT order_id, seller_id
         FROM (
                  SELECT order_id, seller_id,
                         ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_item_id) AS rn
                  FROM olist.order_items
              ) t WHERE rn = 1
     ),
     ord AS (
         SELECT o.order_id, c.customer_zip_code_prefix AS cust_zip,
                o.order_delivered_customer_date, o.order_estimated_delivery_date
         FROM olist.orders o
                  JOIN olist.customers c ON o.customer_id = c.customer_id
         WHERE o.order_status = 'delivered'
           AND o.order_delivered_customer_date IS NOT NULL
     ),
     dist AS (
         SELECT o.order_id, i.seller_id,
                g_c.lat AS c_lat, g_c.lng AS c_lng,
                g_s.lat AS s_lat, g_s.lng AS s_lng,
                6371 * 2 * ASIN(SQRT(
                        POWER(SIN(RADIANS(g_s.lat - g_c.lat) / 2), 2)
                            + COS(RADIANS(g_c.lat)) * COS(RADIANS(g_s.lat))
                            * POWER(SIN(RADIANS(g_s.lng - g_c.lng) / 2), 2)
                                )) AS distance_km,
                DATEDIFF(o.order_delivered_customer_date,
                         o.order_estimated_delivery_date) AS late_days
         FROM ord o
                  JOIN main_item i ON o.order_id = i.order_id
                  JOIN olist.sellers s ON i.seller_id = s.seller_id
                  LEFT JOIN geo_zip g_c ON o.cust_zip = g_c.zip
                  LEFT JOIN geo_zip g_s ON s.seller_zip_code_prefix = g_s.zip
     ),
     dist_q AS (
         SELECT d.*, r.review_score,
                NTILE(5) OVER (ORDER BY d.distance_km) AS dist_quintile
         FROM dist d
                  LEFT JOIN olist.order_reviews r ON d.order_id = r.order_id
         WHERE d.distance_km IS NOT NULL
     )
SELECT
    dist_quintile,
    COUNT(*)                                          AS order_cnt,
    AVG(distance_km)                                  AS avg_dist_km,
    AVG(CASE WHEN late_days > 0 THEN 1.0 ELSE 0.0 END) AS late_rate,
    AVG(CASE WHEN review_score <= 2 THEN 1.0 ELSE 0.0 END) AS bad_rate,
    AVG(review_score)                                 AS avg_score
FROM dist_q
GROUP BY dist_quintile
ORDER BY dist_quintile;

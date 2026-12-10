-- 10_repurchase_drivers.sql 客户首单特征 + 复购标签
-- 口径：delivered；首单=按下单时间最早一单；is_repurchase=窗口内 F>=2
WITH ord AS (
    SELECT order_id, customer_unique_id, order_purchase_timestamp,
           商品件数, 卖家数, 支付金额, review_score,
           是否准时, 主要支付方式, 最大分期数, 主品类
    FROM order_wide
),
     ranked AS (
         SELECT *,
                ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                    ORDER BY order_purchase_timestamp) AS rn,
                COUNT(*) OVER (PARTITION BY customer_unique_id) AS cust_orders
         FROM ord
     )
SELECT
    customer_unique_id,
    MAX(CASE WHEN rn = 1 THEN 支付金额 END)      AS 首单客单价,
    MAX(CASE WHEN rn = 1 THEN 商品件数 END)      AS 首单件数,
    MAX(CASE WHEN rn = 1 THEN 卖家数 END)       AS 首单卖家数,
    MAX(CASE WHEN rn = 1 THEN review_score END)  AS 首单评分,
    MAX(CASE WHEN rn = 1 THEN 是否准时 END)       AS 首单准时,
    MAX(CASE WHEN rn = 1 THEN 主要支付方式 END)   AS 首单支付方式,
    MAX(CASE WHEN rn = 1 THEN 主品类 END)        AS 首单品类,
    MAX(CASE WHEN cust_orders >= 2 THEN 1 ELSE 0 END) AS is_repurchase
FROM ranked
GROUP BY customer_unique_id;

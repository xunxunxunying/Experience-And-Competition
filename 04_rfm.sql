-- 4-1 客户级 RFM 基础表
-- 口径：仅 delivered；M=实付 payment_value 求和；F=成交订单数；R=截止日-最近购买天数
-- 快照日取全表最大下单时间，保证与 Python 口径一致
SET @snapshot = (SELECT MAX(order_purchase_timestamp) FROM orders);

WITH del AS (
    SELECT order_id, customer_id, order_purchase_timestamp
    FROM orders
    WHERE order_status = 'delivered'
),
     pay AS (
         SELECT order_id, SUM(payment_value) AS pay_value
         FROM order_payments
         GROUP BY order_id
     ),
     base AS (
         SELECT
             cu.customer_unique_id,
             d.order_id,
             d.order_purchase_timestamp,
             COALESCE(p.pay_value, 0) AS pay_value
         FROM del d
                  JOIN customers cu ON d.customer_id = cu.customer_id
                  LEFT JOIN pay p   ON d.order_id = p.order_id
     )
SELECT
    customer_unique_id,
    COUNT(DISTINCT order_id)                              AS F,
    ROUND(SUM(pay_value), 2)                              AS M,
    DATEDIFF(@snapshot, MAX(order_purchase_timestamp))    AS R
FROM base
GROUP BY customer_unique_id;


-- 4-2 RFM 分布校验（对照 Python 结果：客户 93358，R 均值约 286.1，F 均值约 1.03，M 均值约 165.17）
SET @snapshot = (SELECT MAX(order_purchase_timestamp) FROM orders);

WITH del AS (
    SELECT order_id, customer_id, order_purchase_timestamp
    FROM orders
    WHERE order_status = 'delivered'
),
     pay AS (
         SELECT order_id, SUM(payment_value) AS pay_value
         FROM order_payments
         GROUP BY order_id
     ),
     base AS (
         SELECT
             cu.customer_unique_id,
             d.order_id,
             d.order_purchase_timestamp,
             COALESCE(p.pay_value, 0) AS pay_value
         FROM del d
                  JOIN customers cu ON d.customer_id = cu.customer_id
                  LEFT JOIN pay p   ON d.order_id = p.order_id
     ),
     rfm AS (
         SELECT
             customer_unique_id,
             COUNT(DISTINCT order_id)                           AS F,
             ROUND(SUM(pay_value), 2)                           AS M,
             DATEDIFF(@snapshot, MAX(order_purchase_timestamp)) AS R
         FROM base
         GROUP BY customer_unique_id
     )
SELECT
    COUNT(*)              AS 客户数,
    ROUND(AVG(R), 1)      AS R均值,
    ROUND(AVG(F), 2)      AS F均值,
    ROUND(AVG(M), 2)      AS M均值,
    ROUND(AVG(R), 0)       AS R中位近似,
    MAX(F)                 AS F最大,
    ROUND(MAX(M), 2)       AS M最大
FROM rfm;



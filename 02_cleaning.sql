-- 02-1 订单状态分布与占比
SELECT order_status,
       COUNT(*)                AS 订单数,
       ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM orders), 2) AS 占比百分比
FROM orders
GROUP BY order_status
ORDER BY 订单数 DESC;

-- 02-2 非 delivered 订单状态明细
SELECT order_status, COUNT(*) AS 订单数
FROM orders
WHERE order_status <> 'delivered'
GROUP BY order_status
ORDER BY 订单数 DESC;


-- 校验：orders 主键唯一
SELECT COUNT(*) AS 总行数,
       COUNT(DISTINCT order_id) AS 去重订单数
FROM orders;


-- 校验：明细订单总额 vs 支付金额
WITH item_agg AS (
    SELECT order_id,
           SUM(price + freight_value) AS 订单总额
    FROM order_items
    GROUP BY order_id
),
     pay_agg AS (
         SELECT order_id,
                SUM(payment_value) AS 支付金额
         FROM order_payments
         GROUP BY order_id
     )
SELECT i.order_id,
       ROUND(i.订单总额, 2) AS 订单总额,
       ROUND(p.支付金额, 2) AS 支付金额,
       ROUND(i.订单总额 - p.支付金额, 2) AS 差额
FROM item_agg i
         LEFT JOIN pay_agg p ON i.order_id = p.order_id
ORDER BY ABS(i.订单总额 - p.支付金额) DESC
LIMIT 10;



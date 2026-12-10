
-- 01 各表行数核对
SELECT 'customers'          AS 表名, COUNT(*) AS 行数 FROM customers
UNION ALL SELECT 'geolocation',     COUNT(*) FROM geolocation
UNION ALL SELECT 'order_items',    COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments',   COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews',  COUNT(*) FROM order_reviews
UNION ALL SELECT 'orders',          COUNT(*) FROM orders
UNION ALL SELECT 'products',       COUNT(*) FROM products
UNION ALL SELECT 'sellers',        COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;

-- 02 orders 主键是否唯一（总行数 = 去重订单数 即唯一）
SELECT COUNT(*)                 AS 总行数,
       COUNT(DISTINCT order_id) AS 去重订单数
FROM orders;

-- 03 customers 两套客户 ID 对比
SELECT COUNT(*)                              AS 总行数,
       COUNT(DISTINCT customer_id)            AS 订单级ID数,
       COUNT(DISTINCT customer_unique_id)     AS 自然人ID数
FROM customers;

-- 04 订单连客户：未匹配数量（应为 0）
SELECT COUNT(*)                                        AS 订单总数,
       COUNT(c.customer_unique_id)                      AS 已匹配客户数,
       COUNT(*) - COUNT(c.customer_unique_id)           AS 未匹配客户数
FROM orders o
         LEFT JOIN customers c ON o.customer_id = c.customer_id;

-- 05 各子表覆盖的订单数（明细 / 支付 / 评价）
SELECT 'order_items'    AS 子表, COUNT(DISTINCT order_id) AS 覆盖订单数 FROM order_items
UNION ALL
SELECT 'order_payments',        COUNT(DISTINCT order_id) FROM order_payments
UNION ALL
SELECT 'order_reviews',         COUNT(DISTINCT order_id) FROM order_reviews;

-- 06 订单状态分布
SELECT order_status, COUNT(*) AS 订单数
FROM orders
GROUP BY order_status
ORDER BY 订单数 DESC;

-- 07 支付方式分布
SELECT payment_type, COUNT(*) AS 笔数
FROM order_payments
GROUP BY payment_type
ORDER BY 笔数 DESC;

-- 08 评价分数分布
SELECT review_score, COUNT(*) AS 条数
FROM order_reviews
GROUP BY review_score
ORDER BY review_score;

-- 09 抽查前 5 行，检查是否错位 / 乱码
SELECT * FROM orders LIMIT 5;
SELECT * FROM products LIMIT 5;
SELECT * FROM order_reviews LIMIT 5;

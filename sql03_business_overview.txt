-- 3-1 经营大盘总览（成交口径：delivered，GMV 取实付 payment_value）
WITH del AS (
    SELECT order_id, customer_id, order_purchase_timestamp
    FROM orders
    WHERE order_status = 'delivered'
),
     pay AS (
         SELECT order_id,
                SUM(payment_value)        AS pay_value,
                MAX(payment_installments) AS max_install
         FROM order_payments
         GROUP BY order_id
     ),
     item AS (
         SELECT order_id,
                SUM(price + freight_value) AS item_total,
                COUNT(*)                   AS n_items
         FROM order_items
         GROUP BY order_id
     ),
     rev AS (
         SELECT order_id, AVG(review_score) AS score
         FROM order_reviews
         GROUP BY order_id
     )
SELECT
    COUNT(*)                                   AS 成交订单数,
    ROUND(SUM(p.pay_value), 2)                 AS GMV实付,
    ROUND(SUM(p.pay_value) / COUNT(*), 2)      AS 客单价,
    SUM(i.n_items)                             AS 成交件数,
    ROUND(SUM(p.pay_value) / SUM(i.n_items), 2) AS 件单价,
    ROUND(AVG(r.score), 2)                     AS 平均评分
FROM del d
         LEFT JOIN pay  p ON d.order_id = p.order_id
         LEFT JOIN item i ON d.order_id = i.order_id
         LEFT JOIN rev  r ON d.order_id = r.order_id;


-- 3-2 取消缺货率（全量口径，分母为全部订单）
SELECT
    COUNT(*)                                                       AS 全部订单数,
    SUM(order_status IN ('canceled', 'unavailable'))               AS 取消缺货订单数,
    ROUND(SUM(order_status IN ('canceled', 'unavailable')) * 100.0 / COUNT(*), 2) AS 取消缺货率百分比
FROM orders;


-- 3-3 月度趋势：订单量、GMV、客单价 + 环比增长率（LAG 窗口函数）
WITH del AS (
    SELECT order_id, order_purchase_timestamp
    FROM orders
    WHERE order_status = 'delivered'
),
     pay AS (
         SELECT order_id, SUM(payment_value) AS pay_value
         FROM order_payments
         GROUP BY order_id
     ),
     m AS (
         SELECT
             DATE_FORMAT(d.order_purchase_timestamp, '%Y-%m') AS 月份,
             COUNT(*)                                         AS 成交订单数,
             ROUND(SUM(p.pay_value), 2)                       AS GMV,
             ROUND(SUM(p.pay_value) / COUNT(*), 2)            AS 客单价
         FROM del d
                  LEFT JOIN pay p ON d.order_id = p.order_id
         GROUP BY DATE_FORMAT(d.order_purchase_timestamp, '%Y-%m')
     )
SELECT
    月份,
    成交订单数,
    GMV,
    客单价,
    ROUND(成交订单数 / LAG(成交订单数) OVER (ORDER BY 月份) * 100 - 100, 1) AS 订单环比百分比,
    ROUND(GMV / LAG(GMV) OVER (ORDER BY 月份) * 100 - 100, 1)             AS GMV环比百分比
FROM m
ORDER BY 月份;


-- 3-4 支付方式结构：主支付方式 = 订单内金额最大的一笔
WITH pay_rank AS (
    SELECT order_id, payment_type, payment_value, payment_installments,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY payment_value DESC) AS rn
    FROM order_payments
),
     pay_main AS (
         SELECT order_id, payment_type, payment_value, payment_installments
         FROM pay_rank WHERE rn = 1
     ),
     del AS (SELECT order_id FROM orders WHERE order_status = 'delivered')
SELECT
    pm.payment_type                                        AS 支付方式,
    COUNT(*)                                                AS 订单数,
    ROUND(SUM(pm.payment_value), 2)                         AS GMV,
    ROUND(SUM(pm.payment_value) / COUNT(*), 2)              AS 客单价,
    ROUND(AVG(pm.payment_installments), 2)                  AS 平均分期,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1)     AS 订单占比百分比,
    ROUND(SUM(pm.payment_value) * 100.0 / SUM(SUM(pm.payment_value)) OVER (), 1) AS GMV占比百分比
FROM pay_main pm
         JOIN del d ON pm.order_id = d.order_id
GROUP BY pm.payment_type
ORDER BY GMV DESC;


-- 3-5 各州 GMV、客单价、占比、累计集中度与排名
WITH del AS (
    SELECT order_id, customer_id FROM orders WHERE order_status = 'delivered'
),
     pay AS (
         SELECT order_id, SUM(payment_value) AS pay_value
         FROM order_payments GROUP BY order_id
     ),
     r AS (
         SELECT
             c.customer_state                        AS 州,
             COUNT(*)                                AS 订单数,
             ROUND(SUM(p.pay_value), 2)              AS GMV,
             ROUND(SUM(p.pay_value) / COUNT(*), 2)    AS 客单价
         FROM del d
                  JOIN customers c ON d.customer_id = c.customer_id
                  LEFT JOIN pay p  ON d.order_id = p.order_id
         GROUP BY c.customer_state
     )
SELECT
    州, 订单数, GMV, 客单价,
    ROUND(GMV * 100.0 / SUM(GMV) OVER (), 1)                          AS GMV占比百分比,
    ROUND(SUM(GMV) OVER (ORDER BY GMV DESC ROWS UNBOUNDED PRECEDING)
              * 100.0 / SUM(GMV) OVER (), 1)                               AS 累计GMV占比百分比,
    RANK() OVER (ORDER BY GMV DESC)                                    AS GMV排名
FROM r
ORDER BY GMV DESC;


-- 3-6 品类 GMV、占比、累计集中度（商品明细口径，缺失/未翻译归 unknown）
WITH del AS (SELECT order_id FROM orders WHERE order_status = 'delivered'),
     it AS (
         SELECT
             i.order_id,
             i.price + i.freight_value AS amt,
             COALESCE(t.product_category_name_english, 'unknown') AS cat
         FROM order_items i
                  LEFT JOIN products p ON i.product_id = p.product_id
                  LEFT JOIN category_translation t ON p.product_category_name = t.product_category_name
         WHERE i.order_id IN (SELECT order_id FROM del)
     )
SELECT
    cat                                                        AS 品类,
    COUNT(*)                                                   AS 商品件数,
    ROUND(SUM(amt), 2)                                         AS 品类GMV,
    ROUND(SUM(amt) * 100.0 / SUM(SUM(amt)) OVER (), 1)         AS GMV占比百分比,
    ROUND(SUM(SUM(amt)) OVER (ORDER BY SUM(amt) DESC)
              * 100.0 / SUM(SUM(amt)) OVER (), 1)                  AS 累计GMV占比百分比,
    RANK() OVER (ORDER BY SUM(amt) DESC)                       AS GMV排名
FROM it
GROUP BY cat
ORDER BY 品类GMV DESC;


-- 3-7 卖家 GMV、订单数、占比、累计集中度与排名
WITH del AS (SELECT order_id FROM orders WHERE order_status = 'delivered'),
     s AS (
         SELECT
             seller_id,
             COUNT(*)                            AS 商品件数,
             COUNT(DISTINCT order_id)            AS 订单数,
             ROUND(SUM(price + freight_value), 2) AS GMV
         FROM order_items
         WHERE order_id IN (SELECT order_id FROM del)
         GROUP BY seller_id
     )
SELECT
    seller_id                                                AS 卖家ID,
    订单数, 商品件数, GMV,
    ROUND(GMV * 100.0 / SUM(GMV) OVER (), 1)                 AS GMV占比百分比,
    ROUND(SUM(GMV) OVER (ORDER BY GMV DESC ROWS UNBOUNDED PRECEDING)
              * 100.0 / SUM(GMV) OVER (), 1)                    AS 累计GMV占比百分比,
    RANK() OVER (ORDER BY GMV DESC)                          AS GMV排名
FROM s
ORDER BY GMV DESC;



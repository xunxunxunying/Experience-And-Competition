-- 09_funnel.sql 订单转化漏斗与各环节耗时
-- 环节判定以时间戳非空为准；耗时单位：天

-- 1) 各环节订单数与转化率
SELECT
    COUNT(*)                                                              AS 下单订单数,
    SUM(order_approved_at IS NOT NULL)                                    AS 审批通过数,
    SUM(order_delivered_carrier_date IS NOT NULL)                         AS 交承运商数,
    SUM(order_delivered_customer_date IS NOT NULL)                        AS 送达数,
    ROUND(SUM(order_approved_at IS NOT NULL)  / COUNT(*) * 100, 2)      AS 审批通过率_pct,
    ROUND(SUM(order_delivered_carrier_date IS NOT NULL) /
          NULLIF(SUM(order_approved_at IS NOT NULL), 0) * 100, 2)        AS 审批到承运_pct,
    ROUND(SUM(order_delivered_customer_date IS NOT NULL) /
          NULLIF(SUM(order_delivered_carrier_date IS NOT NULL), 0) * 100, 2) AS 承运到送达_pct,
    ROUND(SUM(order_delivered_customer_date IS NOT NULL) / COUNT(*) * 100, 2) AS 累计送达率_pct
FROM olist.orders;

-- 2) 各环节耗时（天）：均值 / 中位 / P75
SELECT
    ROUND(AVG(TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_approved_at)) / 24, 2)  AS 下单到审批_均值天,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, order_approved_at, order_delivered_carrier_date)) / 24, 2) AS 审批到承运_均值天,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, order_delivered_carrier_date, order_delivered_customer_date)) / 24, 2) AS 承运到送达_均值天,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_delivered_customer_date)) / 24, 2) AS 下单到送达_均值天
FROM olist.orders
WHERE order_delivered_customer_date IS NOT NULL;

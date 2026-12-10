-- 11_risk_quant.sql 分群履约风险与情景测算
-- 现状：按分群聚合人数/订单/GMV/准时率/差评率
-- 情景：高价值群延迟订单若转为准时，按平台两组差评率之差估算可挽回差评与涉及 GMV

-- 1) 分群现状
SELECT
    s.分群,
    COUNT(DISTINCT s.customer_unique_id)            AS 人数,
    COUNT(o.order_id)                              AS 订单数,
    ROUND(SUM(o.支付金额), 2)                       AS GMV,
    ROUND(AVG(o.支付金额), 2)                       AS 客单价,
    ROUND(AVG(CASE WHEN o.是否准时 = 1 THEN 1.0 ELSE 0 END) * 100, 2) AS 准时率_pct,
    ROUND(AVG(CASE WHEN o.review_score <= 2 THEN 1.0 ELSE 0 END) * 100, 2) AS 差评率_pct
FROM rfm_segment s
         LEFT JOIN order_wide o ON s.customer_unique_id = o.customer_unique_id
GROUP BY s.分群;

-- 2) 平台两组差评率（情景测算基准）
SELECT
    ROUND(AVG(CASE WHEN review_score <= 2 THEN 1.0 ELSE 0 END) * 100, 2) AS 差评率_pct,
    是否准时
FROM order_wide
WHERE is_delivered = 1 AND review_score IS NOT NULL
GROUP BY 是否准时;

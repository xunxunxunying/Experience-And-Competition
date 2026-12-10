-- 07_review_check.sql 评价口径体检（修正版）：多条平均(AVG) vs 取最新一条
WITH rv_ranked AS (
    SELECT order_id, review_score,
           ROW_NUMBER() OVER (
               PARTITION BY order_id
               ORDER BY review_creation_date DESC, review_id DESC
               ) AS rn,
           COUNT(*) OVER (PARTITION BY order_id) AS cnt
    FROM olist.order_reviews
),
     rv_latest AS (
         SELECT order_id, review_score, cnt FROM rv_ranked WHERE rn = 1
     ),
     rv_avg AS (
         SELECT order_id, AVG(review_score) AS score_avg
         FROM olist.order_reviews
         GROUP BY order_id
     )
SELECT
    COUNT(*)                                                AS 评价订单数,
    SUM(CASE WHEN cnt > 1 THEN 1 ELSE 0 END)              AS 多评价订单数,
    ROUND(AVG(l.review_score), 4)                          AS 平均分_最新一条,
    ROUND(AVG(a.score_avg), 4)                             AS 平均分_多条平均,
    ROUND(SUM(CASE WHEN l.review_score <= 2 THEN 1 ELSE 0 END) * 1.0 / COUNT(*), 4) AS 差评率_最新一条,
    ROUND(SUM(CASE WHEN a.score_avg   <= 2 THEN 1 ELSE 0 END) * 1.0 / COUNT(*), 4)   AS 差评率_多条平均
FROM rv_latest l
         JOIN rv_avg a ON l.order_id = a.order_id;

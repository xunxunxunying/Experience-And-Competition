-- 08_cohort.sql 客户月度 Cohort 留存矩阵
-- 口径：delivered；按 customer_unique_id 聚合；cohort=首单月份；month_num=距首单的自然月数
WITH ord AS (
    SELECT o.order_id, c.customer_unique_id, o.order_purchase_timestamp
    FROM olist.orders o
             JOIN olist.customers c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp IS NOT NULL
),
     mp AS (
         SELECT customer_unique_id,
                order_purchase_timestamp,
                DATE_FORMAT(order_purchase_timestamp, '%Y%m') AS purchase_month,
                MIN(DATE_FORMAT(order_purchase_timestamp, '%Y%m'))
                    OVER (PARTITION BY customer_unique_id) AS cohort_month
         FROM ord
     ),
     calc AS (
         SELECT customer_unique_id,
                cohort_month,
                PERIOD_DIFF(purchase_month, cohort_month) AS month_num
         FROM mp
     ),

     base AS (
         SELECT cohort_month, COUNT(DISTINCT customer_unique_id) AS cohort_size
         FROM calc
         GROUP BY cohort_month
     ),
     ret AS (
         SELECT cohort_month, month_num,
                COUNT(DISTINCT customer_unique_id) AS retained
         FROM calc
         GROUP BY cohort_month, month_num
     )
SELECT b.cohort_month,
       r.month_num,
       b.cohort_size,
       r.retained,
       ROUND(r.retained * 1.0 / b.cohort_size, 4) AS retention_rate
FROM base b
         LEFT JOIN ret r ON b.cohort_month = r.cohort_month
ORDER BY b.cohort_month, r.month_num;

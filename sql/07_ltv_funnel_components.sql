--Analysis and creation of metrics
--LTV = firstAOV + rebillAOV * Rebills per Payer 6m + upsellAOV * CR Sub→Upsell 
--Conv Install → Paywall (%)
WITH installs AS(
  SELECT 
    DISTINCT user_id
    , channel
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'install' 
),
paywall AS (
  SELECT DISTINCT user_id
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'paywall_view'
)
SELECT
  i.channel
  , ROUND(100.0 * COUNT(p.user_id) / COUNT(i.user_id), 1) AS conv_install_to_paywall
FROM installs i
LEFT JOIN paywall p ON i.user_id = p.user_id
GROUP BY i.channel;


-- Conv Paywall → Purchase (%)
WITH installs AS(
  SELECT 
    DISTINCT user_id
    , channel
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'install' 
),
paywall AS (
  SELECT DISTINCT user_id
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'paywall_view'
),
purchases AS(
  SELECT DISTINCT user_id
  FROM `cool-furnace-495912-n0.workshop_sql.orders`
  WHERE event = 'purchase'
)
SELECT
  i.channel,
  ROUND(100.0 * COUNT(pur.user_id) / NULLIF(COUNT(pw.user_id), 0), 1) AS conv_paywall_to_purchase
FROM installs i
LEFT JOIN paywall pw ON i.user_id = pw.user_id
LEFT JOIN purchases pur ON i.user_id = pur.user_id
GROUP BY i.channel;

--Conv Install → Purchase (%)
WITH
installs AS(
  SELECT
    DISTINCT user_id
    , channel
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'install'
),
purchases AS(
  SELECT
    DISTINCT user_id
  FROM `cool-furnace-495912-n0.workshop_sql.orders`
  WHERE event = 'purchase'
)
SELECT
  i.channel,
  ROUND(100.0 * COUNT(pur.user_id) / NULLIF(COUNT(i.user_id), 0), 1) AS conv_install_to_purchase 
FROM installs i
LEFT JOIN purchases pur ON i.user_id = pur.user_id
GROUP BY i.channel;

--Rebills per Payer 6m
WITH
installs AS(
  SELECT
    DISTINCT user_id
    , channel
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'install'
),
  -- дата першої покупки кожного юзера
first_purchase AS(
  SELECT 
    user_id
    , MIN(timestamp) AS first_purchase_ts
  FROM `cool-furnace-495912-n0.workshop_sql.orders`
  WHERE event = 'purchase'
  GROUP BY 1
),
  -- ребіли в межах 6 місяців від першої покупки
rebills_6m AS(
  SELECT 
    t.user_id
    , COUNT(*) AS rebills
  FROM `cool-furnace-495912-n0.workshop_sql.orders` t
  JOIN first_purchase fp ON t.user_id = fp.user_id
  WHERE 
    t.event = 'rebill'
    AND t.timestamp BETWEEN fp.first_purchase_ts
    AND TIMESTAMP(DATETIME_ADD(DATETIME(fp.first_purchase_ts), INTERVAL 6 MONTH))
  GROUP BY t.user_id
)

SELECT
  i.channel
  , ROUND(
    SUM(COALESCE(r.rebills, 0)) / NULLIF(COUNT(fp.user_id), 0), 2
  ) AS rebills_pre_payer_6m
FROM installs i
LEFT JOIN first_purchase fp ON i.user_id = fp.user_id
LEFT JOIN rebills_6m     r ON i.user_id = r.user_id
WHERE fp.user_id IS NOT NULL -- тільки payers
GROUP BY i.channel;









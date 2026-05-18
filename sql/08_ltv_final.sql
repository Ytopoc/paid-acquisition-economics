-- CTE 1: Визначаємо канал та дату інсталу для кожного юзера
WITH user_attribution AS (
  SELECT 
    user_id, 
    channel,
    MIN(timestamp) AS install_ts
  FROM `cool-furnace-495912-n0.workshop_sql.product_events`
  WHERE event_type = 'install'
  GROUP BY 1, 2
),

-- CTE 2: Агрегуємо дані по замовленнях (перша покупка, ребіли, апсейли) з урахуванням вікна 180 днів
order_stats AS (
  SELECT 
    o.user_id,
    -- Сума найпершої транзакції типу 'purchase'
    ANY_VALUE(IF(o.event = 'purchase', o.amount, NULL) HAVING MIN IF(o.event = 'purchase', o.timestamp, NULL)) AS first_payment_amount,
    
    -- Кількість та сума ребілів протягом 180 днів від дати інсталу
    COUNTIF(o.event = 'rebill' AND TIMESTAMP_DIFF(o.timestamp, ua.install_ts, DAY) <= 180) AS rebills_6m,
    SUM(IF(o.event = 'rebill' AND TIMESTAMP_DIFF(o.timestamp, ua.install_ts, DAY) <= 180, o.amount, 0)) AS total_rebill_amount,
    
    -- Кількість та сума апсейлів
    COUNTIF(o.event = 'upsell') AS upsell_count,
    SUM(IF(o.event = 'upsell', o.amount, 0)) AS total_upsell_amount,
    
    -- Статус підписника
    COUNTIF(o.event = 'purchase') > 0 AS is_subscriber
  FROM `cool-furnace-495912-n0.workshop_sql.orders` o
  JOIN user_attribution ua ON o.user_id = ua.user_id 
  GROUP BY 1, ua.install_ts
),

-- CTE 3: Розрахунок виключно компонентів LTV
ltv_components AS (
  SELECT 
      ua.channel,
      -- firstAOV
      AVG(os.first_payment_amount) AS firstAOV,
      -- rebillAOV
      SAFE_DIVIDE(SUM(os.total_rebill_amount), NULLIF(SUM(os.rebills_6m), 0)) AS rebillAOV,
      -- Rebills per Payer 6m
      SAFE_DIVIDE(SUM(os.rebills_6m), COUNT(DISTINCT os.user_id)) AS rebills_per_payer_6m,
      -- upsellAOV
      SAFE_DIVIDE(SUM(os.total_upsell_amount), NULLIF(SUM(os.upsell_count), 0)) AS upsellAOV,
      -- CR Sub -> Upsell
      SAFE_DIVIDE(
        COUNT(DISTINCT IF(os.upsell_count > 0 AND os.is_subscriber, os.user_id, NULL)), 
        COUNT(DISTINCT IF(os.is_subscriber, os.user_id, NULL))
      ) AS cr_sub_upsell
  FROM user_attribution ua
  LEFT JOIN order_stats os ON ua.user_id = os.user_id
  GROUP BY 1
)

-- Фінальний результат
SELECT 
    channel,
    -- Формула: firstAOV + (rebillAOV * Rebills per Payer) + (upsellAOV * CR Upsell)
    ROUND(
      COALESCE(firstAOV, 0) + 
      (COALESCE(rebillAOV, 0) * COALESCE(rebills_per_payer_6m, 0)) + 
      (COALESCE(upsellAOV, 0) * COALESCE(cr_sub_upsell, 0)), 
    2) AS LTV
FROM ltv_components
ORDER BY LTV DESC;
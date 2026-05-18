WITH deduplic AS (
  -- Дедуплікація маркетингових даних
  SELECT
      source,
      campaign_id,
      adset_id,
      ad_id,
      date,
      spend,
      impressions,
      clicks,
      installs,
      registrations,
      timestamp
  FROM `cac-project-496312.cac_dataset.marketing_ads_raw`
  QUALIFY ROW_NUMBER() OVER (
      PARTITION BY ad_id, date
      ORDER BY timestamp DESC
  ) = 1
),

marketing_stats AS (
  -- Агрегація маркетингових метрик та розрахунок CAC по місяцях
  SELECT
    DATE_TRUNC(date, MONTH) AS month,
    source,
    ROUND(SUM(spend), 2) AS total_spend,
    ROUND(SAFE_DIVIDE(SUM(spend) * 1000.00, SUM(impressions)), 2) AS cpm,
    ROUND(SAFE_DIVIDE(SUM(clicks) * 100.00, SUM(impressions)), 2) AS ctr_pct,
    ROUND(SAFE_DIVIDE(SUM(installs) * 100.00, SUM(clicks)), 2) AS cr_click_install_pct,
    ROUND(SAFE_DIVIDE(SUM(registrations) * 100.00, SUM(installs)), 2) AS cr_install_reg_pct,
    ROUND(SAFE_DIVIDE(SUM(spend), SUM(registrations)), 2) AS cac
  FROM deduplic
  GROUP BY 1, 2
)

-- Фінальний результат: маркетингові метрики та CAC по місяцях
SELECT 
  FORMAT_DATE('%Y-%m', month) AS report_month,
  source,
  total_spend,
  cpm,
  ctr_pct,
  cr_click_install_pct,
  cr_install_reg_pct,
  cac
FROM marketing_stats
ORDER BY source ASC;
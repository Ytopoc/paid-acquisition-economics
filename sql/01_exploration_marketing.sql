--Ознайомлення з датасетом
SELECT
DISTINCT source
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;

SELECT
DISTINCT campaign_id
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;

SELECT
DISTINCT adset_id
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;

SELECT
DISTINCT ad_id
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;

-- Нулі
SELECT
  COUNTIF(source IS NULL) AS null_source,
  COUNTIF(campaign_id IS NULL) AS null_campaign,
  COUNTIF(adset_id IS NULL) AS null_adset,
  COUNTIF(ad_id IS NULL) AS null_ad,
  COUNTIF(date IS NULL) AS null_date,
  COUNTIF(spend IS NULL) AS null_spend,
  COUNTIF(impressions IS NULL) AS null_impressions,
  COUNTIF(clicks IS NULL) AS null_clicks,
  COUNTIF(installs IS NULL) AS null_installs,
  COUNTIF(registrations IS NULL) AS null_registrations,
  COUNTIF(timestamp IS NULL) AS null_timestamp
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;


SELECT
  -- Від'ємні значення (гроші або події не можуть бути менше 0)
  COUNTIF(spend < 0 OR impressions < 0 OR clicks < 0 OR installs < 0 OR registrations < 0) AS negative_values_count,
  
  -- Порушення логіки воронки
  COUNTIF(clicks > impressions) AS clicks_gt_impressions,
  COUNTIF(installs > clicks) AS installs_gt_clicks,
  COUNTIF(registrations > installs) AS registrations_gt_installs,
  
  -- Витрати є, а показів немає (свідчить про проблеми з інтеграцією мережі)
  COUNTIF(spend > 0 AND (impressions = 0 OR impressions IS NULL)) AS spend_without_impressions,
  
  -- Кліки є, а показів немає
  COUNTIF(clicks > 0 AND (impressions = 0 OR impressions IS NULL)) AS clicks_without_impressions
FROM `cac-project-496312.cac_dataset.marketing_ads_raw`;



--Dedublication
WITH dedublic AS (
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
      ORDER BY     timestamp DESC
  ) = 1
)
--Dedublication
SELECT
  source
  , date
  , ROUND(SUM(spend), 2)          AS spend_per_day
  , ROUND(SUM(impressions), 2)    AS impressions_per_day
  , ROUND(SUM(clicks), 2)         AS clicks_per_day
  , ROUND(SUM(installs), 2)       AS installs_per_day
  , ROUND(SUM(registrations), 2)  AS registrations_per_day

  -- Прохідні метрики
  , ROUND(SAFE_DIVIDE(SUM(spend) * 1000, SUM(impressions)), 2)        AS cpm
  , ROUND(SAFE_DIVIDE(SUM(clicks), SUM(impressions)) * 100, 2)         AS ctr_pct
  , ROUND(SAFE_DIVIDE(SUM(installs), SUM(clicks)) * 100, 2)            AS cr_click_install_pct
  , ROUND(SAFE_DIVIDE(SUM(registrations), SUM(installs)) * 100, 2)     AS cr_install_reg_pct
  , ROUND(SAFE_DIVIDE(SUM(spend), SUM(registrations)), 2)              AS cac
FROM dedublic
GROUP BY 1, 2
ORDER BY 2, 1
LIMIT 30;
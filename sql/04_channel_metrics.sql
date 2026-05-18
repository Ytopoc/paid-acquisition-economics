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
SELECT
  source
  , ROUND(SUM(spend), 2) total_spend
  , ROUND(SAFE_DIVIDE(SUM(spend) * 1000.00, SUM(impressions)), 2) cpm
  , ROUND(SAFE_DIVIDE(SUM(clicks) * 100.00, SUM(impressions)), 2) ctr_pct
  , ROUND(SAFE_DIVIDE(SUM(installs) * 100.00, SUM(clicks)), 2) cr_click_install_pct
  , ROUND(SAFE_DIVIDE(SUM(registrations) * 100.00, SUM(installs)), 2) cr_install_reg_pct
  , ROUND(SAFE_DIVIDE(SUM(spend), SUM(registrations)), 2) cac
FROM dedublic
GROUP BY 1
ORDER BY 1;
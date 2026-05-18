--Exploration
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

--Dedublication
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
) = 1;


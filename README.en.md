Read in: [Українська](README.md) | **[English](README.en.md)**

# Paid Acquisition Economics

**Unit economics of paid traffic** for three ad channels - **TikTok / META / Google**: CAC, actual LTV, LTV/CAC, funnel decomposition and stability over time.

All SQL scripts are written for **Google BigQuery**.

## Project structure

```
paid-acquisition-economics/
├── README.md                              # Ukrainian version
├── README.en.md                           # ← you are here (EN)
├── data/
│   └── marketing_ads_raw.csv              # raw marketing data (~945 KB)
└── sql/
    │ # ── CAC pipeline (marketing_ads_raw) ──
    ├── 01_exploration_marketing.sql       # data quality of the marketing dataset
    ├── 02_deduplication.sql               # dedup of cumulative snapshots
    ├── 03_daily_metrics.sql               # daily metrics per (source, date)
    ├── 04_channel_metrics.sql             # per-channel metrics + CAC
    ├── 05_cac_by_month.sql                # CAC over months
    │ # ── LTV pipeline (product_events + orders) ──
    ├── 06_exploration_product.sql         # data quality of the product dataset
    ├── 07_ltv_funnel_components.sql       # funnel components for LTV
    └── 08_ltv_final.sql                   # final LTV per channel
```

## Data

The project consumes two groups of BigQuery datasets.

### Marketing data (shipped with the repo)

| Dataset | What it is |
|---|---|
| `cac-project-496312.cac_dataset.marketing_ads_raw` | Raw data from TikTok / META / Google ad accounts: spend, impressions, clicks, installs, registrations. Values are **cumulative** - 3-6 snapshots per `(ad_id, date)`, so deduplication is required before any aggregation. |

A CSV copy lives in [data/marketing_ads_raw.csv](data/marketing_ads_raw.csv) - you can either load it into your own BigQuery or work with it locally via pandas (see the "How to reproduce" section below).

### Product data (LTV pipeline, NOT shipped with the repo)

| Dataset | What it is |
|---|---|
| `cool-furnace-495912-n0.workshop_sql.product_events` | Product events (`install`, `paywall_view`, `match`, `message_sent`, etc.) attributed to acquisition channel. Used for funnel conversions and channel attribution. |
| `cool-furnace-495912-n0.workshop_sql.orders` | Monetization transactions: `purchase`, `rebill`, `upsell` with amounts. Backbone of the actual LTV calculation. |

The LTV pipeline (scripts 06-08) reads from a **shared course-internal dataset** which is not part of this repo. If you want to run it yourself, recreate equivalent tables using the schema described in "How to reproduce" below.

## SQL pipeline

### CAC pipeline - dataset `marketing_ads_raw`

| # | Script | What it does |
|---|---|---|
| 01 | [sql/01_exploration_marketing.sql](sql/01_exploration_marketing.sql) | Data quality - nulls, negative values, funnel logic violations (`clicks > impressions`, `installs > clicks`, etc.). |
| 02 | [sql/02_deduplication.sql](sql/02_deduplication.sql) | Dedup via `QUALIFY ROW_NUMBER() OVER (PARTITION BY ad_id, date ORDER BY timestamp DESC) = 1` - keeps the last snapshot per day. |
| 03 | [sql/03_daily_metrics.sql](sql/03_daily_metrics.sql) | Daily metrics on deduplicated data: spend, impressions, clicks, installs, registrations + derived (CPM, CTR, CR, CAC). |
| 04 | [sql/04_channel_metrics.sql](sql/04_channel_metrics.sql) | Channel aggregation over the whole period - the final reporting table. |
| 05 | [sql/05_cac_by_month.sql](sql/05_cac_by_month.sql) | CAC by month to validate channel stability over time. |

### LTV pipeline - datasets `product_events` + `orders`

| # | Script | What it does |
|---|---|---|
| 06 | [sql/06_exploration_product.sql](sql/06_exploration_product.sql) | EDA of the product dataset: schemas, volumes, null-check, duplicates, `amount` distribution, AOV per event type (purchase / rebill / upsell). |
| 07 | [sql/07_ltv_funnel_components.sql](sql/07_ltv_funnel_components.sql) | Per-channel funnel conversions: Install → Paywall, Paywall → Purchase, Install → Purchase, Rebills per Payer (6m). |
| 08 | [sql/08_ltv_final.sql](sql/08_ltv_final.sql) | Final LTV: `firstAOV + rebillAOV × Rebills/Payer + upsellAOV × CR(Sub→Upsell)` on a 180-day window. |

## Key findings

### 1. Data quality

Marketing dataset ([01_exploration_marketing.sql](sql/01_exploration_marketing.sql)) - **100% completeness** and no logical anomalies. Fully validated.

Product dataset ([06_exploration_product.sql](sql/06_exploration_product.sql)) - a small gap is present: `total_events (61,595) != unique_events (61,553)`. This is expected: for some users a `match` or `message_sent` is immediately followed by a `paywall_view` at the same timestamp.

### 2. Deduplication

| Metric | Value |
|---|---:|
| Unique `(ad_id, date)` combinations | 1,950 |
| Duplicate rows removed | 6,864 |
| Max duplicates per single pair | 6 |

**Result:** 8,814 → 1,950 rows.

### 3. Channel metrics (final table)

| source | total_spend | cpm | ctr_pct | cr_click_install_pct | cr_install_reg_pct | cac | ltv (actual) | ltv/cac |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| google | 1,519,991.83 | 40.00 | 0.80 | 36.94 | 95.94 | **14.12** | 92.30 | **6.54** |
| meta   | 4,992,140.64 | 14.00 | 1.20 | 39.99 | 93.98 |  **3.10** | 77.28 | **24.93** |
| tiktok | 1,441,769.34 | 22.00 | 1.50 | 30.96 | 87.96 |  **5.39** | 69.73 | **12.94** |

### 4. Funnel - where are the biggest losses?

| Stage | Average conversion | Average drop |
|---|---:|---:|
| `impressions → clicks` | **1.17%** | **98.8%** |
| `clicks → installs` | 35.96% | 64% |
| `installs → registrations` | 92.62% | 7% |

**Biggest absolute drop is at CTR.** Out of 460M impressions only 5.5M clicks - 98.8% of people scrolled past.

### 5. LTV / CAC - two scenarios

**Scenario A - actual LTV (computed from `product_events` + `orders`, see [07](sql/07_ltv_funnel_components.sql) and [08](sql/08_ltv_final.sql)):**

| source | cac | ltv | ltv/cac |
|---|---:|---:|---:|
| google | 14.12 | 92.30 | **6.54** |
| meta   |  3.10 | 77.28 | **24.93** |
| tiktok |  5.39 | 69.73 | **12.94** |

The business gets between $6.5 and $25 for every $1 spent - all channels pay back massively.

**Scenario B - LTV benchmark (fixed values: TikTok = $8.50, META = $6.20, Google = $12.40):**

| source | cac | ltv | ltv/cac |
|---|---:|---:|---:|
| google | 14.12 | 12.40 | 0.88 |
| meta   |  3.10 |  6.20 | **2.00** |
| tiktok |  5.39 |  8.50 | 1.58 |

In this scenario META is still the most profitable (LTV/CAC = 2.00), while Google is loss-making: $0.88 returned for every $1 spent.

### 6. CAC over time

CAC is remarkably stable: the spread is **below $0.25 across 7 months**.

| month | google | meta | tiktok |
|---|---:|---:|---:|
| 2024-01 | 14.32 | 3.11 | 5.43 |
| 2024-04 | 14.12 | 3.10 | 5.39 |
| 2024-07 | 14.10 | 3.10 | 5.38 |

Channels operate in steady state - no seasonal anomalies or creative fatigue. Budget reallocation can be decided **now**.

## Answers to the business questions

1. **Which channel has the lowest CAC?**
   **META - $3.10.** 1.7× cheaper than TikTok ($5.39) and 4.5× cheaper than Google ($14.12).

2. **Where are the biggest losses in the funnel?**
   At CTR (`impressions → clicks`) - 98.8% of viewers do not click. Second weakest is `click → install` (64% loss), especially on TikTok.

3. **META spends ~3.3× more - is it justified?**
   **By CAC - yes.** META delivers 1.6M registrations for ~$5M (CAC $3.10), while TikTok and Google combined produce only ~375K registrations for ~$3M (CAC $5.39 and $14.12). Cutting META's spend would significantly hurt total registrations.

4. **LTV/CAC** - META is the most profitable in both scenarios (actual - 24.93, benchmark - 2.00). Under the benchmark Google is loss-making (0.88), but with actual LTV even Google pays back 6.5×.

5. **CAC by month** - stable across all three channels, spread under $0.25.

## How to reproduce

### CAC pipeline (scripts 01-05)

Uses [data/marketing_ads_raw.csv](data/marketing_ads_raw.csv) - two options.

**Option A - BigQuery:**

```bash
bq mk --dataset your-project:cac_dataset

bq load \
  --source_format=CSV \
  --skip_leading_rows=1 \
  your-project:cac_dataset.marketing_ads_raw \
  data/marketing_ads_raw.csv \
  source:STRING,campaign_id:STRING,adset_id:STRING,ad_id:STRING,date:DATE,spend:NUMERIC,impressions:INT64,clicks:INT64,installs:INT64,registrations:INT64,timestamp:TIMESTAMP
```

Then in every `sql/*.sql` replace `cac-project-496312.cac_dataset` with your own `your-project.cac_dataset` and run scripts `01_..05_` in order.

**Option B - local pandas:**

```python
import pandas as pd
df = pd.read_csv("data/marketing_ads_raw.csv", parse_dates=["date", "timestamp"])

# dedup (equivalent of 02_deduplication.sql)
df["rn"] = df.sort_values("timestamp").groupby(["ad_id", "date"]).cumcount(ascending=False)
dedup = df[df["rn"] == 0].drop(columns="rn")
```

### LTV pipeline (scripts 06-08)

Reads from two tables that are NOT shipped with the repo. If you have your own data with the same shape - create the tables in BigQuery using the schema below, then in `06_..08_` replace `cool-furnace-495912-n0.workshop_sql` with your dataset.

**`product_events` schema** - product events attributed to acquisition channel:

| Column | Type | Description |
|---|---|---|
| `user_id` | STRING / INT64 | Unique user ID |
| `event_type` | STRING | Event type: `install`, `paywall_view`, `match`, `message_sent`, etc. |
| `channel` | STRING | Acquisition channel: `google` / `meta` / `tiktok` |
| `timestamp` | TIMESTAMP | Event time |

**`orders` schema** - monetization transactions:

| Column | Type | Description |
|---|---|---|
| `user_id` | STRING / INT64 | Unique user ID (FK to `product_events.user_id`) |
| `event` | STRING | Transaction type: `purchase` (first payment), `rebill` (subscription renewal), `upsell` (add-on) |
| `amount` | NUMERIC | Transaction amount in USD |
| `timestamp` | TIMESTAMP | Transaction time |

**LTV formula (from 08_ltv_final.sql):**

```
LTV = firstAOV
    + rebillAOV  × (Rebills per Payer 6m)
    + upsellAOV  × CR(Sub → Upsell)
```

Components are computed in [07_ltv_funnel_components.sql](sql/07_ltv_funnel_components.sql) and combined in [08_ltv_final.sql](sql/08_ltv_final.sql) on a 180-day window from the first purchase.

Read in: **[Українська](README.md)** | [English](README.en.md)

# Paid Acquisition Economics

**Юніт-економіка платного трафіку** для трьох рекламних каналів - **TikTok / META / Google**: CAC, фактичний LTV, LTV/CAC, аналіз воронки і динаміка ефективності в часі.

Усі SQL-скрипти написані під синтаксис **Google BigQuery**.

## Структура проєкту

```
paid-acquisition-economics/
├── README.md                              # ← ви тут (UA)
├── README.en.md                           # English version
├── data/
│   └── marketing_ads_raw.csv              # сирі маркетингові дані (~945 KB)
└── sql/
    │ # ── CAC pipeline (marketing_ads_raw) ──
    ├── 01_exploration_marketing.sql       # перевірка якості маркетингових даних
    ├── 02_deduplication.sql               # дедуплікація кумулятивних snapshot-ів
    ├── 03_daily_metrics.sql               # денні метрики по (source, date)
    ├── 04_channel_metrics.sql             # метрики каналу за весь період + CAC
    ├── 05_cac_by_month.sql                # CAC у розрізі по місяцях
    │ # ── LTV pipeline (product_events + orders) ──
    ├── 06_exploration_product.sql         # перевірка якості продуктових даних
    ├── 07_ltv_funnel_components.sql       # воронкові компоненти для LTV
    └── 08_ltv_final.sql                   # фінальний LTV по каналу
```

## Дані

Проєкт працює з двома групами BigQuery-датасетів.

### Маркетингові дані (входять у репо)

| Датасет | Що це |
|---|---|
| `cac-project-496312.cac_dataset.marketing_ads_raw` | Сирі дані з рекламних кабінетів TikTok / META / Google: spend, impressions, clicks, installs, registrations. Дані **кумулятивні** - 3-6 snapshot-ів на пару `(ad_id, date)`, тому потребують дедуплікації перед агрегаціями. |

CSV-копія лежить у [data/marketing_ads_raw.csv](data/marketing_ads_raw.csv) - можна або завантажити в свій BigQuery, або працювати з нею локально через pandas (див. розділ "Як відтворити" нижче).

### Продуктові дані (LTV pipeline, не входять у репо)

| Датасет | Що це |
|---|---|
| `cool-furnace-495912-n0.workshop_sql.product_events` | Продуктові події (`install`, `paywall_view`, `match`, `message_sent` тощо) з прив'язкою до каналу залучення. Потрібні для воронкових конверсій і атрибуції. |
| `cool-furnace-495912-n0.workshop_sql.orders` | Монетизаційні транзакції: `purchase`, `rebill`, `upsell` із сумами. Основа для розрахунку фактичного LTV. |

LTV-pipeline (скрипти 06-08) працює зі **спільним воркшоп-датасетом**, доступним учасникам курсу - він не входить у це репо. Якщо запускаєш самостійно, створи у себе еквівалентні таблиці за схемою, яка описана в розділі "Як відтворити" нижче.

## SQL-пайплайн

### CAC pipeline - датасет `marketing_ads_raw`

| # | Скрипт | Що робить |
|---|---|---|
| 01 | [sql/01_exploration_marketing.sql](sql/01_exploration_marketing.sql) | Перевірка повноти даних: null-и, від'ємні значення, порушення логіки воронки (`clicks > impressions`, `installs > clicks` тощо). |
| 02 | [sql/02_deduplication.sql](sql/02_deduplication.sql) | Дедуп через `QUALIFY ROW_NUMBER() OVER (PARTITION BY ad_id, date ORDER BY timestamp DESC) = 1` - бере останній snapshot за день. |
| 03 | [sql/03_daily_metrics.sql](sql/03_daily_metrics.sql) | Денні метрики на дедуплікованих даних: spend, impressions, clicks, installs, registrations + похідні (CPM, CTR, CR, CAC). |
| 04 | [sql/04_channel_metrics.sql](sql/04_channel_metrics.sql) | Агрегація по каналу за весь період - фінальна таблиця для звіту. |
| 05 | [sql/05_cac_by_month.sql](sql/05_cac_by_month.sql) | CAC по місяцях для перевірки стабільності каналів у часі. |

### LTV pipeline - датасети `product_events` + `orders`

| # | Скрипт | Що робить |
|---|---|---|
| 06 | [sql/06_exploration_product.sql](sql/06_exploration_product.sql) | EDA продуктового датасету: схеми, обсяги, null-check, дублікати, розподіл `amount`, AOV по типах подій (purchase / rebill / upsell). |
| 07 | [sql/07_ltv_funnel_components.sql](sql/07_ltv_funnel_components.sql) | Воронкові конверсії по каналу: Install → Paywall, Paywall → Purchase, Install → Purchase, Rebills per Payer (6m). |
| 08 | [sql/08_ltv_final.sql](sql/08_ltv_final.sql) | Фінальний LTV: `firstAOV + rebillAOV × Rebills/Payer + upsellAOV × CR(Sub→Upsell)` на 180-денному вікні. |

## Ключові висновки

### 1. Якість даних

Маркетинговий датасет ([01_exploration_marketing.sql](sql/01_exploration_marketing.sql)) - **100% повнота** і відсутність будь-яких логічних аномалій. Дані повністю валідовані.

Продуктовий датасет ([06_exploration_product.sql](sql/06_exploration_product.sql)) - виявлено невеликий розрив `total_events (61 595) ≠ unique_events (61 553)`. Це нормально: у частини користувачів після `match` або `message_sent` одразу йде `paywall_view` з тим самим timestamp.

### 2. Дедублікація

| Метрика | Значення |
|---|---:|
| Унікальних комбінацій `(ad_id, date)` | 1 950 |
| Дублікатів видалено | 6 864 |
| Макс. дублів на одну пару | 6 |

**Результат:** 8 814 → 1 950 рядків.

### 3. Метрики по каналу (фінальна таблиця)

| source | total_spend | cpm | ctr_pct | cr_click_install_pct | cr_install_reg_pct | cac | ltv (фактичний) | ltv/cac |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| google | 1,519,991.83 | 40.00 | 0.80 | 36.94 | 95.94 | **14.12** | 92.30 | **6.54** |
| meta   | 4,992,140.64 | 14.00 | 1.20 | 39.99 | 93.98 |  **3.10** | 77.28 | **24.93** |
| tiktok | 1,441,769.34 | 22.00 | 1.50 | 30.96 | 87.96 |  **5.39** | 69.73 | **12.94** |

### 4. Воронка - де найбільші втрати?

| Етап | Середня конверсія | Середня втрата |
|---|---:|---:|
| `impressions → clicks` | **1.17%** | **98.8%** |
| `clicks → installs` | 35.96% | 64% |
| `installs → registrations` | 92.62% | 7% |

**Найбільший абсолютний дроп - на CTR.** З 460M показів тільки 5.5M кліків - 98.8% людей просто пройшли повз.

### 5. LTV / CAC - два сценарії

**Сценарій А - фактичний LTV (порахований з `product_events` + `orders`, скрипти [07](sql/07_ltv_funnel_components.sql) і [08](sql/08_ltv_final.sql)):**

| source | cac | ltv | ltv/cac |
|---|---:|---:|---:|
| google | 14.12 | 92.30 | **6.54** |
| meta   |  3.10 | 77.28 | **24.93** |
| tiktok |  5.39 | 69.73 | **12.94** |

Бізнес отримує від $6.5 до $25 на кожен витрачений долар - усі канали потужно окуповуються.

**Сценарій Б - LTV-бенчмарк (фіксовані значення TikTok = $8.50, META = $6.20, Google = $12.40):**

| source | cac | ltv | ltv/cac |
|---|---:|---:|---:|
| google | 14.12 | 12.40 | 0.88 |
| meta   |  3.10 |  6.20 | **2.00** |
| tiktok |  5.39 |  8.50 | 1.58 |

У цьому сценарії META залишається найприбутковішою (LTV/CAC = 2.00), а Google - збитковий: повертаємо $0.88 на кожен $1.

### 6. CAC у часі

CAC надзвичайно стабільний: амплітуда коливань **менше $0.25 за 7 місяців**.

| month | google | meta | tiktok |
|---|---:|---:|---:|
| 2024-01 | 14.32 | 3.11 | 5.43 |
| 2024-04 | 14.12 | 3.10 | 5.39 |
| 2024-07 | 14.10 | 3.10 | 5.38 |

Канали працюють у steady state - немає сезонних аномалій чи "вигорання" креативів. Рішення про перерозподіл бюджету можна приймати **зараз**.

## Відповіді на ключові бізнес-питання

1. **Який канал має найнижчий CAC?**
   **META - $3.10.** У 1.7× дешевше за TikTok ($5.39) і в 4.5× дешевше за Google ($14.12).

2. **Де найбільші втрати у воронці?**
   На CTR (`impressions → clicks`) - 98.8% людей не клікають. Друга слабка ланка - `click → install` (втрата 64%), особливо для TikTok.

3. **META витрачає в ~3.3× більше - чи виправдано?**
   **По CAC - так.** META дає 1.6M реєстрацій за ~$5M (CAC $3.10), тоді як TikTok і Google разом - лише ~375K реєстрацій за ~$3M (CAC $5.39 і $14.12). Якщо урізати META, реєстрацій буде помітно менше.

4. **LTV/CAC** - META найприбутковіша в обох сценаріях (фактичний - 24.93, бенчмарк - 2.00). За бенчмарком Google збитковий (0.88), але за фактичним LTV навіть він окуповується більш ніж у 6×.

5. **CAC по місяцях** - стабільний у всіх трьох каналів, амплітуда менше $0.25.

## Як відтворити

### CAC pipeline (скрипти 01-05)

Працює з [data/marketing_ads_raw.csv](data/marketing_ads_raw.csv) - можна обрати один із двох шляхів.

**Варіант A - BigQuery:**

```bash
bq mk --dataset your-project:cac_dataset

bq load \
  --source_format=CSV \
  --skip_leading_rows=1 \
  your-project:cac_dataset.marketing_ads_raw \
  data/marketing_ads_raw.csv \
  source:STRING,campaign_id:STRING,adset_id:STRING,ad_id:STRING,date:DATE,spend:NUMERIC,impressions:INT64,clicks:INT64,installs:INT64,registrations:INT64,timestamp:TIMESTAMP
```

Потім у всіх `sql/*.sql` замінити `cac-project-496312.cac_dataset` на свій `your-project.cac_dataset` і виконати скрипти `01_..05_` по порядку.

**Варіант B - локально через pandas:**

```python
import pandas as pd
df = pd.read_csv("data/marketing_ads_raw.csv", parse_dates=["date", "timestamp"])

# дедуп (аналог 02_deduplication.sql)
df["rn"] = df.sort_values("timestamp").groupby(["ad_id", "date"]).cumcount(ascending=False)
dedup = df[df["rn"] == 0].drop(columns="rn")
```

### LTV pipeline (скрипти 06-08)

Працює з двома таблицями, яких немає в репо. Якщо у тебе є власні дані з тим самим змістом - створи таблиці за схемою нижче, склади їх у BigQuery, і потім у скриптах `06_..08_` заміни шлях `cool-furnace-495912-n0.workshop_sql` на свій dataset.

**Схема `product_events`** - продуктові події з прив'язкою до каналу залучення:

| Колонка | Тип | Опис |
|---|---|---|
| `user_id` | STRING / INT64 | Унікальний ID користувача |
| `event_type` | STRING | Тип події: `install`, `paywall_view`, `match`, `message_sent` тощо |
| `channel` | STRING | Канал залучення: `google` / `meta` / `tiktok` |
| `timestamp` | TIMESTAMP | Час події |

**Схема `orders`** - монетизаційні транзакції:

| Колонка | Тип | Опис |
|---|---|---|
| `user_id` | STRING / INT64 | Унікальний ID користувача (FK до `product_events.user_id`) |
| `event` | STRING | Тип транзакції: `purchase` (перша оплата), `rebill` (продовження підписки), `upsell` (доплата) |
| `amount` | NUMERIC | Сума транзакції в USD |
| `timestamp` | TIMESTAMP | Час транзакції |

**Формула LTV (із 08_ltv_final.sql):**

```
LTV = firstAOV
    + rebillAOV  × (Rebills per Payer 6m)
    + upsellAOV  × CR(Sub → Upsell)
```

де компоненти рахуються у [07_ltv_funnel_components.sql](sql/07_ltv_funnel_components.sql) і об'єднуються в [08_ltv_final.sql](sql/08_ltv_final.sql) на 180-денному вікні від першої покупки.

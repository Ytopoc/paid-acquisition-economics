--Exploration
--product_events — події воронки (install, registration, paywall_view...):
SELECT * FROM `cool-furnace-495912-n0.workshop_sql.product_events` LIMIT 10;

--orders — монетизаційні події (purchase, rebill, upsell):
SELECT * FROM `cool-furnace-495912-n0.workshop_sql.orders` LIMIT 10;

--Розмір таблиць:
SELECT COUNT(*) AS rows_total, COUNT(DISTINCT user_id) AS uniq_users
FROM `cool-furnace-495912-n0.workshop_sql.product_events`;

SELECT COUNT(*) AS rows_total, COUNT(DISTINCT user_id) AS uniq_users
FROM `cool-furnace-495912-n0.workshop_sql.orders`;

--Схема:
SELECT column_name, data_type, is_nullable
FROM `cool-furnace-495912-n0.workshop_sql`.INFORMATION_SCHEMA.COLUMNS
WHERE table_name IN ('product_events', 'orders')
ORDER BY table_name, ordinal_position;

--Перевіряємо: чи збігаються значення з документацією, чи нема NULL, '', опечаток
-- Всі event_type + скільки кожного
SELECT
  event_type,
  COUNT(*) AS cnt
FROM `cool-furnace-495912-n0.workshop_sql.product_events`
GROUP BY 1
ORDER BY 2 DESC;

-- Всі event в orders
SELECT
  event,
  COUNT(*) AS cnt
FROM `cool-furnace-495912-n0.workshop_sql.orders`
GROUP BY 1
ORDER BY 2 DESC;

-- Канали
SELECT DISTINCT channel
FROM `cool-furnace-495912-n0.workshop_sql.product_events`;

-- Крос: channel + event_type — скільки подій у кожній комбінації
SELECT
  channel,
  event_type,
  COUNT(*) AS cnt
FROM `cool-furnace-495912-n0.workshop_sql.product_events`
GROUP BY 1, 2
ORDER BY 1, 3 DESC;


-- Null-check: product_events
SELECT
  COUNTIF(user_id    IS NULL) AS null_user_id,
  COUNTIF(event_type IS NULL) AS null_event,
  COUNTIF(channel    IS NULL) AS null_channel,
  COUNTIF(timestamp  IS NULL) AS null_ts
FROM `cool-furnace-495912-n0.workshop_sql.product_events`;

-- Null-check: orders
SELECT
  COUNTIF(user_id   IS NULL) AS null_user_id,
  COUNTIF(event     IS NULL) AS null_event,
  COUNTIF(amount    IS NULL) AS null_amount,
  COUNTIF(amount <= 0)       AS zero_or_neg_amount
FROM `cool-furnace-495912-n0.workshop_sql.orders`;

-- Дублікати в product_events — чи є?
SELECT
  user_id, event_type, timestamp,
  COUNT(*) AS cnt
FROM `cool-furnace-495912-n0.workshop_sql.product_events`
GROUP BY 1, 2, 3
HAVING cnt > 1
LIMIT 20;

-- Швидка перевірка total vs uniq подій
SELECT
  COUNT(*) AS total,
  COUNT(DISTINCT CONCAT(user_id, '_', CAST(timestamp AS string))) AS uniq_events
FROM `cool-furnace-495912-n0.workshop_sql.product_events`;

/*
total = 61595
uniq_events = 61553
total =! uniq_events
З'ясуємо чого
*/

SELECT pe.*
FROM `cool-furnace-495912-n0.workshop_sql.product_events` pe
JOIN (
    SELECT
        user_id,
        timestamp
    FROM `cool-furnace-495912-n0.workshop_sql.product_events`
    GROUP BY user_id, timestamp
    HAVING COUNT(*) > 1
) dup
ON pe.user_id = dup.user_id
AND pe.timestamp = dup.timestamp
ORDER BY pe.user_id, pe.timestamp;

/*
Дослідивши усі евенти які траплялися для одного юзера в одному часі, я можу зробити виснвок що це нормальна ситуація. Є кейси де у юзера після евенту "match" abo "message_sent" одразу відбувався евент "paywall_view". 
Саме тому total =! uniq_events.
*/

-- Min / max дата + скільки днів
SELECT
    MIN(timestamp) AS earliest
    , MAX(timestamp) AS latest
    , DATE_DIFF(MAX(timestamp), MIN(timestamp), DAY) AS days_span
FROM `cool-furnace-495912-n0.workshop_sql.product_events`;


-- Обсяг подій по днях — шукаємо gaps і аномалії
SELECT
    DATE(timestamp) AS dt
  , COUNT(*) AS events
  , COUNT(DISTINCT user_id) AS users
FROM `cool-furnace-495912-n0.workshop_sql.product_events`
GROUP BY 1
ORDER BY 1;


-- Те саме для orders
SELECT
    DATE(timestamp) AS dt
  , COUNT(*) AS transactions
  , SUM(amount)     AS revenue
FROM `cool-furnace-495912-n0.workshop_sql.orders`
GROUP BY 1
ORDER BY 1;



-- Базова статистика по amount
SELECT
  MIN(amount)    AS min_val,
  MAX(amount)    AS max_val,
  AVG(amount)    AS avg_val,
  APPROX_QUANTILES(amount, 100)[OFFSET(50)] AS median
FROM `cool-furnace-495912-n0.workshop_sql.orders`
WHERE amount IS NOT NULL;

-- Аномальні значення
SELECT
    COUNTIF(amount = 0) AS zeros
   , COUNTIF(amount < 0) AS neg_values
   , COUNTIF(amount > 999) AS outliers
FROM `cool-furnace-495912-n0.workshop_sql.orders`;


-- AOV по типах подій — чи різниться ціна між purchase / rebill / upsell?
SELECT
  event,
  COUNT(*)           AS cnt,
  ROUND(AVG(amount), 2) AS avg_amount,
  ROUND(MIN(amount), 2) AS min_amount,
  ROUND(MAX(amount), 2) AS max_amount
FROM `cool-furnace-495912-n0.workshop_sql.orders`
GROUP BY 1;

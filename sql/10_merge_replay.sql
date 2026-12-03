-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     10_merge_replay.sql
-- Owner:    Abdullah Aljarallah
-- Purpose:  Shows the MERGE of 03_silver.sql applying updates and
--           late-arriving records. Olist published one extract, so
--           this file takes the four Silver order tables back to what
--           an extract taken on August 1, 2018 would have held:
--             - orders bought from August 1 had not happened yet;
--             - an order still on its way had no delivery date, and
--               one not yet with the carrier had no carrier date;
--             - reviews written from August 1 had not arrived, and an
--               answer to a review given from August 1 was not there.
--           Running 03_silver.sql unchanged afterwards must bring the
--           four tables back exactly, through MERGE alone: inserts for
--           the new orders and the late reviews, updates for the
--           orders delivered since, and nothing else.
-- Run:      Only through tools/replay_merge.py, which records each
--           table's version first, runs this file and then
--           03_silver.sql twice, compares the tables with their own
--           history, and restores the recorded versions if a step
--           fails. No Gold table is touched.
-- AI use:   Drafted with Claude (Anthropic), 2026-12-02
--           (see docs/ai_usage.md).
--           Reviewed and understood by: Merna Saad
-- ============================================================

-- The order statuses before delivery are simplified: an order already
-- with the carrier on July 31 becomes 'shipped', one not yet with the
-- carrier 'processing'. Canceled and unavailable orders keep their
-- status, since the data has no cancellation date. The flags are set
-- the way stg_orders would set them for those dates.

-- 1. Orders bought from August 1, 2018 had not happened yet. Their
--    items, payments and reviews go first, then the orders.
DELETE FROM olist.analytics.silver_order_items
WHERE order_id IN (SELECT order_id FROM olist.analytics.silver_orders
                   WHERE purchase_ts >= TIMESTAMP '2018-08-01');

DELETE FROM olist.analytics.silver_order_payments
WHERE order_id IN (SELECT order_id FROM olist.analytics.silver_orders
                   WHERE purchase_ts >= TIMESTAMP '2018-08-01');

DELETE FROM olist.analytics.silver_order_reviews
WHERE order_id IN (SELECT order_id FROM olist.analytics.silver_orders
                   WHERE purchase_ts >= TIMESTAMP '2018-08-01');

DELETE FROM olist.analytics.silver_orders
WHERE purchase_ts >= TIMESTAMP '2018-08-01';

-- 2. Orders bought before August 1 but delivered (or handed to the
--    carrier) from August 1 were still on their way.
UPDATE olist.analytics.silver_orders
SET order_status = CASE WHEN carrier_ts < TIMESTAMP '2018-08-01' THEN 'shipped' ELSE 'processing' END,
    approved_ts  = CASE WHEN approved_ts < TIMESTAMP '2018-08-01' THEN approved_ts END,
    carrier_ts   = CASE WHEN carrier_ts < TIMESTAMP '2018-08-01' THEN carrier_ts END,
    delivered_ts = NULL,
    flag_delivered_without_date   = false,
    flag_delivered_before_carrier = false,
    flag_carrier_before_purchase  = COALESCE(CASE WHEN carrier_ts < TIMESTAMP '2018-08-01' THEN carrier_ts END
                                             < purchase_ts, false),
    flag_carrier_before_approval  = COALESCE(CASE WHEN carrier_ts < TIMESTAMP '2018-08-01' THEN carrier_ts END
                                             < CASE WHEN approved_ts < TIMESTAMP '2018-08-01' THEN approved_ts END, false)
WHERE order_status IN ('delivered', 'shipped')
  AND (COALESCE(delivered_ts >= TIMESTAMP '2018-08-01', false)
       OR COALESCE(carrier_ts >= TIMESTAMP '2018-08-01', false));

-- 3. Late records: reviews written from August 1 had not arrived, and
--    an answer given from August 1 was not recorded yet.
DELETE FROM olist.analytics.silver_order_reviews
WHERE review_creation_date >= DATE '2018-08-01';

UPDATE olist.analytics.silver_order_reviews
SET review_answer_ts = NULL
WHERE review_answer_ts >= TIMESTAMP '2018-08-01';

-- 4. Each order's latest review, among the reviews there on July 31
--    (the same order as rule 18 in 03_silver.sql).
MERGE INTO olist.analytics.silver_order_reviews AS t
USING (SELECT review_id, order_id,
              ROW_NUMBER() OVER (
                PARTITION BY order_id
                ORDER BY review_answer_ts DESC NULLS LAST, review_creation_date DESC NULLS LAST, review_id DESC
              ) = 1 AS latest
       FROM olist.analytics.silver_order_reviews) AS s
ON t.review_id = s.review_id AND t.order_id = s.order_id
WHEN MATCHED AND t.is_latest_for_order <> s.latest THEN UPDATE SET is_latest_for_order = s.latest;

-- 5. What the tables held on July 31.
SELECT 'silver_orders' AS table_name, COUNT(*) AS row_count FROM olist.analytics.silver_orders
UNION ALL SELECT 'silver_order_items', COUNT(*) FROM olist.analytics.silver_order_items
UNION ALL SELECT 'silver_order_payments', COUNT(*) FROM olist.analytics.silver_order_payments
UNION ALL SELECT 'silver_order_reviews', COUNT(*) FROM olist.analytics.silver_order_reviews;

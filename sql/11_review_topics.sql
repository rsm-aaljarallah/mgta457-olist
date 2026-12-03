-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     11_review_topics.sql
-- Owner:    Abdullah Aljarallah
-- Purpose:  What each 1-2 star review complains about, read by a
--           language model. Databricks AI Functions (ai_classify) put
--           the title and comment of each review in one of three
--           topics: late or missing delivery; damaged, defective or
--           wrong product; other complaint. The base is the one of
--           Dashboard 1's word-list cards: judged orders whose latest
--           review gives 1 or 2 stars and has text. The labels are
--           stored in review_topics, so no dashboard ever calls the
--           model, and review_topic_share sums them by promise kept or
--           broken for Dashboard 1.
-- Run:      After 07_dashboard_views.sql, once; then again whenever new
--           reviews arrive. Not in the weekly job, so a model outage can
--           never stop the rebuild. Only reviews without a label are
--           sent to the model (the MERGE below), so a rerun costs
--           nothing, and the first run (about 10,000 reviews) takes a
--           few minutes on the SQL warehouse.
-- AI use:   Drafted with Claude (Anthropic), 2026-12-02
--           (see docs/ai_usage.md). The labels themselves come from the
--           model behind ai_classify, which Databricks chooses.
--           Reviewed and understood by: Merna Saad
-- ============================================================

-- Why a model, when 04_gold.sql already has a word list. The list is
-- exact and free, but it only finds the words we thought of: of 30
-- broken-promise reviews it missed, we read 18 that complain of a late
-- or missing parcel in other words (sql/08_robustness.sql, query 3).
-- So its 66.4% for broken promises is a floor. The model reads the
-- meaning rather than the words, so it gives an estimate instead of a
-- floor, and it also names what the other bad reviews are about. The
-- price: each review is one call to a model (time and, on a paid
-- workspace, money), the model can change when Databricks updates it,
-- and it can be wrong, so the last query below tests it on the 130
-- reviews we read by hand.

CREATE TABLE IF NOT EXISTS olist.analytics.review_topics (
  review_id  STRING NOT NULL,
  order_id   STRING NOT NULL,
  topic      STRING,
  labeled_on DATE
)
COMMENT 'What each 1-2 star review with text (judged orders, latest review) complains about, labelled by ai_classify: late or missing delivery; damaged, defective or wrong product; other complaint.';

-- 1. Label the reviews that have no label yet. The NOT EXISTS keeps
--    the model away from reviews it has already read.
MERGE INTO olist.analytics.review_topics AS t
USING (
  SELECT f.review_id, f.order_id,
         ai_classify(
           regexp_replace(lower(concat_ws(' ', s.review_comment_title, s.review_comment_message)), '[\\r\\n]+', ' '),
           ARRAY('late or missing delivery', 'damaged, defective or wrong product', 'other complaint')
         ) AS topic,
         current_date() AS labeled_on
  FROM olist.analytics.fact_orders AS f
  JOIN olist.analytics.silver_order_reviews AS s
    ON s.review_id = f.review_id AND s.order_id = f.order_id
  WHERE f.is_judged AND f.is_low_review = 1 AND f.has_review_text
    AND NOT EXISTS (SELECT 1 FROM olist.analytics.review_topics AS x
                    WHERE x.review_id = f.review_id AND x.order_id = f.order_id)
) AS s
ON t.review_id = s.review_id AND t.order_id = s.order_id
WHEN NOT MATCHED THEN INSERT *;

-- 2. A review that left the base (its order is no longer judged, or a
--    later review replaced it) loses its label.
DELETE FROM olist.analytics.review_topics AS t
WHERE NOT EXISTS (SELECT 1 FROM olist.analytics.fact_orders AS f
                  WHERE f.review_id = t.review_id AND f.order_id = t.order_id
                    AND f.is_judged AND f.is_low_review = 1 AND f.has_review_text);

-- 3. Dashboard 1: the share of each topic among the 1-2 star reviews
--    with text, for kept and for broken promises, next to the word
--    list's share for the same reviews.
CREATE OR REPLACE VIEW olist.analytics.review_topic_share
COMMENT 'Dashboard 1. Share of each AI-labelled topic among 1-2 star reviews with text, for kept and broken promises, with the word list share for comparison.'
AS
SELECT
  CASE WHEN f.is_broken = 1 THEN 'Promise broken' ELSE 'Promise kept' END AS promise,
  t.topic,
  COUNT(*)                                                                    AS reviews,
  ROUND(COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY f.is_broken), 4)         AS share,
  ROUND(AVG(CAST(f.review_says_late_or_missing AS INT)), 4)                   AS word_list_share
FROM olist.analytics.review_topics AS t
JOIN olist.analytics.fact_orders AS f
  ON f.review_id = t.review_id AND f.order_id = t.order_id
GROUP BY f.is_broken, t.topic;

-- 4. The labels, against the word list, by promise. Expected after the
--    first run on 2026-12-02: see docs/metric_dictionary.md.
SELECT promise, topic, reviews, share FROM olist.analytics.review_topic_share ORDER BY promise, share DESC;

SELECT CASE WHEN f.review_says_late_or_missing THEN 'Word list: late or missing' ELSE 'Word list: no match' END AS word_list,
       t.topic, COUNT(*) AS reviews
FROM olist.analytics.review_topics AS t
JOIN olist.analytics.fact_orders AS f ON f.review_id = t.review_id AND f.order_id = t.order_id
GROUP BY 1, 2 ORDER BY 1, 2;

-- 5. The model against our reading, on the two samples of
--    sql/08_robustness.sql, query 3 (same fixed random order). We read
--    95 complaints of a late, slow or missing parcel among the 100
--    reviews the word list flags, and 18 among the 30 broken-promise
--    reviews it misses.
WITH r AS (
  SELECT f.order_id, f.review_id, f.is_broken, f.review_says_late_or_missing
  FROM olist.analytics.fact_orders AS f
  WHERE f.is_judged AND f.is_low_review = 1 AND f.has_review_text
),
s AS (
  SELECT '3a flagged by the word list' AS sample, order_id, review_id,
         ROW_NUMBER() OVER (ORDER BY xxhash64(concat('check-2026-11-26', order_id))) AS n
  FROM r WHERE review_says_late_or_missing
  UNION ALL
  SELECT '3b broken, missed by the word list', order_id, review_id,
         ROW_NUMBER() OVER (ORDER BY xxhash64(concat('miss-2026-11-26', order_id)))
  FROM r WHERE is_broken = 1 AND NOT review_says_late_or_missing
)
SELECT s.sample, COUNT(*) AS reviews,
       COUNT_IF(t.topic = 'late or missing delivery') AS model_says_late_or_missing,
       CASE WHEN s.sample LIKE '3a%' THEN 95 ELSE 18 END AS we_read_late_or_missing
FROM s JOIN olist.analytics.review_topics AS t ON t.review_id = s.review_id AND t.order_id = s.order_id
WHERE (s.sample LIKE '3a%' AND s.n <= 100) OR (s.sample LIKE '3b%' AND s.n <= 30)
GROUP BY s.sample ORDER BY s.sample;

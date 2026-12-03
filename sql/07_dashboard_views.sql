-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     07_dashboard_views.sql
-- Owner:    Abdullah Aljarallah
-- Purpose:  The small views the dashboards read besides the metric
--           view. route_list and state_view pick, rename and round
--           columns of a Gold table (state_view also labels the state
--           one chart highlights); region_fairness and category_view
--           ask the metric view; promise_shift recounts Gold's broken
--           promises for a promise 0 to 10 days later;
--           deliveries_per_month and quarantine_summary count rows of
--           Gold and of the quarantine. So the dashboards themselves
--           never calculate. Percentages arrive on a 0 to 100 scale for
--           tables, as in the Chord project. The summary columns are
--           the sentences the dashboard tables show as tooltips.
-- Run:      After 06_checks.sql. Safe to rerun.
-- AI use:   Drafted with Claude (Anthropic), 2026-11-24
--           (see docs/ai_usage.md).
--           Revised with Claude, 2026-11-24, after an audit: two views
--           now read the metric view and Gold dates, and route_list
--           shows a dash for the margin of routes under 100 orders.
--           Revised with Claude, 2026-11-24: state_view gained the
--           highlight label for Dashboard 3's scatter.
--           Revised with Claude, 2026-12-02: category_view (the item
--           performance page), promise_shift (the days-later
--           parameter) and the tooltip sentences of three tables.
--           Reviewed and understood by: Ruby
-- ============================================================

-- Dashboard 2, table 1: the routes to fix first. Only routes with
-- more broken promises than the national rate predicts.
CREATE OR REPLACE VIEW olist.analytics.route_list
COMMENT 'Dashboard 2. Routes with excess broken promises, ranked, with rate, margin, fix type and first step.'
AS
SELECT
  excess_rank,
  route,
  seller_state,
  customer_state,
  customer_region,
  orders,
  broken_orders,
  ROUND(100 * broken_rate, 1)   AS broken_pct,
  -- The margin formula is not reliable on a handful of orders (it is
  -- 0 when every order broke), so under 100 orders, the same floor as
  -- the fix type, the table shows a dash instead. The column is text so
  -- that the dashboard prints the dash, not the word "null".
  CASE WHEN orders >= 100 THEN CAST(ROUND(100 * margin, 1) AS STRING) ELSE '–' END AS margin_pts,
  ROUND(excess_broken, 0)       AS excess_broken,
  ROUND(100 * rate_other, 1)    AS broken_pct_outside_busy_months,
  fix_type,
  first_step,
  -- the tooltip of the route: one sentence that says what the row means
  concat(ss.state_name, ' to ', cs.state_name, ': ', format_number(broken_orders, 0), ' of ',
         format_number(orders, 0), ' judged orders broke their promise (', ROUND(100 * broken_rate, 1),
         '%), ', format_number(ROUND(excess_broken, 0), 0), ' more than the national rate predicts. ',
         CASE fix_type
           WHEN 'Both'             THEN 'It breaks promises in ordinary months and even more in busy ones, so it needs a lasting fix and a busy-season plan.'
           WHEN 'Lasting fix'      THEN 'It breaks promises in ordinary months too, so it needs a lasting fix.'
           WHEN 'Busy-season plan' THEN 'Its extra broken promises come in the busy months, so it needs a busy-season plan.'
           WHEN 'Watch'            THEN CASE WHEN orders < 100 THEN 'Too few orders to tell a real problem from chance yet.'
                                             ELSE 'Neither test is met, so watch it next quarter.' END
         END)                   AS summary
FROM olist.analytics.gold_routes AS r
JOIN olist.analytics.dim_state AS ss ON ss.state = r.seller_state
JOIN olist.analytics.dim_state AS cs ON cs.state = r.customer_state
WHERE excess_broken > 0;

-- Dashboard 2, page 2: rows set aside, by table and reason.
CREATE OR REPLACE VIEW olist.analytics.quarantine_summary
COMMENT 'Dashboard 2, trust page. Rows set aside in Silver, by table and reason.'
AS
SELECT concat(source_table, ': ', reason) AS table_and_reason, COUNT(*) AS row_count
FROM olist.analytics.quarantine
GROUP BY source_table, reason;

-- Dashboard 2, page 2: deliveries recorded per month, every month in
-- the data. This is why the analysis stops in August 2018. It counts
-- the delivery days stored in Gold, so the result does not depend on
-- the time zone of the session that reads it.
CREATE OR REPLACE VIEW olist.analytics.deliveries_per_month
COMMENT 'Dashboard 2, trust page. Orders delivered per calendar month of delivery, all months in the data.'
AS
SELECT CAST(date_trunc('month', delivered_date) AS DATE) AS delivery_month,
       COUNT(*) AS deliveries
FROM olist.analytics.fact_orders
WHERE delivered_date IS NOT NULL
GROUP BY 1;

-- Dashboard 2, page 2: the fairness check. Broken-promise rate of
-- each customer region with its 95% margin. It asks the metric view,
-- so the rate and its margin have one definition, not two.
CREATE OR REPLACE VIEW olist.analytics.region_fairness
COMMENT 'Dashboard 2, trust page. Broken-promise rate by customer region with its 95% margin, in points.'
AS
SELECT
  customer_region                               AS region,
  MEASURE(judged_orders)                        AS judged_orders,
  MEASURE(broken_orders)                        AS broken_orders,
  ROUND(100 * MEASURE(broken_rate), 1)          AS broken_pct,
  ROUND(100 * MEASURE(broken_rate_margin), 1)   AS margin_pts,
  -- the tooltip of the region: one sentence that says what the row means
  concat(customer_region, ': ', format_number(MEASURE(broken_orders), 0), ' of ',
         format_number(MEASURE(judged_orders), 0), ' judged orders broke their promise (',
         format_number(100 * MEASURE(broken_rate), 1), '%, plus or minus ',
         format_number(100 * MEASURE(broken_rate_margin), 1), ' points). The gap to other regions is about ',
         'routes and carriers, so the fixes aim there, never at customers.') AS summary
FROM olist.analytics.delivery_metrics
GROUP BY customer_region;

-- Dashboard 3: one row per state, percentages on a 0 to 100 scale.
CREATE OR REPLACE VIEW olist.analytics.state_view
COMMENT 'Dashboard 3. One row per state: orders per 100,000 residents, broken rate, sellers per million, and shares of orders, sellers and funnel recruits.'
AS
SELECT
  state,
  state_name,
  region,
  ROUND(orders_per_100k_12m, 1)                 AS orders_per_100k,
  ROUND(100 * broken_rate, 1)                   AS broken_pct,
  ROUND(active_sellers_per_million_12m, 1)      AS active_sellers_per_million,
  ROUND(100 * share_from_other_state_12m, 1)    AS pct_orders_from_other_state,
  ROUND(100 * share_of_orders_12m, 1)           AS pct_of_orders,
  ROUND(100 * share_of_sellers, 1)              AS pct_of_sellers,
  ROUND(100 * share_of_funnel_sellers, 1)       AS pct_of_funnel_recruits,
  -- The scatter colors the state its note talks about and leaves the
  -- rest gray. A label for the chart, not a measure.
  CASE WHEN state = 'RJ' THEN 'Rio de Janeiro' ELSE 'Other states' END AS highlight
FROM olist.analytics.gold_states;

-- Dashboard 2, page "Item performance": one row per product category
-- (an order counts in the category of its first item line, as on the
-- category filters). It asks the metric view, so the rate, its margin
-- and the review scores have one definition. excess_broken is broken
-- minus what the national rate predicts for the category's judged
-- orders, as for routes. orders_rank ranks the categories by judged
-- orders; the page's chart shows the 15 largest (its dataset filter).
CREATE OR REPLACE VIEW olist.analytics.category_view
COMMENT 'Dashboard 2, item performance. One row per product category: judged orders, broken-promise rate with its margin, excess broken promises, average review when kept and when broken, median delivery days and rank by orders.'
AS
WITH c AS (
  SELECT category,
         MEASURE(judged_orders)        AS judged_orders,
         MEASURE(broken_orders)        AS broken_orders,
         MEASURE(broken_rate)          AS broken_rate,
         MEASURE(broken_rate_margin)   AS margin,
         MEASURE(avg_score_kept)       AS avg_score_kept,
         MEASURE(avg_score_broken)     AS avg_score_broken,
         MEASURE(median_delivery_days) AS median_delivery_days
  FROM olist.analytics.delivery_metrics
  GROUP BY category
),
national AS (SELECT MEASURE(broken_rate) AS rate FROM olist.analytics.delivery_metrics)
SELECT
  ROW_NUMBER() OVER (ORDER BY c.judged_orders DESC, c.category)   AS orders_rank,
  replace(c.category, '_', ' ')                                    AS category,
  c.judged_orders,
  c.broken_orders,
  ROUND(c.broken_rate, 4)                                          AS broken_rate,
  ROUND(100 * c.broken_rate, 1)                                    AS broken_pct,
  ROUND(100 * c.margin, 1)                                         AS margin_pts,
  ROUND(c.broken_orders - c.judged_orders * n.rate, 0)             AS excess_broken,
  ROUND(c.avg_score_kept, 2)                                       AS avg_score_kept,
  ROUND(c.avg_score_broken, 2)                                     AS avg_score_broken,
  ROUND(c.avg_score_kept - c.avg_score_broken, 2)                  AS stars_lost,
  c.median_delivery_days,
  -- the bar colour: a category whose rate stays above the national rate
  -- even after taking off its margin
  CASE WHEN c.broken_rate - c.margin > n.rate THEN 'Above the national rate'
       ELSE 'Within its margin, or below' END                      AS vs_national,
  concat(replace(c.category, '_', ' '), ': ', format_number(c.broken_orders, 0), ' of ',
         format_number(c.judged_orders, 0), ' judged orders broke their promise (',
         format_number(100 * c.broken_rate, 1), '%, plus or minus ', format_number(100 * c.margin, 1),
         ' points). A broken promise took the average review from ', format_number(c.avg_score_kept, 2),
         ' to ', format_number(c.avg_score_broken, 2), ' stars.')     AS summary
FROM c CROSS JOIN national AS n
WHERE c.judged_orders > 0;

-- Dashboard 2, chart "Now vs a later promise": the broken-promise
-- rate of each customer region, and of all regions together, now and if
-- every promise had been N days later, for N from 0 to 10. A promise N
-- days later is broken when the order was delivered more than N days
-- after the promised day, or never: the rule of is_broken_if_3_days_later
-- in 04_gold.sql with N for 3. The dashboard picks N with a parameter
-- (3 unless the reader changes it), so it only selects rows. The last
-- statement of this file checks N = 0 and N = 3 against the metric view.
CREATE OR REPLACE VIEW olist.analytics.promise_shift
COMMENT 'Dashboard 2. Broken-promise rate by customer region now and if every promise were N days later, N from 0 to 10.'
AS
WITH r AS (
  SELECT COALESCE(s.region, 'All regions')                      AS customer_region,
         d.days_later,
         COUNT(*)                                               AS judged_orders,
         SUM(f.is_broken)                                       AS broken_now,
         SUM(CASE WHEN f.days_vs_promise > d.days_later OR f.delivered_ts IS NULL THEN 1 ELSE 0 END) AS broken_later
  FROM olist.analytics.fact_orders AS f
  JOIN olist.analytics.dim_state AS s ON s.state = f.customer_state
  CROSS JOIN (SELECT explode(sequence(0, 10)) AS days_later) AS d
  WHERE f.is_judged
  GROUP BY GROUPING SETS ((s.region, d.days_later), (d.days_later))
)
SELECT
  customer_region,
  days_later,
  judged_orders,
  broken_now,
  broken_later,
  ROUND(broken_now / judged_orders, 4)                          AS broken_rate_now,
  ROUND(broken_later / judged_orders, 4)                        AS broken_rate_later
FROM r;

-- promise_shift must agree with the metric view: with no days added it
-- is the broken-promise rate, and with 3 days the rate of
-- is_broken_if_3_days_later, for every region. This statement stops the
-- run with an error if not, so the job never refreshes the dashboards
-- with a chart that disagrees with the metric view.
SELECT CASE WHEN bad = 0 THEN concat('promise_shift agrees with the metric view in ', n, ' regions')
            ELSE raise_error(concat('promise_shift disagrees with the metric view in ', bad, ' regions')) END AS result
FROM (SELECT COUNT(*) AS n,
             SUM(CASE WHEN p0.broken_now = v.b AND p0.judged_orders = v.j
                       AND ROUND(p3.broken_later / p3.judged_orders, 9) = ROUND(v.r3, 9) THEN 0 ELSE 1 END) AS bad
      FROM (SELECT customer_region k, MEASURE(judged_orders) j, MEASURE(broken_orders) b,
                   MEASURE(broken_rate_if_3_days_later) r3
            FROM olist.analytics.delivery_metrics GROUP BY customer_region) v
      LEFT JOIN olist.analytics.promise_shift p0 ON p0.customer_region = v.k AND p0.days_later = 0
      LEFT JOIN olist.analytics.promise_shift p3 ON p3.customer_region = v.k AND p3.days_later = 3);

SELECT * FROM olist.analytics.route_list ORDER BY excess_rank LIMIT 12;
SELECT * FROM olist.analytics.region_fairness ORDER BY broken_pct DESC;
SELECT * FROM olist.analytics.state_view ORDER BY pct_of_orders DESC LIMIT 8;
SELECT * FROM olist.analytics.category_view WHERE orders_rank <= 15 ORDER BY orders_rank;
SELECT customer_region, broken_rate_now, broken_rate_later FROM olist.analytics.promise_shift
WHERE days_later = 3 ORDER BY broken_rate_now DESC;

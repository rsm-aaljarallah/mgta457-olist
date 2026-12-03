# Contribution log

MGTA 457, Olist delivery promise. Team: AJ (Abdullah Aljarallah, `rsm-aaljarallah` in git), Ruby, Merna Saad (`rsm-msaad` or `merna-s-saad`). One row per component; AI help is logged in `docs/ai_usage.md`. Ruby's work happened in Databricks, our documents and meetings rather than in git.

| Area | Component | Where | Built by | Reviewed by |
| --- | --- | --- | --- | --- |
| Pipeline | Bronze load, 13 files as received | sql 00, 01 | AJ | Merna |
| Pipeline | Silver: 31 rules, quarantine, MERGE | sql 03 | AJ | Merna |
| Pipeline | Gold star schema, keys, MERGE | sql 04 | AJ | Merna |
| Pipeline | Metric view | sql 05 | AJ | Merna |
| Pipeline | Dashboard views | sql 07 | AJ | Ruby |
| Pipeline | Weekly job, failure email, alert | jobs/, sql 09 | AJ | Merna |
| Pipeline | MERGE replay: updates, late records | sql 10 | AJ | Merna |
| Pipeline | Second-workspace rebuild, upsert prototype | Merna's fork | Merna | AJ |
| Data quality | Bronze profile | sql 02 | AJ | Merna |
| Data quality | Data quality log: grain, rules | docs/ | AJ | Merna |
| Data quality | 25 checks, gate, design numbers | sql 06 | AJ | Merna |
| Data quality | Check 26: schema drift | sql 06 | Merna | AJ |
| Data quality | Robustness checks, hand-read reviews | sql 08 | AJ | Merna |
| Data quality | Data and metric dictionaries | docs/ | AJ | Ruby, Merna |
| Data quality | Course coverage check against the rubric | course notes | Merna | AJ |
| Dashboard | Design document, sketches, user flow | docs/ | AJ | Ruby |
| Dashboard | Design review: chart choices, layout, labels | docs/references/ | Ruby | AJ |
| Dashboard | Dashboard 1: what broken promises cost | dashboards/ | AJ, Merna | Ruby |
| Dashboard | Dashboard 2: routes, items, trust page | dashboards/ | AJ | Ruby |
| Dashboard | Dashboard 3: where local sellers help | dashboards/ | AJ | Ruby |
| Dashboard | Filters, parameter, tooltips | dashboards/ | AJ | ______________ |
| Dashboard | Demo-day fallback snapshot | tools/ | AJ | ______________ |
| Dashboard | Tableau Public version, build guide | tableau_data/ | Merna | ______________ |
| AI | Ask Olist Genie space, benchmarks | genie/ | AJ | Ruby |
| AI | Review topics read by ai_classify | sql 11 | AJ | Merna |
| Talk | Business insight and recommendations | docs/ | Ruby | AJ, Merna |
| Talk | Walkthrough plan, rehearsal, Q&A prep | docs/ | Merna, Ruby | AJ |
| Talk | Presentation and live demo | deliverables/ | Team | Team |
| Docs | Final documentation, lineage | docs/ | AJ | Ruby, Merna |
| Docs | Project story page | merna.org | Merna | Ruby |
| Docs | Repo map, this contribution log | CODEMAP.md, docs/ | Merna | AJ, Ruby |

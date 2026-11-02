# Acceptance criteria for the daily-demand star

Issue 5.3 (#53). What the analysts and the ML team need from gold, each written as a dbt test that fails the build when the promise breaks. The needs come from the [README](../../README.md): reports disagree on revenue because orders are duplicated; cards and passwords sit in the tables analysts read; the ML team wants units sold per product, per country, per day.

The tests are in [`transform/tests/acceptance/`](../../transform/tests/acceptance/), one SQL file each. Each returns the rows that break the promise, so it passes when it returns none. Run them with `cd transform && dbt test --profiles-dir . -s path:tests/acceptance`.

| ID | For | Promise | How the test checks it | 2026-11-02 |
|---|---|---|---|---|
| AC1 | Analysts | Each real order is counted once, and no copy is | Two independent ways must find the same orders: the content rule of `int_order_lines` (same buyer, payment and lines as the order 111,322 ids earlier) and the copied id range 111,323 to 222,644. Lists every order found by one only, as `real order lost` or `copy counted` | pass, 112,809 orders both ways |
| AC2 | Analysts | One revenue figure | The fact's total revenue equals the same orders' revenue summed straight from silver, within one euro (the fact rounds each row to the cent) | pass |
| AC3 | Everyone reading gold | No personal data in gold | Reads every column of `toes_gold` from `INFORMATION_SCHEMA.COLUMNS` and lists those named like an identifier, a contact, free text or a secret (`buyer_id`, `email`, `phone`, `card_no`, `pwd`…). Covers gold tables not written yet | pass |
| AC4 | Analysts | The shop and the database tell the same sale | Each `order_placed` amount from the clickstream (Kafka) equals that order's revenue from PostgreSQL (Airbyte), to the cent. Orders not synced yet are skipped | pass, 393 of 393 |
| AC5 | ML team | No day is missing | `dim_date` runs from the fact's first to its last day with exactly one row per day, days without sales included | pass, 1,102 days |
| AC6 | ML team | The country is known | At most 1% of order lines in `Unknown` | pass, 0.014% (29 lines) |
| AC7 | Analysts | No sale at zero price goes unnoticed | Lists order lines at 0 €. **Warning**, not error: the build goes on until the business explains them | **warn, 15 lines** (39 units, orders 17,536 to 98,929) |

## Why these and not others

- **AC1 and AC2 answer the revenue dispute.** AC1 checks orders, AC2 the money; the first catches a wrong rule, the second a wrong sum. A simpler AC1, "no two orders with the same buyer and lines within four days", was tried and rejected: it flags 4 pairs of real repeat purchases (same customer, same single item, a day or two apart, consecutive ids), which the content rule rightly keeps.
- **AC4 is the only check across two systems.** Kafka and PostgreSQL are fed separately by the shop; if they agree to the cent on every order both have seen, neither path lost or changed a sale.
- **No freshness criterion here:** `dbt source freshness` already watches ingestion ([transform/README.md](../../transform/README.md)).
- **Left out as weak:** `units_sold > 0` (the grain and AC2 already break if lines go wrong), no order dated in the future, quantities between 1 and 50 (they range 1 to 12).

## Seen to fail

A test never seen failing proves nothing. On 2026-11-02, `max(buyer_id) as buyer_id` was added to `fct_daily_demand` for one build:

```
3 of 14 FAIL 1 ac3_no_personal_data_in_gold .................................... [FAIL 1 in 1.01s]
[ERROR]: in test ac3_no_personal_data_in_gold (tests/acceptance/ac3_no_personal_data_in_gold.sql)
  Got 1 result, configured to fail if != 0
```

The line was removed and the table rebuilt: AC3 passed again, and `fct_daily_demand` holds `order_date`, `p_id`, `country`, `units_sold`, `revenue`, `order_lines` only.

**What this run also showed:** dbt built the table with `buyer_id` first and tested it after. For a few minutes gold held a personal column. A test reports, it does not prevent: stopping bad data before readers see it is the quality gate of step 7.3.

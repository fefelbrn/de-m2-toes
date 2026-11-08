# Runbook: the Airflow DAG went red

Issue 7.4 (#61). The daily DAG `toes_daily` ([orchestration.md](../orchestration.md)) failed, or you think it did. Written for the person on call who did not build it. Do the sections in order.

Every command below runs from `orchestration/` in the repository, on the machine Airflow runs on:

```bash
cd orchestration
docker compose ps        # airflow-apiserver, -scheduler, -dag-processor, airflow-db, docker-proxy: Up
```

Shorthand used below: `af` = `docker compose exec airflow-scheduler airflow`.

## 1 · How do I know something is wrong?

**The alert:** a GitHub issue in this repository, assigned to the person on call, and the email GitHub sends for it. Fired for real on 2026-11-04 ([#94](https://github.com/fefelbrn/de-m2-toes/issues/94), [#95](https://github.com/fefelbrn/de-m2-toes/issues/95)); it arrived both times, within a minute of the last failure.

```
Pipeline failed: dbt_build, 2026-11-04

Task `dbt_build` of DAG `toes_daily` failed after 3 attempts.
- Run: `scheduled__2026-11-04T00:00:00+00:00`, interval starting 2026-11-04
- Error: `Docker container failed: {'StatusCode': 1}`
- Log: http://localhost:8088/dags/toes_daily/runs/…/tasks/dbt_build
```

How to read it:

- **The title** gives the task and the run's day. The day is the run's, not the shop's: the extractor copied shop day *run day − 39* (`SOURCE_LAG_DAYS`).
- **It fires once per task that failed for the last time**, after its retries, never on a retry. One issue = one task out of retries.
- **`Docker container failed: {'StatusCode': 1}` says nothing about why.** The container exited with an error; the reason is in the log (section 2).
- **"After N attempts" counts manual clears too**, not only retries.

**When there is no alert but something is wrong**, the alert itself may be broken:

- **No issue, but a red square in the UI:** the GitHub token is missing or expired. The task log ends with `alert not sent: TOES_ALERT_GITHUB_TOKEN is empty`, or `GitHub answered 401`. Rotate it (`orchestration/.env`, then `docker compose up -d --force-recreate`).
- **No new run at all for a day:** Airflow itself is down, and a dead scheduler sends nothing. `docker compose ps` shows it; `af dags list-runs toes_daily` shows the last run.

## 2 · What do I look at first?

**Which task.** UI: http://localhost:8088 → **Dags** → `toes_daily` → **Grid**. The red square is the task; click it, then **Logs**. A square in yellow (`up_for_retry`) is not a failure yet: see "A retry that takes forever" below. The same from the terminal:

```bash
af dags list-runs toes_daily                                   # which run is failed
af tasks states-for-dag-run toes_daily <run_id>                # which task
```

**Which line of the log.** Read from the bottom.

| Task | Look for | Means |
|---|---|---|
| `dbt_build` | `Done. PASS=… ERROR=n SKIP=…`, then the `FAIL 1 <test>` and `Database Error in <model>` lines above it | `FAIL` = a test caught bad data (section 3, case C). `Database Error` = BigQuery refused (credentials, a missing source, two builds at once). |
| `extract_orders`, `extract_order_items` | the last Python `Traceback` | The source, the bucket or the login (section 3, cases A, B). |
| any task, before its own output | `403 … images/create`, `Invalid arguments were passed to DockerOperator` | The image or the DAG file (section 3, case B). |

**What reached gold.** Since 2026-11-04 the DAG runs `dbt build`: a failed test stops everything built after it, so **gold still holds the previous good build** (proved with a poison row, [orchestration.md, Quality gate](../orchestration.md#quality-gate)). The staging views are not protected: a bad row stays visible in `toes_silver` until it is fixed.

## 3 · The three things that usually break

From our own first week of runs, most likely first.

### A · A login expired or is missing

- **Symptom:** a task fails within seconds. `dbt_build`: `Reauthentication is needed` or `invalid_grant`; extractor: `google.auth.exceptions.RefreshError`, or `403` on the bucket; extractor: `password authentication failed` or `could not connect to server` on PostgreSQL.
- **Why:** each job uses the on-call member's own Google login (`TOES_ADC_HOST_PATH` in `orchestration/.env`); it expires. PostgreSQL is reached as `host.docker.internal`, which only exists while the marketplace containers run on the same laptop.
- **Fix:** `gcloud auth application-default login` with the Albert account; for PostgreSQL, `docker ps | grep albert-marketplace-db` must show it Up, and `TOES_DATABASE_URL` must say `host.docker.internal`, never `localhost`. Then rerun (section 4).

### B · The image or the DAG file

- **Symptom:** the task fails before its own output starts. `403 Client Error … images/create … Unauthenticated request`: Airflow tried to download the image and has no registry login. `Invalid arguments were passed to DockerOperator`, or the DAG missing from the UI: the DAG file does not load.
- **Why:** the DAG names the images by the commit tag (`toes-ingestion:f56c098`, `toes-dbt:15c0437`), and they must already be on this machine. On 2026-11-04 both broke once: an argument our DockerOperator version does not have (`platform=`), and a digest name that DockerOperator cannot find locally, so it tried to pull.
- **Fix:** `af dags list-import-errors` names the line of a DAG file that does not load. For a missing image, a member with registry rights pulls it by hand (`gcloud auth configure-docker europe-west1-docker.pkg.dev`, then `docker pull <image>:<tag>`), or rebuilds it (`scripts/build_image.sh`, see [reproduce.md](../reproduce.md)). Never change the tag in the DAG to one that was not built from a commit.

### C · A test caught bad data

- **Symptom:** `dbt_build` red, `Done. PASS=… ERROR=1 SKIP=18`, with a `FAIL n row_checks_<model>_…` line (or `relationships_…`, `accepted_values_…`, `ac…`). Gold was not rebuilt. Since step 9.2 every `not_null` and `unique` check of a model is one `row_checks` test: `FAIL 2` means two of its checks failed, and its rows name them (`not_null__p_id`).
- **Why:** a row in bronze breaks a test: a null key, a duplicate the dedup did not catch, an orphan. In the drill it was a line with a null `p_id`.
- **Fix:** find the row with the test's SQL (`dbt test --select <test> --store-failures`, or copy the compiled query from the log into BigQuery). If it came from the source, it is the source's to fix; if it came from a file someone added to bronze, remove that file. Then rerun. **Do not rerun before**: the same data fails the same test, and opens another issue.

### Also seen, less often

- **A task killed in the middle, then restarted at once.** The scheduler log says `Reset the following 1 orphaned TaskInstances`: the laptop was too loaded (another Airflow, Airbyte and the `amd64` images all running) and the scheduler lost its own heartbeat. Stop what does not need to run (`docker ps`), then rerun.
- **`Database Error in seed categories` on several runs at once.** Two builds ran together, during a back-fill. Rerun them one at a time.
- **`dbt: command not found`, or `bad interpreter: No such file or directory`, on a manual rerun.** Only for what we run outside Airflow: `dbt build` by hand, `poison_row.py`, `erasure.py`. A virtualenv writes its own absolute path into every script in `bin/`, so it breaks when the repository folder is moved or renamed, and a fresh clone has none. Airflow is not affected: its tasks run in images. Do not fix the paths: delete it and recreate both, as in [02-lancer-le-projet.md](../../presentation/02-lancer-le-projet.md) (`rm -rf .venv .venv-ingestion`, then the two `python3.13 -m venv` lines).
- **A retry that takes forever.** The task is `up_for_retry`, not failed. The wait doubles with each attempt and counts manual clears: on 2026-11-04 one retry waited 18 minutes. Airflow says when it will run: `af tasks failed-deps toes_daily <task> <run_id>`. Wait, or clear it to run now.

## 4 · Is it safe to just rerun it?

**Yes, every task of this DAG, once the cause is fixed, one run at a time.** Each writing task replaces what it owns instead of adding to it ([orchestration.md, Idempotency](../orchestration.md#idempotency-why-running-a-task-twice-is-safe), [ADR-0007](../adr/0007-idempotency.md)):

- **The extractors** overwrite the one file of their shop day.
- **`dbt_build`** rebuilds every view and table in full, and staging keeps one copy per order and per line, so a second copy in bronze changes nothing. Measured: a back-fill of four days already in bronze left silver and gold unchanged to the cent; a rerun after removing a bad row brought gold back to its exact previous figures.

```bash
af tasks clear toes_daily -s <run day> -e <run day> -y                  # the whole run of that day
af tasks clear toes_daily -t dbt_build -s <run day> -e <run day> -y     # only one task
```

Where it is **not** safe, and what to do instead:

- **Two builds at the same time.** They replace the same tables and reload the same seeds. Do not clear a day while another run of `toes_daily` is still running, and back-fill with `--max-active-runs 1`: the DAG's own limit does not apply to back-fills (default 10).
  ```bash
  af backfill create --dag-id toes_daily --from-date <first run day> --to-date <last run day> --max-active-runs 1 --dry-run
  ```
  Read the list, then run it again without `--dry-run`.
- **A test failure, before the data is fixed:** it fails again (case C).
- **After someone changed `SOURCE_LAG_DAYS`:** an old run day now maps to a different shop day; a rerun writes that other day and leaves the first file in place. Rerun only days run after the change, or ask first.
- **`dbt_build` failed halfway:** gold may mix new and old tables. That is a reason to rerun, not to wait.

## 5 · Who do I tell, and when do I stop?

| Who | When |
|---|---|
| Féliz Luberne (@fefelbrn), on call for step 7 | Always: the issue is already assigned. Reassign it if you take it over. |
| Thomas Alaphilippe, group | The fix needs a code change (a DAG, a model, an image): it goes through a pull request he reviews. |
| The teacher | Anything that needs rights we do not have: the shared registry `dataeng` (we are Writer only, [progress.md, 6.3](../progress.md)), IAM, the project's quotas. |

**Stop and tell, do not try again, when:**

- **one rerun after your fix fails with the same error:** your diagnosis is wrong; write what you tried in the issue;
- **the fix would delete data you did not add**, in bronze or in BigQuery;
- **the fix needs rights or credentials that are not yours.**

**When it is green again**, close the issue with one line saying what broke and what you did. If this runbook was wrong or missing a case, fix it in the same pull request.

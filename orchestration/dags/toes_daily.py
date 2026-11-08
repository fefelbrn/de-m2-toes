"""Daily pipeline: one shop day from PostgreSQL to bronze, then silver and gold in BigQuery.

Structure only: every task starts one of our images (step 6), pinned by digest,
and the work happens in the container. Each task is told which day it covers
by the run (RUN_DATE), never by the clock, so a rerun or a back-fill of a day
does that day again. How each task stays safe to rerun: docs/orchestration.md.
"""

import os
from datetime import datetime, timedelta, timezone

from airflow.providers.docker.operators.docker import DockerOperator
from airflow.sdk import DAG
from docker.types import Mount

from toes_alerts import open_issue

REGISTRY = "europe-west1-docker.pkg.dev/data-engineering-i2/dataeng"
# Tag = commit SHA, never reused; the digest it pointed to is noted beside it. Not the digest itself:
# DockerOperator 4.5.9 looks images up by a reference filter that never matches name@sha256, so it
# would pull every run, and this Airflow has no registry login (docs/orchestration.md).
INGESTION_IMAGE = f"{REGISTRY}/toes-ingestion:f56c098"  # sha256:0715ca4d3df01f47719b3cdc9267e85e671dccf8358fd60df8f664f27533cd8a
DBT_IMAGE = f"{REGISTRY}/toes-dbt:15c0437"  # sha256:725454335d5ddef02176a6def755e7d141060991e0aced9ce745d268fdcf1bcb

# The member's own Google login, read-only in each job; no key file anywhere.
GOOGLE_LOGIN = Mount(
    source=os.environ.get("TOES_ADC_HOST_PATH", ""),
    target="/creds/adc.json",
    type="bind",
    read_only=True,
)

docker_job = dict(
    docker_url=os.environ.get("TOES_DOCKER_URL", "unix://var/run/docker.sock"),
    force_pull=False,
    mount_tmp_dir=False,
    mounts=[GOOGLE_LOGIN],
    auto_remove="success",
    execution_timeout=timedelta(minutes=30),
)

with DAG(
    dag_id="toes_daily",
    schedule="@daily",
    start_date=datetime(2026, 11, 3, tzinfo=timezone.utc),
    catchup=False,
    # One run at a time: two back-filled days must not rebuild gold together.
    max_active_runs=1,
    default_args={
        "owner": "fefelbrn",
        # A database restart or a BigQuery hiccup lasts minutes, so the first retry waits 5, the next 10.
        "retries": 2,
        "retry_delay": timedelta(minutes=5),
        "retry_exponential_backoff": True,
        "max_retry_delay": timedelta(minutes=30),
        # Fires once a task has failed for the last time, not on each retry.
        "on_failure_callback": open_issue,
    },
    tags=["toes"],
) as dag:
    extract = {
        table: DockerOperator(
            task_id=f"extract_{table}",
            image=INGESTION_IMAGE,
            command=["extract_day.py"],
            environment={
                "TABLE": table,
                "RUN_DATE": "{{ data_interval_start | ds }}",
                "BUCKET": os.environ.get("TOES_BUCKET", ""),
                "GOOGLE_APPLICATION_CREDENTIALS": "/creds/adc.json",
            },
            # Holds the database password: passed to the container, never shown in the UI or the logs.
            private_environment={"DATABASE_URL": os.environ.get("TOES_DATABASE_URL", "")},
            **docker_job,
        )
        for table in ("orders", "order_items")
    }

    # The quality gate. `dbt build` tests each model right after building it and skips everything
    # downstream of a failed test, so a bad row stops at the model that caught it. `dbt run` then
    # `dbt test` published gold first and tested it after: the poison row reached the mart (7.3).
    dbt_build = DockerOperator(
        task_id="dbt_build",
        image=DBT_IMAGE,
        command=["build"],
        environment={
            "RUN_DATE": "{{ data_interval_start | ds }}",
            "GOOGLE_APPLICATION_CREDENTIALS": "/creds/adc.json",
        },
        # A failed test fails again: one retry, for BigQuery itself.
        retries=1,
        **docker_job,
    )

    [extract["orders"], extract["order_items"]] >> dbt_build

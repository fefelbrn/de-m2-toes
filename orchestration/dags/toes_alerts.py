"""Failure alert of the toes DAG: one GitHub issue per task that failed for the last time.

Set as on_failure_callback, which fires once a task has used all its retries,
never on a retry. The issue is assigned to the person on call, and GitHub
emails them. Settings come from orchestration/.env (see .env.example).
"""

import os

import requests

UI = "http://localhost:8088"


def open_issue(context):
    ti = context["ti"]
    token = os.environ.get("TOES_ALERT_GITHUB_TOKEN")
    if not token:
        print("alert not sent: TOES_ALERT_GITHUB_TOKEN is empty")
        return

    day = context["data_interval_start"].date() if context.get("data_interval_start") else "manual"
    error = str(context.get("exception") or "no exception recorded").strip().splitlines()[-1][:300]
    body = "\n".join([
        f"**Task** `{ti.task_id}` of DAG `{ti.dag_id}` failed after {ti.try_number} attempts.",
        "",
        f"- Run: `{ti.run_id}`, interval starting {day}",
        f"- Error: `{error}`",
        f"- Log: {UI}/dags/{ti.dag_id}/runs/{ti.run_id}/tasks/{ti.task_id}",
        "",
        "What to do: [docs/runbooks/failed-run.md](../blob/main/docs/runbooks/failed-run.md).",
        "Close this issue once the run is green again, with a line saying what broke.",
    ])
    response = requests.post(
        f"https://api.github.com/repos/{os.environ['TOES_ALERT_REPO']}/issues",
        headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"},
        json={
            "title": f"Pipeline failed: {ti.task_id}, {day}",
            "body": body,
            "assignees": [os.environ["TOES_ALERT_ASSIGNEE"]],
        },
        timeout=10,
    )
    print(f"alert: GitHub answered {response.status_code} {response.json().get('html_url', response.text[:200])}")

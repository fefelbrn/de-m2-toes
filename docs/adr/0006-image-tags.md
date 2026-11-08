# ADR-0006: Images are tagged with the commit they are built from, kept in the class's Artifact Registry, and only the running tag and the one before it are kept

- **Status:** accepted (retention not yet enforceable, see Consequences)
- **Date:** 2026-11-07
- **Author:** Ugo Zanchi
- **Co-authors:** Féliz Luberne, Thomas Alaph
- **Lesson:** L06

## Context

Every job of the pipeline runs as one of two images, `toes-ingestion` (both
ingestion scripts) and `toes-dbt` (the dbt project), and the Airflow DAG starts
them by name ([orchestration.md](../orchestration.md)). Whatever a tag says is
therefore what production runs.

The facts that constrain the tag and the registry, read on 2026-11-07:

- **Three builds so far**, each pushed for both images:

  | Tag | Built | What it is | Digest (`toes-dbt`) |
  |---|---|---|---|
  | `e0f52c1` | 2026-11-02 18:27 | first build (6.1), **not reproducible**: built before the settings of [reproduce.md](../reproduce.md) | `sha256:51dc5475…` |
  | `769b4d9` | 2026-11-02 18:44 | first reproducible build (6.2): rebuilt with the cache emptied, same digest | `sha256:8c5b67c1…` |
  | `f56c098` | 2026-11-04 14:00 | what the DAG runs since 7.1 | `sha256:efb288d1…` |

- **A tag must name exactly one build.** [reproduce.md](../reproduce.md) proves a
  commit rebuilds to the same digest; that only means something if the tag cannot
  later point at another image.
- **Who pulls:** the five of us and the Airflow on one laptop, which has no
  registry login: it runs images already on the machine
  ([orchestration.md](../orchestration.md)).
- **What we may do in the registry:** push and pull, nothing else. Our accounts
  hold Artifact Registry Writer on the class registry `dataeng`; deleting a tag or
  setting a cleanup policy needs Repository Administrator, and creating a registry
  of our own is denied (`testIamPermissions`, step 6.3 in
  [progress.md](../progress.md)).
- **Size:** 0.91 GiB of our images in the registry if no layer were shared, more
  than all our data ([costs.md, ledger](../costs.md#l09-the-ledger)).

## Options considered

**What goes in a tag**

| Option | For | Against |
|---|---|---|
| `latest` | Nothing to choose | Points at a different build each push: a run cannot be traced to code, and a rollback has nothing to roll back to. Ruled out by the brief and by reproduce.md |
| A date (`2026-11-04`) | Readable, sorts | Two builds a day collide or need a suffix; says nothing about which code is inside |
| A semantic version (`1.3.0`) | Tells a consumer what changed | Someone decides the number by hand; we have no external consumer to promise compatibility to |
| **The git short SHA of the last commit that changed the image's folder** | Names the exact code; `git checkout <tag>` rebuilds the same digest; set by `scripts/build_image.sh`, never typed | Not readable by a human; two images built from the same commit share a tag, which is what we want |

**Which registry**

| Option | For | Against |
|---|---|---|
| Docker Hub, public | Free, no login to pull | Our code, public; the brief wants other groups not to read our work |
| Docker Hub, private | Private | One more account per member and for the laptop; outside the project, so outside our labels and IAM |
| **Artifact Registry, the class's `dataeng`** (europe-west1) | Private, in the same project and region as the data, pulled with the `gcloud` login we already have | $0.10 per GiB-month above 0.5 GiB free (read 2026-11-07), and that free tier is the whole class's; we cannot delete, so it only grows |
| Artifact Registry, a `toes` registry of our own | The same, plus cleanup policies and deletes under our control, and Terraform could manage it | We cannot create it (`artifactregistry.repositories.create` denied) |

## Decision

**Tag = the short SHA of the last commit that changed the image's inputs**,
written by `scripts/build_image.sh`; `latest` is never pushed. The DAG names an
image by that tag, with its digest in a comment beside it
(`toes-dbt:f56c098  # sha256:efb288d1…`). Images live in the class's Artifact
Registry `europe-west1-docker.pkg.dev/data-engineering-i2/dataeng`.

**Retention:** keep the tag the DAG runs and the one before it (the rollback
target); delete every other tag once the DAG has run green for a week on the new
one. Today that means keeping `f56c098` and `769b4d9`, and deleting `e0f52c1`
(not reproducible, nothing runs it) with its untagged children.

## Rolling back

When a new image breaks the daily run and the previous one was good. Commands as
run from the repository root on the Airflow laptop; `REG` is the registry above.

```bash
REG=europe-west1-docker.pkg.dev/data-engineering-i2/dataeng

# 1. Have the previous image on the machine, and check it is the build we think it is.
docker pull $REG/toes-dbt:769b4d9
docker inspect --format '{{index .RepoDigests 0}}' $REG/toes-dbt:769b4d9
#    must print …@sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047

# 2. Point the DAG back at it: revert the commit that moved the tag, through a pull request.
git revert <commit that changed DBT_IMAGE in orchestration/dags/toes_daily.py>
git push && gh pr create --base dev --title "Roll back toes-dbt to 769b4d9" --body "Why: <the failed run>"

# 3. Once merged and pulled on the laptop, the DAG processor reparses the file by itself; check it:
cd orchestration
docker compose exec airflow-scheduler airflow dags list-import-errors     # must be empty

# 4. Rerun the failed day: safe, every task replaces what it writes (ADR-0007).
docker compose exec airflow-scheduler airflow tasks clear toes_daily \
  --task-regex dbt_build --start-date <day> --end-date <day> --yes
```

What a rollback does not undo: the data the bad image wrote. Silver and gold are
rebuilt whole by the next `dbt build`; a bad bronze file is replaced by rerunning
its extract for that day (ADR-0007).

## Consequences

- **Easier:** any run in Airflow's history names its code (tag) and its exact
  bytes (digest); a rollback is a revert of one line, reviewed like any change;
  `git checkout <tag> && scripts/build_image.sh` rebuilds the image if the registry
  loses it.
- **Harder:**
  - **The retention policy is written, not applied.** On 2026-11-02 we ran the
    deletion of `toes-ingestion:e0f52c1`; it was refused,
    `PERMISSION_DENIED: Permission 'artifactregistry.tags.delete' denied`
    (full transcript in [progress.md](../progress.md), step 6.3). On 2026-11-07
    `e0f52c1` is still in the registry for both images. Every push of both images adds
    about 0.32 GiB (232 + 112 MB) that nobody can remove.
  - The DAG uses the tag, not the digest, because our DockerOperator cannot find a
    local image by digest and would try to pull without a login
    ([orchestration.md](../orchestration.md)). A tag can be moved by anyone with
    push rights; the digest in the comment is how we notice.
  - The image the DAG runs, `f56c098`, predates step 9.2's grouped tests: an
    improvement reaches production only when someone rebuilds, pushes and moves the
    tag in the DAG.
- **What would change our mind:**
  - **A registry of our own** (asked of the teacher): then the retention becomes a
    cleanup policy (`keep the 2 most recent versions`) that the registry applies by
    itself, and the registry joins Terraform.
  - **Images above the 0.5 GiB free tier** on their own, or a class-wide bill for
    registry storage: delete by policy, not by hand.
  - **A consumer outside the group** pulling our images: add a semantic version
    tag alongside the SHA, so they can tell a breaking change from a fix.
  - **Builds moving to CI**: the tag stays the commit, but CI pushes and the five
    of us lose push rights.

## Update, 2026-11-08

A fourth build, for `toes-dbt` only: `15c0437`, the commit that added
`fct_order_items`, which also carries step 9.2's grouped tests
(`sha256:72545433…`). One `dbt build` in it gave `PASS=51 WARN=1 TOTAL=52`, and
the DAG now names it. `toes-ingestion` did not change and stays on `f56c098`. The
decision is unchanged; by its retention rule, once the DAG has run green for a
week on `15c0437`, `toes-dbt` keeps `15c0437` and `f56c098` (the rollback
target), and `769b4d9` joins `e0f52c1` among the tags to delete.

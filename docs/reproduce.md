# Reproduce our images

Issue 6.2 (#56). The image a job runs is the one built from the commit it is tagged with. A rebuild from the same commit, on any machine, gives the same digest as the image in the registry.

## The images today

Registry `europe-west1-docker.pkg.dev/data-engineering-i2/dataeng`, shared by the class; ours start with `toes-`.

| Image | Tag | Digest | Size | What it runs |
|---|---|---|---|---|
| `toes-ingestion` | `769b4d9` | `sha256:0dbb9d62db53e928cb194df20ae50815294e1cf5ee80df5a288a96a65b175089` | 118 MB | `extract_orders.py` (default), `consume_clickstream.py` ([ingestion/README.md](../ingestion/README.md)) |
| `toes-dbt` | `769b4d9` | `sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047` | 283 MB | `dbt build` (default) or any dbt command ([transform/README.md](../transform/README.md)) |
| `toes-ingestion` | `f56c098` | `sha256:0715ca4d3df01f47719b3cdc9267e85e671dccf8358fd60df8f664f27533cd8a` | 112 MB | what the DAG runs since step 7.1: `extract_day.py` |
| `toes-dbt` | `f56c098` | `sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697` | 233 MB | what the DAG ran from step 7.1 to 2026-11-08: `dbt build` |
| `toes-dbt` | `15c0437` | `sha256:725454335d5ddef02176a6def755e7d141060991e0aced9ce745d268fdcf1bcb` | 233 MB | what the DAG runs since 2026-11-08: `dbt build`, with the grouped tests of step 9.2 and `fct_order_items` |

The tag is the last commit that changed what goes into the image (the folder, without its README). A digest names one image and can never point at another; a tag can be moved. A job that must run exactly this image pulls it by digest: `docker pull <registry>/toes-dbt@sha256:8c5b…`.

The first images, tagged `e0f52c1` (issue 6.1), were built without these settings: they cannot be rebuilt to the same digest.

## Reproduce it from nothing: the transcript

On 2026-11-07, the image the DAG runs, `toes-dbt:f56c098`: one run and what it
produced, the image deleted from the machine, pulled back by its tag, run again,
same output. Pasted as it came out of the terminal; only the registry address is
shortened to `$REG` and the home folder to `~`.

```text
# 2026-11-07 17:22:25 UTC, Darwin arm64, Docker 29.7.2

$ docker images --digests $REG/toes-dbt --format 'table {{.Tag}}	{{.Digest}}'
TAG       DIGEST
f56c098   sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697
769b4d9   sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047
e0f52c1   sha256:51dc54755a93324df12111bc4b5aec1787ff30afaedb79e45df08a131e2d86ba

$ docker run --rm --platform linux/amd64 -v ~/.config/gcloud/application_default_credentials.json:/creds/adc.json:ro -e GOOGLE_APPLICATION_CREDENTIALS=/creds/adc.json $REG/toes-dbt:f56c098 run --select fct_daily_demand | grep -E 'Running with|OK created|Done'
17:22:55  Running with dbt=1.12.6
WARNING:google.auth._default:No project ID could be determined. Consider running `gcloud config set project` or setting the GOOGLE_CLOUD_PROJECT environment variable
17:23:21  1 of 1 OK created sql table model toes_gold.fct_daily_demand ................... [CREATE TABLE (208.2k rows, 8.8 MiB processed) in 2.64s]
17:23:21  Done. PASS=1 WARN=0 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=1

$ bq query --nouse_legacy_sql --nouse_cache --format=csv 'SELECT COUNT(*) AS rows_, SUM(order_lines) AS lines, ROUND(SUM(revenue),2) AS revenue FROM `data-engineering-i2.toes_gold.fct_daily_demand`' | grep -v Waiting
rows_,lines,revenue
208216,209112,2.004748645E7

$ docker rmi $REG/toes-dbt:f56c098
Untagged: $REG/toes-dbt:f56c098
Deleted: sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697

$ docker images --digests $REG/toes-dbt --format 'table {{.Tag}}	{{.Digest}}'
TAG       DIGEST
769b4d9   sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047
e0f52c1   sha256:51dc54755a93324df12111bc4b5aec1787ff30afaedb79e45df08a131e2d86ba

$ docker pull $REG/toes-dbt:f56c098
f56c098: Pulling from data-engineering-i2/dataeng/toes-dbt
4596cd8a9f48: Pulling fs layer
f8c75e27a882: Pulling fs layer
c11baed5c32c: Pulling fs layer
9b6ac08ed0a8: Pulling fs layer
8ea5785d66c5: Pulling fs layer
f9697a6e0f30: Pulling fs layer
02e21906d3fc: Pulling fs layer
4596cd8a9f48: Download complete
f8c75e27a882: Download complete
c11baed5c32c: Download complete
8ea5785d66c5: Download complete
f9697a6e0f30: Download complete
02e21906d3fc: Download complete
c11baed5c32c: Pull complete
9b6ac08ed0a8: Download complete
f8c75e27a882: Pull complete
f9697a6e0f30: Pull complete
9b6ac08ed0a8: Pull complete
8ea5785d66c5: Pull complete
02e21906d3fc: Pull complete
4596cd8a9f48: Pull complete
Digest: sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697
Status: Downloaded newer image for $REG/toes-dbt:f56c098
$REG/toes-dbt:f56c098

$ docker images --digests $REG/toes-dbt --format 'table {{.Tag}}	{{.Digest}}'
TAG       DIGEST
f56c098   sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697
769b4d9   sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047
e0f52c1   sha256:51dc54755a93324df12111bc4b5aec1787ff30afaedb79e45df08a131e2d86ba

$ docker run --rm --platform linux/amd64 -v ~/.config/gcloud/application_default_credentials.json:/creds/adc.json:ro -e GOOGLE_APPLICATION_CREDENTIALS=/creds/adc.json $REG/toes-dbt:f56c098 run --select fct_daily_demand | grep -E 'Running with|OK created|Done'
17:24:18  Running with dbt=1.12.6
WARNING:google.auth._default:No project ID could be determined. Consider running `gcloud config set project` or setting the GOOGLE_CLOUD_PROJECT environment variable
17:24:33  1 of 1 OK created sql table model toes_gold.fct_daily_demand ................... [CREATE TABLE (208.2k rows, 8.8 MiB processed) in 2.92s]
17:24:33  Done. PASS=1 WARN=0 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=1

$ bq query --nouse_legacy_sql --nouse_cache --format=csv 'SELECT COUNT(*) AS rows_, SUM(order_lines) AS lines, ROUND(SUM(revenue),2) AS revenue FROM `data-engineering-i2.toes_gold.fct_daily_demand`' | grep -v Waiting
rows_,lines,revenue
208216,209112,2.004748645E7

$ docker inspect --format '{{index .RepoDigests 0}}' $REG/toes-dbt:f56c098
$REG/toes-dbt@sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697

$ gcloud artifacts docker images list $REG/toes-dbt --include-tags --filter='tags:f56c098' --format='table(tags,version)'

TAGS     DIGEST
f56c098  sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697
```

| | Digest of `toes-dbt:f56c098` |
|---|---|
| At the push, 2026-11-04, recorded beside the tag in the DAG (commit `c6f2b8f`) | `sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697` |
| In the registry, 2026-11-07 | `sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697` |
| Pulled back on 2026-11-07 after `docker rmi` | `sha256:efb288d1fa9b55506a42abd2254209e02b81076badf770b704486d01dc433697` |

**Same output both times:** `fct_daily_demand` rebuilt with 208,216 rows
(208.2k), summing 209,112 order lines and 20,047,486.45 of revenue. The input did
not move between the two runs: both read the table `int_order_lines`, which
nothing rebuilt in between (only `fct_daily_demand` was selected).

The `WARNING: No project ID could be determined` line is harmless: the project
comes from `profiles.yml`, not from the environment.

## Check it yourself

You need Docker (Desktop on a Mac), git and a Google login with read access to the registry (`gcloud auth login`, then `gcloud auth configure-docker europe-west1-docker.pkg.dev`).

```bash
git checkout 769b4d9
docker builder prune -af                 # empty the build cache, so nothing is reused
scripts/build_image.sh ingestion
scripts/build_image.sh transform
```

The script builds the image, prints its digest and compares it with the image of the same tag in the registry. Each run must end with `MATCH`; `DIFFERENT` exits with code 1.

Checked on 2026-11-02, cache emptied, on an arm64 Mac (the amd64 build is emulated):

```
built      europe-west1-docker.pkg.dev/data-engineering-i2/dataeng/toes-dbt:769b4d9
digest     sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047
registry   sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047  MATCH
```

and the same for `toes-ingestion`, `sha256:0dbb9d62…  MATCH`.

## Why two builds can differ, and what we fixed

Built twice from the same Dockerfile with plain `docker build --no-cache`, the ingestion image gave two digests, `sha256:7dea3575…` then `sha256:7b2c2e9d…`. With the five settings below, two builds without cache gave `sha256:32bbb60d…` twice.

| What changes between two builds | Fixed by | Where |
|---|---|---|
| The date of every file in the layers is the build time | `SOURCE_DATE_EPOCH` set to the commit's date, and `rewrite-timestamp=true` | `scripts/build_image.sh` |
| The provenance attestation `buildx` adds holds the build time | `--provenance=false` | `scripts/build_image.sh` |
| `pip` writes `.pyc` files that hold the time they were written | `pip install --no-compile` | both Dockerfiles |
| The tag `python:3.13.7-slim` can be moved to a patched image | `FROM python:3.13.7-slim@sha256:5f55cdf0…` | both Dockerfiles |
| `requirements.txt` pins our libraries, not theirs (`google-auth`, `protobuf`…), so pip takes the latest | `requirements.lock`: all 30 (ingestion) and 104 (dbt) libraries at their exact version | `ingestion/`, `transform/` |

**What it costs:** without `.pyc` files, Python compiles the libraries it imports each time a job starts, a slower start (not measured yet). The base image no longer receives security patches on its own: moving to a new base is a commit that changes its digest, and so the tag of our images (ADR-0006, issue 6.3).

## When a library changes

`requirements.txt` stays the short list we edit. After a change, the lock is regenerated from an image built from it, and committed with it:

```bash
# 1. Edit requirements.txt, then install it in the base image and freeze what pip chose:
docker run --rm --platform linux/amd64 -v "$PWD/transform:/src" python:3.13.7-slim@sha256:5f55cdf0c5d9dc1a415637a5ccc4a9e18663ad203673173b8cda8f8dcacef689 \
  sh -c "pip install -q -r /src/requirements.txt && pip freeze" > transform/requirements.lock.new
# 2. Check the difference, keep the two comment lines at the top, replace the lock, commit both files.
diff transform/requirements.lock transform/requirements.lock.new
```

## What is not reproducible

- **Images built by hand** with `docker build`, not through the script: they work, but their digest is new each time. Only the script pushes.
- **Another platform:** an arm64 image is another image. Ours are `linux/amd64` only, the platform Google Cloud runs.
- **A lock file pointing at a version taken down from PyPI:** the build fails instead of picking another version, which is the point.

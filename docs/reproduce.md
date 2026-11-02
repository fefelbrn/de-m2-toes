# Reproduce our images

Issue 6.2 (#56). The image a job runs is the one built from the commit it is tagged with. A rebuild from the same commit, on any machine, gives the same digest as the image in the registry.

## The images today

Registry `europe-west1-docker.pkg.dev/data-engineering-i2/dataeng`, shared by the class; ours start with `toes-`.

| Image | Tag | Digest | Size | What it runs |
|---|---|---|---|---|
| `toes-ingestion` | `769b4d9` | `sha256:0dbb9d62db53e928cb194df20ae50815294e1cf5ee80df5a288a96a65b175089` | 118 MB | `extract_orders.py` (default), `consume_clickstream.py` ([ingestion/README.md](../ingestion/README.md)) |
| `toes-dbt` | `769b4d9` | `sha256:8c5b67c1dc8829ea3ffed41cf45c001640f00e94e7436e64d79d398d61acb047` | 283 MB | `dbt build` (default) or any dbt command ([transform/README.md](../transform/README.md)) |

The tag is the last commit that changed what goes into the image (the folder, without its README). A digest names one image and can never point at another; a tag can be moved. A job that must run exactly this image pulls it by digest: `docker pull <registry>/toes-dbt@sha256:8c5b…`.

The first images, tagged `e0f52c1` (issue 6.1), were built without these settings: they cannot be rebuilt to the same digest.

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

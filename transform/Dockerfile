# dbt project toes: bronze to silver to gold in BigQuery.
# Build and push with scripts/build_image.sh transform, which makes the build reproducible (docs/reproduce.md).
# The dbt command is the argument:  docker run ... toes-dbt:<sha> source freshness
# The base is pinned by digest: the tag 3.13.7-slim can be moved to a patched image, the digest cannot.
FROM python:3.13.7-slim@sha256:5f55cdf0c5d9dc1a415637a5ccc4a9e18663ad203673173b8cda8f8dcacef689

# Given by the build script: the date of the commit, written instead of the build time in the image.
ARG SOURCE_DATE_EPOCH

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    DBT_PROFILES_DIR=/app \
    DBT_SEND_ANONYMOUS_USAGE_STATS=false

WORKDIR /app

# Libraries first: this layer is rebuilt only when the lock changes.
# The lock pins every library, not only the ones we import; --no-compile because .pyc files hold the time they were written.
COPY requirements.lock .
RUN pip install --no-compile -r requirements.lock

COPY dbt_project.yml profiles.yml ./
COPY models models
COPY seeds seeds
COPY tests tests

# No root inside the container; dbt writes target/ and logs/ in /app.
RUN useradd --create-home --uid 10001 job && chown -R job /app
USER job

# No credentials in the image: profiles.yml uses oauth, the Google login is given at run time.
ENTRYPOINT ["dbt"]
CMD ["build"]

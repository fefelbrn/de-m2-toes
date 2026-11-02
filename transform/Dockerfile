# dbt project toes: bronze to silver to gold in BigQuery.
# Build from transform/:  docker build --platform linux/amd64 -t toes-dbt:<git sha> transform
# The dbt command is the argument:  docker run ... toes-dbt:<sha> source freshness
FROM python:3.13.7-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    DBT_PROFILES_DIR=/app \
    DBT_SEND_ANONYMOUS_USAGE_STATS=false

WORKDIR /app

# Libraries first: this layer is rebuilt only when requirements.txt changes.
COPY requirements.txt .
RUN pip install -r requirements.txt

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

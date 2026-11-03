# Ingestion jobs: extract_day.py and extract_orders.py (PostgreSQL to bronze), consume_clickstream.py (Kafka to bronze).
# Build and push with scripts/build_image.sh ingestion, which makes the build reproducible (docs/reproduce.md).
# The script is the argument:  docker run ... toes-ingestion:<sha> consume_clickstream.py
# The base is pinned by digest: the tag 3.13.7-slim can be moved to a patched image, the digest cannot.
FROM python:3.13.7-slim@sha256:5f55cdf0c5d9dc1a415637a5ccc4a9e18663ad203673173b8cda8f8dcacef689

# Given by the build script: the date of the commit, written instead of the build time in the image.
ARG SOURCE_DATE_EPOCH

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

# Libraries first: this layer is rebuilt only when the lock changes.
# The lock pins every library, not only the ones we import; --no-compile because .pyc files hold the time they were written.
COPY requirements.lock .
RUN pip install --no-compile -r requirements.lock

COPY extract_day.py extract_orders.py consume_clickstream.py clickstream.schema.json ./

# No root inside the container.
RUN useradd --create-home --uid 10001 job
USER job

# No credentials in the image: DATABASE_URL, BUCKET and the Google login are given at run time.
ENTRYPOINT ["python"]
CMD ["extract_orders.py"]

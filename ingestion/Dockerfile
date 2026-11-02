# Ingestion jobs: extract_orders.py (PostgreSQL to bronze) and consume_clickstream.py (Kafka to bronze).
# Build from ingestion/:  docker build --platform linux/amd64 -t toes-ingestion:<git sha> ingestion
# The script is the argument:  docker run ... toes-ingestion:<sha> consume_clickstream.py
FROM python:3.13.7-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

# Libraries first: this layer is rebuilt only when requirements.txt changes.
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY extract_orders.py consume_clickstream.py clickstream.schema.json ./

# No root inside the container.
RUN useradd --create-home --uid 10001 job
USER job

# No credentials in the image: DATABASE_URL, BUCKET and the Google login are given at run time.
ENTRYPOINT ["python"]
CMD ["extract_orders.py"]

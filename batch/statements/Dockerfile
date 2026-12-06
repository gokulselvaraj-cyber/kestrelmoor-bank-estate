FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends libpango-1.0-0 libpangoft2-1.0-0 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY km_statements ./km_statements
COPY templates ./templates
COPY config ./config
COPY data ./data
USER 1000
ENTRYPOINT ["python", "-m", "km_statements"]

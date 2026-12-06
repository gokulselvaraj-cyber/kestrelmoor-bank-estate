FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY km_arrears ./km_arrears
COPY config ./config
USER 1000
ENTRYPOINT ["python", "-m", "km_arrears"]

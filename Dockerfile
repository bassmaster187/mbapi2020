FROM python:3.13-slim

WORKDIR /app

COPY standalone/requirements.txt /app/standalone/requirements.txt
RUN pip install --no-cache-dir -r /app/standalone/requirements.txt

# Only the integration package and the fork layer are needed at runtime.
COPY custom_components /app/custom_components
COPY standalone /app/standalone

VOLUME ["/app/standalone/mbapi_data", "/app/standalone/mbapi_out"]

CMD ["python", "/app/standalone/main.py", "--config", "/app/standalone/config.yaml"]

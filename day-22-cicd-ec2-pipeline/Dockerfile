ARG BASE_IMAGE=python:3.12-slim
FROM ${BASE_IMAGE}

ARG REVISION=dev
ARG APP_MODE=ok
ENV APP_REVISION=${REVISION}
ENV APP_MODE=${APP_MODE}

LABEL org.opencontainers.image.revision="${REVISION}"

WORKDIR /app
COPY app/server.py /app/server.py

RUN useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin appuser
USER 10001:10001

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ["python3", "-c", "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8080/health').status==200 else 1)"]

CMD ["python3", "/app/server.py"]

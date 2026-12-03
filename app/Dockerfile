# syntax=docker/dockerfile:1

# Stage 1: Verify application code before packaging into runtime image.
FROM python:3.12-slim-bookworm@sha256:44cf1793efa7c7a476bb0f2cff81443f4a072c90c1cb127e2924933daa3e8c64 AS builder

WORKDIR /build
COPY app/app.py app/test_app.py ./
RUN python -m unittest discover -s . -v

# Stage 2: Minimal, least-privilege runtime image.
FROM python:3.12-slim-bookworm@sha256:44cf1793efa7c7a476bb0f2cff81443f4a072c90c1cb127e2924933daa3e8c64 AS runtime

# Prevent .pyc writes (required for readOnlyRootFilesystem: true in Kubernetes)
# and ensure stdout/stderr logs flush immediately.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080

# Apply Debian security updates (patched libpam, libzstd1, zlib1g) and create
# a dedicated non-root user and group with high UID/GID (>10000).
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 10001 appgroup \
    && useradd --uid 10001 --gid 10001 --shell /sbin/nologin --no-create-home appuser

WORKDIR /app
COPY --from=builder --chown=10001:10001 /build/app.py /app/app.py

USER 10001:10001
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/healthz', timeout=2)"]

ENTRYPOINT ["python", "/app/app.py"]

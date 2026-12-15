# syntax=docker/dockerfile:1.7
# ---- test stage: the image is only built if the unit tests pass ----
FROM python:3.12-slim AS test
WORKDIR /app
COPY src/ src/
COPY tests/ tests/
RUN python -m unittest discover -s tests -v

# ---- runtime stage: small, non-root, read-only friendly ----
FROM python:3.12-slim AS runtime
ARG APP_VERSION=dev
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_VERSION=${APP_VERSION} \
    PORT=8080
RUN groupadd --system --gid 10001 app \
 && useradd --system --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app
WORKDIR /app
COPY --from=test --chown=app:app /app/src/ ./
USER 10001:10001
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8080/healthz',timeout=2).status==200 else 1)"
LABEL org.opencontainers.image.title="cloudops-api" \
      org.opencontainers.image.version="${APP_VERSION}"
ENTRYPOINT ["python", "app.py"]

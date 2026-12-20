# AFTER: hardened image.
# - distroless: no shell, no package manager, only Python and its runtime libraries
# - nonroot tag: runs as UID 65532
# - base pinned by digest (Dependabot keeps it current)
FROM gcr.io/distroless/python3-debian13:nonroot@sha256:ea9e345788506e3b546f48ac256f461ab4c98bd08360878ae27fb1ec500304f0

WORKDIR /app
COPY --chown=65532:65532 app.py .
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["python3", "app.py"]

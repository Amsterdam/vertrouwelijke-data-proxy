FROM ghcr.io/astral-sh/uv:0.13-python3.14-trixie-slim AS builder

ENV UV_COMPILE_BYTECODE=1
ENV UV_LINK_MODE=copy

RUN apt-get update && apt-get install --no-install-recommends -y \
    build-essential \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-install-project --all-groups

COPY src /app/src

ENV CC=/usr/bin/gcc \
    UV_PROJECT_ENVIRONMENT=/app/.venv

RUN uv sync --frozen --all-groups

FROM ghcr.io/astral-sh/uv:0.13-python3.14-trixie-slim

RUN useradd -U -r vertrouwelijkedataproxy
RUN apt-get update && apt-get install --no-install-recommends -y \
    curl \
    libpq5 \
    netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
RUN chown vertrouwelijkedataproxy:vertrouwelijkedataproxy /app
COPY --from=builder --chown=vertrouwelijkedataproxy:vertrouwelijkedataproxy /app /app
USER vertrouwelijkedataproxy

ENV VIRTUAL_ENV=/app/.venv \
    PATH="/app/.venv/bin:$PATH" \
    PYTHONPATH="/app/src" \
    DJANGO_SETTINGS_MODULE=vertrouwelijke_data_proxy.settings \
    DJANGO_DEBUG=false \
    UWSGI_HTTP_SOCKET=:8000 \
    UWSGI_MODULE=vertrouwelijke_data_proxy.wsgi \
    UWSGI_CALLABLE=application \
    UWSGI_MASTER=1 \
    UV_CACHE_DIR=/app/.cache/uv

RUN /app/.venv/bin/python src/manage.py collectstatic --noinput

EXPOSE 8000
CMD ["uv", "run", "uwsgi"]

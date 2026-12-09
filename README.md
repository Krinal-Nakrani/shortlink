# ShortLink

[![CI](https://github.com/Krinal-Nakrani/shortlink/actions/workflows/ci.yml/badge.svg)](https://github.com/Krinal-Nakrani/shortlink/actions/workflows/ci.yml)

A mini Bitly built as three small Python (FastAPI) services backed by Redis and PostgreSQL.
This is the starter project for the **DevOps from Scratch** workshop.

## Architecture

```
                POST /shorten                       GET /{code}
   client ─────────────────────► url-api     client ─────────────► redirect-service
                                  │   │                              │       │
                       save code  │   │ cache code             look  │       │ add click event
                       + URL      ▼   ▼ + URL                  up    ▼       ▼ (Redis Stream "clicks")
                          PostgreSQL   Redis  ◄──────────────────────┘     Redis
                               ▲                                              │
                               │ count clicks                                 │ read events
                               └──────────────── analytics-worker ◄───────────┘
   client ── GET /stats/{code} ──► url-api (reads URL + click count from PostgreSQL)
```

| Service | Port | What it does |
|---|---|---|
| url-api | 8000 | `POST /shorten` creates a short code, `GET /stats/{code}` returns the click count |
| redirect-service | 8001 | `GET /{code}` redirects to the original URL and records a click event |
| analytics-worker | none | Reads click events from the Redis Stream and updates click counts in PostgreSQL |

## Run it locally (no Docker)

You need Python 3.10+, a running Redis and a running PostgreSQL with a `shortlink` user and database.

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r services/url-api/requirements.txt \
            -r services/redirect-service/requirements.txt \
            -r services/analytics-worker/requirements.txt
```

Start each service in its own terminal (with the virtual environment active):

```bash
cd services/url-api          && uvicorn main:app --port 8000
cd services/redirect-service && uvicorn main:app --port 8001
cd services/analytics-worker && python worker.py
```

Then run the end-to-end check from the project root:

```bash
./scripts/smoke-test.sh
```

## Configuration

All settings are environment variables with local defaults (see `.env.example`):
`DATABASE_URL`, `REDIS_URL`, `BASE_URL`, `STREAM_NAME`.

## Run with Docker Compose

```bash
cp .env.example .env
docker compose up -d
./scripts/smoke-test.sh
```

Stop with `docker compose down` (add `-v` to also delete the data).

## Container images

Images are built by GitHub Actions and published to GitHub Container Registry.

| Service | Image |
|---|---|
| url-api | `ghcr.io/krinal-nakrani/shortlink-url-api` |
| redirect-service | `ghcr.io/krinal-nakrani/shortlink-redirect-service` |
| analytics-worker | `ghcr.io/krinal-nakrani/shortlink-analytics-worker` |

Tags: `sha-<commit>` for every push to `main`, `1.0.0` and `1.0` for releases,
and `latest` for the newest release. Pull an image with:

    docker pull ghcr.io/krinal-nakrani/shortlink-url-api:1.0.0

## Deploying to Kubernetes (Helm and ArgoCD)

The Helm chart is in `helm/shortlink`. ArgoCD watches this repository and keeps the
`shortlink` namespace in sync with it (see `argocd/application.yaml`).

The Secret is not stored in Git. Create it once per cluster:

    kubectl create secret generic shortlink-secret -n shortlink \
      --from-literal=POSTGRES_USER=shortlink \
      --from-literal=POSTGRES_PASSWORD=shortlink \
      --from-literal=POSTGRES_DB=shortlink \
      --from-literal=DATABASE_URL=postgresql://shortlink:shortlink@postgres:5432/shortlink

To release a new version, change the image tag in `helm/shortlink/values.yaml`,
open a pull request and merge it. ArgoCD does the rest.

## Monitoring

Prometheus and Grafana run in the `monitoring` namespace and are deployed by ArgoCD from
the `monitoring` folder (see `argocd/monitoring-application.yaml`).

Create the Grafana admin Secret once per cluster (it is never committed):

    kubectl create namespace monitoring
    kubectl create secret generic grafana-admin -n monitoring \
      --from-literal=admin-user=admin \
      --from-literal=admin-password='choose-a-password'

redirect-service exposes `redirects_total`, `redirect_latency_seconds` and `errors_total`
on `/metrics`. Open Grafana with `kubectl port-forward -n monitoring svc/grafana 3000:3000`.

### Monitoring evidence

![ShortLink dashboard](docs/grafana-dashboard.jpeg)

The alert rule `High error rate` fires when more than 5% of redirect requests fail.
Its definition is exported to `docs/grafana-alert-rule.yaml`.

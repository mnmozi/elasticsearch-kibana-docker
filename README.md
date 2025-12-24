# ELK Stack Configuration Repository

Centralized logging infrastructure using the ELK Stack (Elasticsearch, Logstash, Kibana) with Fluent Bit agents.

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Directory Structure](#directory-structure)
- [Quick Start](#quick-start)
- [ELK Stack Docker Setup](#elk-stack-docker-setup)
- [Fluent Bit Templates](#fluent-bit-templates)
- [Index Lifecycle Management (ILM)](#index-lifecycle-management-ilm)
- [Index Creation](#index-creation)
- [Logstash Pipeline](#logstash-pipeline)
- [Custom Parsers](#custom-parsers)
- [Lua Scripts](#lua-scripts)
- [Useful Commands](#useful-commands)
- [Troubleshooting](#troubleshooting)

---

## Overview

This repository provides reusable templates and configurations for log collection, processing, and storage.

| Environment | Log Destination | Use Case |
|-------------|-----------------|----------|
| **DEV/UAT** | AWS S3 → Logstash → Elasticsearch | Development & testing |
| **PROD** | Direct to Elasticsearch | Production monitoring |

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    LOG SOURCES                              │
│         (Any Tomcat, Nginx, Systemd applications)          │
└────────────────────────────┬────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│              FLUENT BIT AGENTS                              │
│         (Using templates from this repo)                    │
└────┬────────────────────────────────────────────────────┬───┘
     │                                                    │
 ┌───▼────────────────┐                    ┌──────────────▼──┐
 │   DEV/UAT ROUTE    │                    │   PROD ROUTE    │
 │  AWS S3 Upload     │                    │  Elasticsearch  │
 └────────┬───────────┘                    └────────┬────────┘
          │                                         │
          │  Logstash reads from S3                 │
          ▼                                         ▼
      ┌───────────────────────────────────────────────────┐
      │           ELASTICSEARCH CLUSTER                   │
      └───────────────────────┬───────────────────────────┘
                              │
                              ▼
                       ┌──────────────┐
                       │    KIBANA    │
                       └──────────────┘
```

---

## Directory Structure

```
elk-conf/
├── fluent-bit-templates/                    # Reusable Fluent Bit configs
│   ├── s3-output-catalina.conf              # Tomcat logs → S3
│   ├── s3-output-systemd-nginx.conf         # Systemd + Nginx → S3
│   ├── s3-output-forward.conf               # Forward protocol → S3
│   ├── elasticsearch-output-catalina.conf           # Tomcat → ES
│   ├── elasticsearch-output-systemd-nginx.conf      # Systemd + Nginx → ES
│   ├── elasticsearch-output-forward.conf            # Forward → ES
│   ├── elasticsearch-output-catalina-advanced.conf  # Advanced with parsing
│   ├── custom-parsers.conf                  # Log parsers
│   ├── add_ip.lua                           # EC2 IP enrichment (IMDSv1)
│   ├── add_ip_imdsv2.lua                    # EC2 IP enrichment (IMDSv2)
│   └── parse_client_ip.lua                  # Proxy chain parser
│
├── docker-compose.yaml                 # ELK stack orchestration
├── logstash.conf                       # Logstash pipeline
├── elasticsearch-index-templates.json  # Index templates & ILM
└── .env_example                        # Environment template
```

---

## Quick Start

### 1. Setup Environment
```bash
cp .env_example .env
# Edit .env with your credentials
```

### 2. Start ELK Stack
```bash
docker-compose up -d
```

### 3. Set Kibana Password
```bash
curl -X POST --cacert ./elasticsearch/certs/ca.pem \
  -u "elastic:<your_password>" \
  -H "Content-Type: application/json" \
  https://localhost:9201/_security/user/kibana_system/_password \
  -d '{"password":"<your_password>"}'
```

### 4. Access Kibana
Navigate to `https://localhost:8080`

### 5. Deploy Fluent Bit
Copy a template from `fluent-bit-templates/`, replace placeholders, and deploy:
```bash
# Copy template
cp fluent-bit-templates/s3-output-catalina.conf /etc/fluent-bit/fluent-bit.conf

# Edit and replace placeholders:
#   ${APP_NAME}, ${ENV}, ${S3_BUCKET}, etc.

# Start Fluent Bit
sudo systemctl enable fluent-bit
sudo systemctl start fluent-bit
```

---

## ELK Stack Docker Setup

- **Elasticsearch 8.12.2**: Single-node cluster with SSL/TLS
- **Kibana**: Web UI on port `8080`
- **Ports**: ES on `9201`, Kibana on `8080`
- **Memory**: 1GB limit per service

### Environment Variables (.env)

```properties
# Elasticsearch & Kibana
ELASTIC_PASSWORD=<your_password>
KIBANA_PASSWORD=<your_password>
STACK_VERSION=8.12.2
CLUSTER_NAME=docker-cluster
LICENSE=basic
ES_PORT=9201
KIBANA_PORT=8080
ES_MEM_LIMIT=1073741824
KB_MEM_LIMIT=1073741824

# Generate with: openssl rand -hex 32
ENCRYPTION_KEY=<your_encryption_key>

# AWS (for S3 integration)
AWS_ACCESS_KEY_ID=<your_aws_key>
AWS_SECRET_ACCESS_KEY=<your_aws_secret>
AWS_REGION=eu-west-1
S3_BUCKET_NAME=<your_bucket>
```

### Required Certificates

Place in `elasticsearch/certs/` and `kibana/certs/`:

| File | Purpose |
|------|---------|
| `ca.pem` | CA certificate |
| `elasticsearch.pem` | ES server certificate |
| `elasticsearch-key.pem` | ES private key |
| `kibana.pem` | Kibana certificate |
| `kibana-key.pem` | Kibana private key |

---

## Fluent Bit Templates

### Available Templates

| Template | Use Case | Output |
|----------|----------|--------|
| `s3-output-catalina.conf` | Tomcat/Catalina logs | AWS S3 |
| `s3-output-systemd-nginx.conf` | Systemd service + Nginx access | AWS S3 |
| `s3-output-forward.conf` | Log forwarding (ECS, containers) | AWS S3 |
| `elasticsearch-output-catalina.conf` | Tomcat/Catalina logs | Elasticsearch |
| `elasticsearch-output-systemd-nginx.conf` | Systemd + Nginx access | Elasticsearch |
| `elasticsearch-output-forward.conf` | Log forwarding | Elasticsearch |
| `elasticsearch-output-catalina-advanced.conf` | Advanced parsing + enrichment | Elasticsearch |

### Placeholder Variables

Replace these in templates before deploying:

| Variable | Description | Example |
|----------|-------------|---------|
| `${APP_NAME}` | Application name | `my-app` |
| `${ENV}` | Environment | `dev`, `prod` |
| `${S3_BUCKET}` | S3 bucket name | `my-logs-bucket` |
| `${AWS_REGION}` | AWS region | `eu-west-1` |
| `${ES_HOST}` | Elasticsearch host | `10.0.0.1` |
| `${ES_PORT}` | Elasticsearch port | `9201` |
| `${ES_INDEX}` | Index name | `my-app-logs` |
| `${ES_USER}` | ES username | `elastic` |
| `${ES_PASSWORD}` | ES password | Use env var! |
| `${CATALINA_LOG_PATH}` | Catalina log path | `/var/log/tomcat/catalina.out` |
| `${NGINX_LOG_PATH}` | Nginx log path | `/var/log/nginx/access.log` |
| `${SERVICE_NAME}` | Systemd service | `my-app.service` |

### Example: Deploy Catalina Logs to S3

```bash
# 1. Copy template
cp fluent-bit-templates/s3-output-catalina.conf /tmp/fluent-bit.conf

# 2. Replace placeholders
sed -i 's/${APP_NAME}/my-app/g' /tmp/fluent-bit.conf
sed -i 's/${ENV}/dev/g' /tmp/fluent-bit.conf
sed -i 's/${S3_BUCKET}/my-logs-bucket/g' /tmp/fluent-bit.conf
sed -i 's/${AWS_REGION}/eu-west-1/g' /tmp/fluent-bit.conf
sed -i 's|${CATALINA_LOG_PATH}|/var/log/tomcat/catalina.out|g' /tmp/fluent-bit.conf

# 3. Deploy
sudo cp /tmp/fluent-bit.conf /etc/fluent-bit/fluent-bit.conf
sudo systemctl restart fluent-bit
```

---

## Index Lifecycle Management (ILM)

All indexes use a retention policy:
- **Rollover**: At 10GB or 1 day
- **Delete**: After 2 days

```json
PUT _ilm/policy/logs-retention-policy
{
  "policy": {
    "phases": {
      "hot": {
        "min_age": "0ms",
        "actions": {
          "rollover": {
            "max_size": "10gb",
            "max_age": "1d"
          }
        }
      },
      "delete": {
        "min_age": "2d",
        "actions": {
          "delete": {}
        }
      }
    }
  }
}
```

---

## Index Creation

### Create Index Template

```json
PUT _index_template/<INDEX_NAME>
{
  "index_patterns": ["<INDEX_NAME>-*"],
  "template": {
    "settings": {
      "index": {
        "lifecycle": {
          "name": "logs-retention-policy",
          "rollover_alias": "<INDEX_NAME>"
        },
        "number_of_shards": "1",
        "number_of_replicas": "1"
      }
    }
  }
}
```

### Create Initial Index with Write Alias

```json
PUT /<INDEX_NAME>-000001
{
  "aliases": {
    "<INDEX_NAME>": {
      "is_write_index": true
    }
  }
}
```

---

## Logstash Pipeline

The `logstash.conf` reads from S3 and writes to Elasticsearch:

```ruby
input {
  s3 {
    bucket => "${S3_BUCKET}"
    prefix => "dev/my-app/"
    region => "eu-west-1"
    interval => 25
    codec => "json"
    delete => true
  }
}

filter {
  json { source => "message" }
}

output {
  elasticsearch {
    hosts => ["https://es01:9200"]
    index => "my-app-logs"
    ilm_rollover_alias => "my-app-logs"
    ilm_policy => "logs-retention-policy"
  }
}
```

---

## Custom Parsers

Located in `fluent-bit-templates/custom-parsers.conf`:

### SSL Access Log Parser
Parses: `x_forwarded_for`, `client_ip`, `request`, `status_code`, `user_agent`, etc.

### Application Error Parser
Parses: `timestamp`, `loglevel`, `thread`, `session_id`, `file`, `line`, `message`

### Exception Parser
Parses: `exception` type, `message`

---

## Lua Scripts

### add_ip.lua / add_ip_imdsv2.lua
Enriches logs with EC2 instance IP address. Use `add_ip_imdsv2.lua` for better security.

### parse_client_ip.lua
Parses comma-separated proxy chains from `X-Forwarded-For` into individual fields.

---

## Useful Commands

```bash
# Start/stop stack
docker-compose up -d
docker-compose down

# View logs
docker-compose logs -f elasticsearch
docker-compose logs -f kibana

# Check ES health
curl -k -u elastic:<password> https://localhost:9201/_cluster/health?pretty

# List indexes
curl -k -u elastic:<password> https://localhost:9201/_cat/indices?v

# Check ILM status
curl -k -u elastic:<password> https://localhost:9201/_ilm/status?pretty

# Fluent Bit
sudo systemctl status fluent-bit
fluent-bit -c /etc/fluent-bit/fluent-bit.conf --dry-run
```

---

## Troubleshooting

### Fluent Bit not sending logs
```bash
fluent-bit -c /etc/fluent-bit/fluent-bit.conf --dry-run
# Check logs: journalctl -u fluent-bit -f
```

### S3 permission denied
```bash
aws sts get-caller-identity
aws s3 ls s3://<bucket>/
```

### Elasticsearch connection refused
```bash
curl -k https://localhost:9201/_cluster/health?pretty
```

### Log Locations

| Component | Location |
|-----------|----------|
| Fluent Bit | `journalctl -u fluent-bit` |
| Elasticsearch | `docker logs elasticsearch` |
| Kibana | `docker logs kibana` |
| Logstash | `docker logs logstash01` |

---

## Security Notes

- Use environment variables for credentials, never hardcode
- Use `add_ip_imdsv2.lua` instead of `add_ip.lua` (more secure)
- Keep Elasticsearch behind a firewall
- Rotate passwords regularly
- Enable TLS for all connections

---

## License

Internal use only.

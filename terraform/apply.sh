#!/usr/bin/env bash
# Runs OpenTofu with credentials from ../.env
set -euo pipefail
cd "$(dirname "$0")"
set -a; source ../.env; set +a

export TF_VAR_keycloak_admin_username="$KC_ADMIN"
export TF_VAR_keycloak_admin_password="$KC_ADMIN_PASSWORD"
export TF_VAR_pgadmin_client_secret="$PGADMIN_OIDC_CLIENT_SECRET"

tofu init -upgrade
tofu apply "$@"

# DB roles used by the shared pgAdmin servers (see ../db-init)
docker compose -f ../docker-compose.yml exec -T postgres \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 -q -f /db-init/roles.sql

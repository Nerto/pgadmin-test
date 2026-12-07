# pgAdmin Helm-Chart (Beispiel)

pgAdmin 9.19 mit Login über Keycloak (OIDC). Welche Datenbank-Server ein User sieht,
hängt nur an seinen Keycloak-Gruppen:

```
Keycloak-Gruppe  ──groups-Claim──▶  pgAdmin-Servergruppe  ──▶  Shared Server  ──▶  DB-Rolle
pgadmin-readonly                    pgadmin-readonly            Postgres (read-only)  db_readonly
pgadmin-write                       pgadmin-write               Postgres (write)      db_write
```

- Nur Mitglieder einer der `serverGroups` dürfen sich anmelden (`OAUTH2_ADDITIONAL_CLAIMS`).
- Die Server gehören dem internen Admin-User und sind geteilt. Jeder User sieht nur die
  Server seiner Gruppen (`OAUTH2_SERVER_GROUP_CLAIM`).
- Kein PVC: pgAdmin speichert seine eigenen Daten (User, Einstellungen, Server) in einer
  PostgreSQL-Datenbank (`configDatabase`). `/var/lib/pgadmin` ist ein `emptyDir` und
  enthält nur die Sessions. Nach einem Pod-Neustart melden sich die User einfach neu an.
- Die DB-Passwörter liegen in einem Kubernetes-Secret, das als Datei gemountet wird.
  pgAdmin liest sie über `SERVER_PASSEXEC_COMMANDS` (`cat <datei>`). Die Passwörter
  tauchen also weder in Umgebungsvariablen noch in der ConfigMap noch in der pgAdmin-DB auf.

## 1. Secrets anlegen

Vier Secrets werden erwartet. Alle werden als Dateien gemountet (`0440`, lesbar über `fsGroup`):

| Secret | Key | Inhalt |
|---|---|---|
| `pgadmin-admin` | `password` | Passwort des internen Admin-Users. Den Login dafür sperrt `internalLogin: false`. |
| `pgadmin-configdb` | `uri` | `postgresql://pgadmin:<pw>@<host>:5432/pgadmin` für die Daten von pgAdmin selbst |
| `pgadmin-oidc` | `client-secret` | Client-Secret des Keycloak-Clients `pgadmin` |
| `pgadmin-db-creds` | `db_readonly`, `db_write` | DB-Passwörter, ein Key pro `passwordKey` |

**Empfohlen:** Der [External Secrets Operator](https://external-secrets.io) holt die
Werte aus Vault oder dem Secret-Manager der Cloud. Für `pgadmin-db-creds` bringt das Chart
die `ExternalSecret` gleich mit (`dbCredentials.externalSecret`). Eine Vorlage für die
beiden anderen:

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: pgadmin-oidc
spec:
  refreshInterval: 1h
  secretStoreRef: { kind: ClusterSecretStore, name: vault }
  target: { name: pgadmin-oidc }
  data:
    - secretKey: client-secret
      remoteRef: { key: pgadmin/oidc, property: client-secret }
```

Ohne Operator, zum Testen:

```sh
kubectl create secret generic pgadmin-admin    --from-literal=password="$(openssl rand -base64 24)"
kubectl create secret generic pgadmin-configdb --from-literal=uri=postgresql://pgadmin:...@postgres-rw.databases.svc:5432/pgadmin
kubectl create secret generic pgadmin-oidc     --from-literal=client-secret=...
kubectl create secret generic pgadmin-db-creds --from-literal=db_readonly=... --from-literal=db_write=...
```
und `dbCredentials.externalSecret.enabled=false` setzen.

## 2. Installieren

```sh
helm upgrade --install pgadmin ./helm/pgadmin -n pgadmin --create-namespace -f my-values.yaml
```

In `my-values.yaml` mindestens diese Werte anpassen:

- `url` und `httpRoute.hostnames`
- `httpRoute.parentRefs`: Name, Namespace und Listener eures Gateways. TLS endet am Gateway.
- `networkPolicy.allowFromNamespace`: Namespace der Gateway-Pods (Envoy, Cilium, ...)
- `oidc.issuerUrl` und die Hosts unter `serverGroups`

Der Listener muss Routes aus dem pgAdmin-Namespace zulassen (`allowedRoutes`). Wird ein Server oder eine Gruppe geändert, startet der Pod
automatisch neu (Checksum-Annotation) und lädt die Server neu.

## 3. Keycloak (OpenTofu)

Am Code in `terraform/` ändert sich nur die URL:

```hcl
pgadmin_url = "https://pgadmin.example.com"   # ergibt redirect URI <url>/oauth2/authorize
```

Die Namen der Gruppen in `local.pgadmin_groups` müssen zu `serverGroups[].name` passen.

**Den State schützen:** Im State stehen das Client-Secret und die User-Passwörter im
Klartext. OpenTofu kann den State selbst verschlüsseln:

```hcl
terraform {
  encryption {
    key_provider "aws_kms" "main" {
      kms_key_id = "alias/tofu-state"
      region     = "eu-central-1"
      key_spec   = "AES_256"
    }
    method "aes_gcm" "main" {
      keys = key_provider.aws_kms.main
    }
    state { method = method.aes_gcm.main }
    plan  { method = method.aes_gcm.main }
  }

  backend "s3" { ... }   # Remote-Backend statt lokaler terraform.tfstate
}
```

Ebenso die hardcodierten Passwörter in `main.tf` durch Werte aus dem Secret-Store
ersetzen, z. B. mit dem Vault-Provider (`data "vault_kv_secret_v2"`).

## 4. Datenbanken und Rollen

**Config-Datenbank für pgAdmin:** Eine eigene, leere Datenbank, die dem User aus
`pgadmin-configdb` gehört. pgAdmin legt die Tabellen beim ersten Start selbst an. Mit
CloudNativePG reicht ein eigener kleiner Cluster. Dessen Secret `<cluster>-app` hat schon
einen Key `uri` und kann direkt als `configDatabase.uriSecret` dienen:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: pgadmin-db
spec:
  instances: 2
  storage: { size: 1Gi }
  bootstrap:
    initdb: { database: pgadmin, owner: pgadmin }
# -> configDatabase.uriSecret: { name: pgadmin-db-app, key: uri }
```

**Rollen in der Ziel-Datenbank:** Sie müssen dort existieren, wo die Server aus
`serverGroups` hinzeigen. Mit CloudNativePG zum Beispiel:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
spec:
  managed:
    roles:
      - name: db_readonly
        login: true
        inRoles: [pg_read_all_data]
        passwordSecret: { name: db-readonly-password }   # type kubernetes.io/basic-auth
      - name: db_write
        login: true
        inRoles: [pg_read_all_data, pg_write_all_data]
        passwordSecret: { name: db-write-password }
```

Ohne Operator: siehe `db-init/roles.sql`, aber ohne hardcodierte Passwörter.

## Bekannte Einschränkungen

- **Ein Replica:** Die Sessions liegen auf der lokalen Platte des Pods. Mehr Replicas
  bräuchten Sticky Sessions am Gateway. Ein Pod-Neustart beendet nur die Sessions, keine Daten.
- **Rechteausweitung über die Befehle:** Die Befehle in `SERVER_PASSEXEC_COMMANDS` kann
  jeder pgAdmin-User für einen *selbst angelegten* Server auswählen. Ein readonly-User
  könnte sich so einen Server mit `db_write` anlegen. Schließen lässt sich das mit einem
  Script statt `cat`. Es prüft anhand von `PGADMIN_PASSEXEC_PGADMIN_USER` (z. B. über
  Vault mit Policies pro Gruppe), ob der User das Passwort bekommen darf. Am besten
  liefert Vault dabei gleich kurzlebige Zugangsdaten (Database Secrets Engine).

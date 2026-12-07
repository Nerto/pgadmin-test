resource "keycloak_realm" "demo" {
  realm        = "demo"
  enabled      = true
  display_name = "Demo"
}

resource "keycloak_openid_client" "pgadmin" {
  realm_id      = keycloak_realm.demo.id
  client_id     = "pgadmin"
  name          = "pgAdmin"
  enabled       = true
  access_type   = "CONFIDENTIAL"
  client_secret = var.pgadmin_client_secret

  standard_flow_enabled        = true
  direct_access_grants_enabled = false

  root_url            = var.pgadmin_url
  valid_redirect_uris = ["${var.pgadmin_url}/oauth2/authorize"]
  web_origins         = [var.pgadmin_url]

  valid_post_logout_redirect_uris = ["${var.pgadmin_url}/*"]
}

resource "keycloak_user" "demo" {
  realm_id       = keycloak_realm.demo.id
  username       = "demo"
  enabled        = true
  email          = "demo@example.com"
  email_verified = true
  first_name     = "Demo"
  last_name      = "User"

  initial_password {
    value     = var.demo_user_password
    temporary = false
  }
}

locals {
  users = {
    alice = { first_name = "Alice", last_name = "Admin", password = "alice123", groups = ["pgadmin-write"] }
    bob   = { first_name = "Bob", last_name = "Builder", password = "bob123", groups = ["pgadmin-readonly"] }
    carol = { first_name = "Carol", last_name = "Tester", password = "carol123", groups = ["pgadmin-readonly"] }
    dave  = { first_name = "Dave", last_name = "Developer", password = "dave123", groups = ["pgadmin-write"] }
  }

  # Must match the server group names of the shared servers in ../pgadmin-servers.json
  pgadmin_groups = ["pgadmin-readonly", "pgadmin-write"]

  # demo user is managed separately and gets read-only access
  user_groups = merge(
    { (keycloak_user.demo.username) = ["pgadmin-readonly"] },
    { for name, u in local.users : name => u.groups },
  )
}

resource "keycloak_user" "users" {
  for_each = local.users

  realm_id       = keycloak_realm.demo.id
  username       = each.key
  enabled        = true
  email          = "${each.key}@example.com"
  email_verified = true
  first_name     = each.value.first_name
  last_name      = each.value.last_name

  initial_password {
    value     = each.value.password
    temporary = false
  }
}

resource "keycloak_group" "pgadmin" {
  for_each = toset(local.pgadmin_groups)

  realm_id = keycloak_realm.demo.id
  name     = each.key
}

resource "keycloak_group_memberships" "pgadmin" {
  for_each = keycloak_group.pgadmin

  realm_id = keycloak_realm.demo.id
  group_id = each.value.id
  members  = [for name, u in local.user_groups : name if contains(u, each.key)]
}

# Adds a "groups" claim (e.g. ["pgadmin-write"]) to tokens and userinfo for pgAdmin
resource "keycloak_openid_group_membership_protocol_mapper" "pgadmin_groups" {
  realm_id  = keycloak_realm.demo.id
  client_id = keycloak_openid_client.pgadmin.id
  name      = "groups"

  claim_name          = "groups"
  full_path           = false
  add_to_id_token     = true
  add_to_access_token = true
  add_to_userinfo     = true
}


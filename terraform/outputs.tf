output "issuer" {
  value = "${var.keycloak_url}/realms/${keycloak_realm.demo.realm}"
}

output "pgadmin_client_id" {
  value = keycloak_openid_client.pgadmin.client_id
}

output "users" {
  value = keys(keycloak_user.users)
}

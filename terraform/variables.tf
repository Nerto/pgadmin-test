variable "keycloak_url" {
  type    = string
  default = "http://localhost:8080"
}

variable "keycloak_admin_username" {
  type    = string
  default = "admin"
}

variable "keycloak_admin_password" {
  type      = string
  sensitive = true
}

variable "pgadmin_client_secret" {
  type      = string
  sensitive = true
}

variable "pgadmin_url" {
  type    = string
  default = "http://localhost:5050"
}

variable "demo_user_password" {
  type      = string
  sensitive = true
  default   = "changeme"
}

import os

AUTHENTICATION_SOURCES = ['oauth2', 'internal']
OAUTH2_AUTO_CREATE_USER = True

# Browser redirects go to localhost:8080, server-to-server calls go to keycloak:8080.
OAUTH2_CONFIG = [{
    'OAUTH2_NAME': 'keycloak',
    'OAUTH2_DISPLAY_NAME': 'Keycloak',
    'OAUTH2_CLIENT_ID': 'pgadmin',
    'OAUTH2_CLIENT_SECRET': os.environ['PGADMIN_OIDC_CLIENT_SECRET'],
    'OAUTH2_SERVER_METADATA_URL': 'http://keycloak:8080/realms/demo/.well-known/openid-configuration',
    'OAUTH2_TOKEN_URL': 'http://keycloak:8080/realms/demo/protocol/openid-connect/token',
    'OAUTH2_AUTHORIZATION_URL': 'http://localhost:8080/realms/demo/protocol/openid-connect/auth',
    'OAUTH2_API_BASE_URL': 'http://keycloak:8080/realms/demo/protocol/openid-connect/',
    'OAUTH2_USERINFO_ENDPOINT': 'userinfo',
    'OAUTH2_SCOPE': 'openid email profile',
    'OAUTH2_USERNAME_CLAIM': 'email',
    'OAUTH2_ICON': 'fa-key',
    'OAUTH2_BUTTON_COLOR': '#4d5cbc',
    # Only members of one of these Keycloak groups may log in
    'OAUTH2_ADDITIONAL_CLAIMS': {
        'groups': ['pgadmin-readonly', 'pgadmin-write'],
    },
    # Shared servers are only visible if their server group name is in this claim
    'OAUTH2_SERVER_GROUP_CLAIM': 'groups',
}]

# Named commands referenced by "PasswordExecCommand" in pgadmin-servers.json
# (PoC: passwords hardcoded)
SERVER_PASSEXEC_COMMANDS = {
    'db_readonly': ['echo', 'readonly123'],
    'db_write': ['echo', 'write123'],
}

# PoC: don't ask users to set a master password for saved server passwords
MASTER_PASSWORD_REQUIRED = False

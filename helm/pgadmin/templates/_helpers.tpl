{{- define "pgadmin.fullname" -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "pgadmin.labels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "pgadmin.dbCredentialsPath" -}}/run/secrets/pgadmin-db{{- end -}}
{{- define "pgadmin.configDbPath" -}}/run/secrets/pgadmin-configdb{{- end -}}
{{- define "pgadmin.adminPath" -}}/run/secrets/pgadmin-admin{{- end -}}

{{/* servers.json for setup.py load-servers, owned by the admin user */}}
{{- define "pgadmin.serversJson" -}}
{{- $servers := dict -}}
{{- $i := 0 -}}
{{- range $group := .Values.serverGroups -}}
{{- range $s := $group.servers -}}
{{- $i = add1 $i -}}
{{- $_ := set $servers (toString $i) (dict
      "Name" $s.name
      "Group" $group.name
      "Shared" true
      "Host" $s.host
      "Port" ($s.port | int)
      "MaintenanceDB" $s.maintenanceDB
      "Username" $s.username
      "SharedUsername" $s.username
      "PasswordExecCommand" $s.passwordKey
      "SSLMode" ($s.sslMode | default "prefer")) -}}
{{- end -}}
{{- end -}}
{{- dict "Servers" $servers | toPrettyJson -}}
{{- end -}}

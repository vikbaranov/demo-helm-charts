{{- define "app.fullname" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "app.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: server
{{- end -}}

{{- define "app.commonLabels" -}}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{- define "app.labels" -}}
{{ include "app.selectorLabels" . }}
{{ include "app.commonLabels" . }}
{{- end -}}

{{- define "app.migrationsLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: migrations
{{ include "app.commonLabels" . }}
{{- end -}}

{{- define "app.registry" -}}
{{- required "global.ecrRegistry is required" .Values.global.ecrRegistry -}}
{{- end -}}

{{- define "app.image" -}}
{{- $name := required "image.name is required" .Values.image.name -}}
{{- $digest := required "image.digest is required" .Values.image.digest -}}
{{- printf "%s/%s@%s" (include "app.registry" .) $name $digest -}}
{{- end -}}

{{- define "app.migrationsImage" -}}
{{- $name := required "migrations.image.name is required" .Values.migrations.image.name -}}
{{- $digest := required "migrations.image.digest is required when migrations.enabled" .Values.migrations.image.digest -}}
{{- printf "%s/%s@%s" (include "app.registry" .) $name $digest -}}
{{- end -}}

{{- define "app.secretName" -}}
{{- default (include "app.fullname" .) .Values.envFromSecret -}}
{{- end -}}

{{- define "app.podSecurityContext" -}}
runAsNonRoot: true
runAsUser: 65532
seccompProfile:
  type: RuntimeDefault
{{- end -}}

{{- define "app.containerSecurityContext" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities:
  drop:
    - ALL
{{- end -}}

{{- define "app.envFrom" -}}
- secretRef:
    name: {{ include "app.secretName" . }}
{{- end -}}

{{- define "app.tmpVolume" -}}
- name: tmp
  emptyDir: {}
{{- end -}}

{{- define "app.tmpMount" -}}
- name: tmp
  mountPath: /tmp
{{- end -}}

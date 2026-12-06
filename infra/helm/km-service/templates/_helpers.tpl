{{- define "km-service.name" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "km-service.labels" -}}
app.kubernetes.io/name: {{ include "km-service.name" . }}
app.kubernetes.io/part-of: kestrelmoor-retail
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}

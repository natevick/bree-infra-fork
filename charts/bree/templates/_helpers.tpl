{{- define "bree.svc" -}}{{ .Release.Namespace }}.svc.cluster.local{{- end -}}
{{- define "bree.coreUrl" -}}http://bree-core.{{ include "bree.svc" . }}{{- end -}}
{{- define "bree.securePod" -}}
runAsNonRoot: true
runAsUser: 65532
runAsGroup: 65532
fsGroup: 65532
{{- end -}}
{{- define "bree.secureContainer" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities: {drop: ["ALL"]}
{{- end -}}
{{- define "bree.placement" -}}
{{- with .Values.placement.nodeSelector }}
nodeSelector:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- with .Values.placement.tolerations }}
tolerations:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end -}}

{{/* The image of every container, pinned by the digest of its multi-arch index (amd64, arm64). */}}
{{- define "coupee.image" -}}
ghcr.io/beffroi-auth/beffroi:0.1@sha256:1bb1f1d81bdfc7fb47dcec05daea2bd4dba1b24af979d5dc9eafc1ac42b9e07a
{{- end -}}

{{- define "coupee.labels" -}}
app.kubernetes.io/name: coupee
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{- define "coupee.selectorLabels" -}}
app.kubernetes.io/name: coupee
app.kubernetes.io/component: {{ . }}
{{- end -}}

{{/*
What the pods of the server and of the worker share: uid 33, the image runs as www-data; and the node. The volume of
the keys is ReadWriteOnce, which attaches to one node: each pod requires a pod of Coupée on its node, the first one
matching its own term and landing anywhere.
*/}}
{{- define "coupee.podSpec" -}}
securityContext:
  runAsNonRoot: true
  runAsUser: 33
  runAsGroup: 33
  fsGroup: 33
  fsGroupChangePolicy: OnRootMismatch
  seccompProfile: { type: RuntimeDefault }
affinity:
  podAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      - labelSelector:
          matchLabels: { app.kubernetes.io/name: coupee }
        topologyKey: kubernetes.io/hostname
enableServiceLinks: false
{{- end -}}

{{/*
The frankenphp binary carries the file capability cap_net_bind_service: without it in the bounding set, the kernel
refuses to execute it at all, whatever port it listens on.
*/}}
{{- define "coupee.containerSecurityContext" -}}
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities: { drop: [ALL], add: [NET_BIND_SERVICE] }
{{- end -}}

{{/*
The ConfigMap, the connection of the runtime role and, with "owner", the one of the role that owns the tables
(CloudNativePG writes coupee-db-app). Called with (dict "owner" true|false).
*/}}
{{- define "coupee.env" -}}
envFrom:
  - configMapRef: { name: coupee-env }
env:
  - name: DB_RUNTIME_USER
    valueFrom: { secretKeyRef: { name: coupee-db-runtime, key: username } }
  - name: DB_RUNTIME_PASSWORD
    valueFrom: { secretKeyRef: { name: coupee-db-runtime, key: password } }
  - name: DATABASE_URL
    value: postgresql://$(DB_RUNTIME_USER):$(DB_RUNTIME_PASSWORD)@coupee-db-rw:5432/beffroi?serverVersion=16&charset=utf8
  {{- if .owner }}
  - name: DB_OWNER_USER
    valueFrom: { secretKeyRef: { name: coupee-db-app, key: username } }
  - name: DB_OWNER_PASSWORD
    valueFrom: { secretKeyRef: { name: coupee-db-app, key: password } }
  - name: BEFFROI_MIGRATIONS_DATABASE_URL
    value: postgresql://$(DB_OWNER_USER):$(DB_OWNER_PASSWORD)@coupee-db-rw:5432/beffroi?serverVersion=16&charset=utf8
  {{- end }}
{{- end -}}

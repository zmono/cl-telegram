# Kubernetes Deployment

Deploy your Telegram bot to Kubernetes with health probes, secrets, and auto-scaling.

## Manifests

### Namespace

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: telegram-bot
```

### Secret

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: telegram-bot-secrets
  namespace: telegram-bot
type: Opaque
stringData:
  bot-token: "YOUR_BOT_TOKEN"
  webhook-secret: "YOUR_WEBHOOK_SECRET"
```

Apply with kubectl:

```bash
kubectl create secret generic telegram-bot-secrets \
  --namespace telegram-bot \
  --from-literal=bot-token="YOUR_TOKEN" \
  --from-literal=webhook-secret="YOUR_SECRET"
```

### ConfigMap

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: telegram-bot-config
  namespace: telegram-bot
data:
  RATE_LIMIT: "30"
  LOG_LEVEL: "info"
  HEALTH_PORT: "8080"
```

### Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: telegram-bot
  namespace: telegram-bot
  labels:
    app: telegram-bot
spec:
  replicas: 1  # Only 1 for polling mode
  selector:
    matchLabels:
      app: telegram-bot
  template:
    metadata:
      labels:
        app: telegram-bot
    spec:
      containers:
      - name: bot
        image: your-registry/telegram-bot:latest
        ports:
        - containerPort: 8080
          name: health
        - containerPort: 8443
          name: webhook
        env:
        - name: TELEGRAM_BOT_TOKEN
          valueFrom:
            secretKeyRef:
              name: telegram-bot-secrets
              key: bot-token
        - name: WEBHOOK_SECRET
          valueFrom:
            secretKeyRef:
              name: telegram-bot-secrets
              key: webhook-secret
        envFrom:
        - configMapRef:
            name: telegram-bot-config
        resources:
          requests:
            memory: "128Mi"
            cpu: "100m"
          limits:
            memory: "256Mi"
            cpu: "500m"
        livenessProbe:
          httpGet:
            path: /live
            port: health
          initialDelaySeconds: 10
          periodSeconds: 30
          timeoutSeconds: 5
          failureThreshold: 3
        readinessProbe:
          httpGet:
            path: /ready
            port: health
          initialDelaySeconds: 5
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
        volumeMounts:
        - name: data
          mountPath: /data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: telegram-bot-pvc
      terminationGracePeriodSeconds: 30
```

### PersistentVolumeClaim

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: telegram-bot-pvc
  namespace: telegram-bot
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
```

### Service

```yaml
apiVersion: v1
kind: Service
metadata:
  name: telegram-bot
  namespace: telegram-bot
spec:
  selector:
    app: telegram-bot
  ports:
  - name: health
    port: 8080
    targetPort: 8080
  - name: webhook
    port: 8443
    targetPort: 8443
```

### Ingress (for webhooks)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: telegram-bot-ingress
  namespace: telegram-bot
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  tls:
  - hosts:
    - bot.yourdomain.com
    secretName: telegram-bot-tls
  rules:
  - host: bot.yourdomain.com
    http:
      paths:
      - path: /webhook
        pathType: Prefix
        backend:
          service:
            name: telegram-bot
            port:
              number: 8443
```

## Kustomize

Organize with kustomize:

```
k8s/
├── base/
│   ├── kustomization.yaml
│   ├── deployment.yaml
│   ├── service.yaml
│   └── configmap.yaml
└── overlays/
    ├── production/
    │   ├── kustomization.yaml
    │   └── patches/
    │       └── replicas.yaml
    └── staging/
        └── kustomization.yaml
```

`base/kustomization.yaml`:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
- deployment.yaml
- service.yaml
- configmap.yaml
```

`overlays/production/kustomization.yaml`:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: telegram-bot-prod

bases:
- ../../base

patchesStrategicMerge:
- patches/replicas.yaml

configMapGenerator:
- name: telegram-bot-config
  behavior: merge
  literals:
  - LOG_LEVEL=warn
```

## Health Probes

The TG library provides Kubernetes-compatible probes:

```lisp
;; In your run.lisp
(defvar *health-app*
  (clack:clackup
    (lambda (env)
      (let ((path (getf env :path-info)))
        (cond
          ((string= path "/live")
           (funcall (tg.api:make-probe-handler *ctx* :liveness) env))
          ((string= path "/ready")
           (funcall (tg.api:make-probe-handler *ctx* :readiness) env))
          ((string= path "/health")
           (funcall (tg.api:make-health-handler *ctx*) env))
          (t '(404 nil ("Not Found"))))))
    :server :hunchentoot
    :port 8080))
```

Probe behavior:

| Probe | Checks | Failure Action |
|-------|--------|----------------|
| `/live` | Process is running | Restart pod |
| `/ready` | Telegram API reachable | Remove from service |
| `/health` | Full status | N/A (for operators) |

## Scaling

### Polling Mode

Only one replica can poll for updates:

```yaml
replicas: 1
```

### Webhook Mode

Multiple replicas can receive webhooks:

```yaml
replicas: 3

# Add HPA
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: telegram-bot-hpa
  namespace: telegram-bot
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: telegram-bot
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
```

## Pod Disruption Budget

Ensure availability during updates:

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: telegram-bot-pdb
  namespace: telegram-bot
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: telegram-bot
```

## Network Policies

Restrict traffic:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: telegram-bot-network
  namespace: telegram-bot
spec:
  podSelector:
    matchLabels:
      app: telegram-bot
  policyTypes:
  - Ingress
  - Egress
  ingress:
  # From ingress controller only
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - port: 8443
  # Health checks from cluster
  - from:
    - podSelector: {}
    ports:
    - port: 8080
  egress:
  # Telegram API
  - to:
    - ipBlock:
        cidr: 149.154.160.0/20
    ports:
    - port: 443
  - to:
    - ipBlock:
        cidr: 91.108.4.0/22
    ports:
    - port: 443
  # DNS
  - to:
    - namespaceSelector: {}
    ports:
    - port: 53
      protocol: UDP
```

## Deployment Commands

```bash
# Apply all manifests
kubectl apply -k k8s/overlays/production

# Check status
kubectl -n telegram-bot get pods

# View logs
kubectl -n telegram-bot logs -f deployment/telegram-bot

# Port-forward for debugging
kubectl -n telegram-bot port-forward svc/telegram-bot 8080:8080

# Check health
curl http://localhost:8080/health

# Rolling restart
kubectl -n telegram-bot rollout restart deployment/telegram-bot

# Rollback
kubectl -n telegram-bot rollout undo deployment/telegram-bot
```

## Monitoring

### ServiceMonitor (Prometheus)

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: telegram-bot
  namespace: telegram-bot
spec:
  selector:
    matchLabels:
      app: telegram-bot
  endpoints:
  - port: health
    path: /metrics
    interval: 30s
```

### Alerts

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: telegram-bot-alerts
  namespace: telegram-bot
spec:
  groups:
  - name: telegram-bot
    rules:
    - alert: TelegramBotDown
      expr: up{job="telegram-bot"} == 0
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Telegram bot is down"
    - alert: TelegramBotHighErrorRate
      expr: rate(tg_requests_errors_total[5m]) > 0.1
      for: 5m
      labels:
        severity: warning
```

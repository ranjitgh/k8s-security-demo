# Kubernetes Security Demo - YAML Files

Complete walkthrough files for the **Kubernetes Security: RBAC, Network Policies, Secrets Management** tutorial.

## 📁 Repository Structure

```
k8s-security-demo/
├── rbac/
│   ├── role-dev.yaml                    # Developer role (namespace-scoped)
│   ├── rolebinding-dev.yaml             # Bind users to developer role
│   └── clusterrole-readonly.yaml        # Security auditor (cluster-wide read-only)
│
├── network-policies/
│   ├── deny-all.yaml                    # Default deny all traffic (APPLY FIRST!)
│   ├── allow-frontend-backend.yaml      # Allow frontend → backend
│   ├── allow-backend-db.yaml            # Allow backend → database
│   └── allow-external-frontend.yaml     # Allow external → frontend
│
├── secrets/
│   ├── encryption-config.yaml           # Encryption at rest configuration
│   ├── secret-store.yaml                # External Secrets Operator config
│   ├── external-secret.yaml             # Sync secrets from AWS/Vault/Azure
│   └── sealed-secret-example.yaml       # GitOps-friendly sealed secrets
│
└── README.md                             # This file
```

---

## 🚀 Quick Start

### Prerequisites

```bash
# Verify you have a Kubernetes cluster
kubectl cluster-info

# Check your current context
kubectl config current-context

# Create namespaces for testing
kubectl create namespace dev
kubectl create namespace production
```

---

## 🔐 1. RBAC (Role-Based Access Control)

### Step 1: Apply Developer Role

```bash
# Create the developer role in 'dev' namespace
kubectl apply -f rbac/role-dev.yaml

# Verify role was created
kubectl get role -n dev
kubectl describe role developer -n dev
```

### Step 2: Create RoleBinding

```bash
# Bind users/groups to the role
kubectl apply -f rbac/rolebinding-dev.yaml

# Verify binding
kubectl get rolebinding -n dev
kubectl describe rolebinding developer-binding -n dev
```

### Step 3: Test RBAC Permissions

```bash
# Check if a user can perform actions (impersonation)
kubectl auth can-i create pods --namespace=dev --as=john@company.com
# Output: yes

kubectl auth can-i create pods --namespace=production --as=john@company.com
# Output: no (user only has access to dev namespace!)

# List all permissions for current user
kubectl auth can-i --list
```

### Step 4: Apply ClusterRole (Read-Only Auditor)

```bash
# Create cluster-wide read-only role
kubectl apply -f rbac/clusterrole-readonly.yaml

# Verify
kubectl get clusterrole security-auditor
kubectl get clusterrolebinding security-auditor-binding
```

### RBAC Best Practices

✅ **DO:**
- Follow principle of least privilege
- Use namespace-scoped Roles instead of ClusterRoles when possible
- Create dedicated service accounts per application
- Regularly audit permissions with `kubectl auth can-i`

❌ **DON'T:**
- Use cluster-admin for everything
- Give wildcard (*) permissions unnecessarily
- Use default service accounts for applications

---

## 🌐 2. Network Policies

**IMPORTANT:** Network Policies require a CNI plugin that supports them:
- ✅ **Supported:** Calico, Cilium, Weave Net, Canal
- ❌ **NOT Supported:** Flannel (without additional plugins)

### Step 1: Verify CNI Support

```bash
# Check which CNI you're using
kubectl get pods -n kube-system | grep -E 'calico|cilium|weave' - Linux
kubectl get pods -n kube-system | findstr "calico cilium weave" - Windows

# If using kind or minikube, you may need to enable Calico
# kind: Already includes Calico
# minikube: minikube start --cni=calico
```

### Step 2: Apply Default Deny (CRITICAL!)

```bash
# ⚠️ APPLY THIS FIRST! Blocks all traffic by default
kubectl apply -f network-policies/deny-all.yaml

# Verify - your pods may lose connectivity (this is expected!)
kubectl get networkpolicies -n production
```

### Step 3: Allow Specific Traffic

```bash
# Allow frontend → backend
kubectl apply -f network-policies/allow-frontend-backend.yaml

# Allow backend → database
kubectl apply -f network-policies/allow-backend-db.yaml

# Allow external → frontend
kubectl apply -f network-policies/allow-external-frontend.yaml

# View all policies
kubectl get networkpolicies -n production
kubectl describe networkpolicy allow-frontend-to-backend -n production
```

### Step 4: Test Network Policies

```bash
# Create test pods (assumes you have frontend, backend, database pods)
kubectl run frontend --image=nginx --labels="app=frontend,tier=web" -n production
kubectl run backend --image=nginx --labels="app=backend,tier=api" -n production
kubectl run database --image=nginx --labels="app=database,tier=data" -n production

# Test: frontend should reach backend ✅
kubectl exec -it frontend -n production -- curl backend:80
# Should work!

# Test: frontend should NOT reach database ❌
kubectl exec -it frontend -n production -- curl database:80
# Should timeout or fail!

# Test: backend should reach database ✅
kubectl exec -it backend -n production -- curl database:80
# Should work!
```

### Network Policy Debugging

```bash
# If connections fail unexpectedly, check:

# 1. Verify policy is applied
kubectl get networkpolicies -n production

# 2. Check pod labels match policy selectors
kubectl get pods -n production --show-labels

# 3. Describe the policy to see details
kubectl describe networkpolicy <policy-name> -n production

# 4. Check CNI logs (example for Calico)
kubectl logs -n kube-system -l k8s-app=calico-node
```

### Network Policy Best Practices

✅ **DO:**
- Always start with default deny
- Use namespace isolation for multi-tenancy
- Test policies in staging first
- Document your network architecture
- Use visualization tools (Cilium Hubble, Calico UI)

❌ **DON'T:**
- Leave the default "allow all" policy in production
- Forget to allow DNS traffic (kube-dns)
- Use wildcards unless necessary
- Apply policies without testing

---

## 🔒 3. Secrets Management

### Option A: Encryption at Rest (Minimum Security)

**⚠️ WARNING:** This requires API server configuration. Only for advanced users.

```bash
# 1. Generate encryption key
head -c 32 /dev/urandom | base64

# 2. Edit secrets/encryption-config.yaml and replace <YOUR_BASE64_ENCODED_32_BYTE_KEY>

# 3. Copy to API server (requires cluster admin access)
# sudo cp secrets/encryption-config.yaml /etc/kubernetes/enc/config.yaml

# 4. Add flag to kube-apiserver manifest
# Edit /etc/kubernetes/manifests/kube-apiserver.yaml:
# --encryption-provider-config=/etc/kubernetes/enc/config.yaml

# 5. API server will restart automatically

# 6. Encrypt existing secrets
kubectl get secrets --all-namespaces -o json | kubectl replace -f -

# 7. Verify encryption
ETCDCTL_API=3 etcdctl get /registry/secrets/default/test-secret | hexdump -C
# Should show encrypted data, not plaintext
```

### Option B: External Secrets Operator (RECOMMENDED)

#### Step 1: Install External Secrets Operator

```bash
# Add Helm repository
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

# Install External Secrets Operator
helm install external-secrets \
  external-secrets/external-secrets \
  -n external-secrets-system \
  --create-namespace

# Verify installation
kubectl get pods -n external-secrets-system
```

#### Step 2: Configure Secret Store

```bash
# For AWS Secrets Manager:
# 1. Create IAM role with secretsmanager:GetSecretValue permission
# 2. Attach role to service account (IRSA)
# 3. Apply SecretStore

kubectl apply -f secrets/secret-store.yaml

# Verify
kubectl get secretstore -n production
kubectl describe secretstore aws-secrets-manager -n production
```

#### Step 3: Create External Secret

```bash
# First, create a secret in AWS Secrets Manager:
# aws secretsmanager create-secret \
#   --name prod/database/credentials \
#   --secret-string '{"username":"admin","password":"supersecret","host":"db.example.com","port":"5432"}'

# Apply ExternalSecret
kubectl apply -f secrets/external-secret.yaml

# Check sync status
kubectl get externalsecrets -n production
# NAME             STORE                  REFRESH INTERVAL   STATUS
# db-credentials   aws-secrets-manager    1h                 SecretSynced

# Verify K8s secret was created
kubectl get secret db-credentials -n production
kubectl get secret db-credentials -n production -o yaml
```

#### Step 4: Use Secret in Pod

```bash
# Example pod using the synced secret
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: production
spec:
  containers:
  - name: app
    image: nginx
    env:
    - name: DB_USERNAME
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: username
    - name: DB_PASSWORD
      valueFrom:
        secretKeyRef:
          name: db-credentials
          key: password
EOF

# Verify environment variables
kubectl exec -it app -n production -- env | grep DB
```

### Option C: Sealed Secrets (GitOps-Friendly)

```bash
# 1. Install Sealed Secrets controller
kubectl apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/controller.yaml

# 2. Install kubeseal CLI
# macOS: brew install kubeseal
# Linux: wget https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/kubeseal-linux-amd64
# Windows: Download from GitHub releases

# 3. Create a regular secret (don't commit!)
kubectl create secret generic mysecret \
  --from-literal=password=SuperSecret123 \
  --dry-run=client -o yaml > mysecret.yaml

# 4. Seal it (encrypt)
kubeseal -f mysecret.yaml -w mysealedsecret.yaml

# 5. Now you can safely commit mysealedsecret.yaml to Git!
git add mysealedsecret.yaml
git commit -m "Add sealed secret"

# 6. Apply sealed secret to cluster
kubectl apply -f mysealedsecret.yaml

# 7. Controller creates the real secret
kubectl get secret mysecret -o yaml
```

### Secrets Best Practices

✅ **DO:**
- Use external secret managers (Vault, AWS, Azure) in production
- Enable encryption at rest (minimum!)
- Rotate secrets regularly (automate it!)
- Use short-lived credentials when possible
- Scan repos for leaked secrets (git-secrets, truffleHog)
- Mount secrets as files, not environment variables (when possible)

❌ **DON'T:**
- Commit secrets to Git (even encrypted, prefer external providers)
- Use ConfigMaps for sensitive data
- Share secrets across namespaces
- Log secret values
- Give everyone kubectl access to secrets

---

## 🛡️ Security Checklist

Use this checklist to audit your cluster:

### RBAC Audit
```bash
# ✅ No anonymous access
kubectl get clusterrolebindings -o json | jq '.items[] | select(.subjects[]?.name=="system:anonymous")'
# Should return nothing

# ✅ Limited cluster-admin usage
kubectl get clusterrolebindings -o json | jq '.items[] | select(.roleRef.name=="cluster-admin")'
# Review carefully - should be minimal

# ✅ Service accounts per app
kubectl get serviceaccounts --all-namespaces | grep default
# Minimize usage of 'default' service account
```

### Network Policies Audit
```bash
# ✅ Policies exist
kubectl get networkpolicies --all-namespaces
# Should have policies in production namespaces

# ✅ Default deny is applied
kubectl get networkpolicy default-deny-all -n production
# Should exist

# ✅ CNI supports policies
kubectl get pods -n kube-system | grep -E 'calico|cilium'
# Should see CNI pods
```

### Secrets Audit
```bash
# ✅ No secrets in default namespace
kubectl get secrets -n default
# Should be minimal

# ✅ Encryption enabled
# Check API server logs for encryption provider

# ✅ External secrets used
kubectl get externalsecrets --all-namespaces
# Should see ExternalSecrets for sensitive data
```

---

## 🔧 Troubleshooting

### RBAC Issues

**Problem:** User can't perform action
```bash
# Check permissions
kubectl auth can-i <verb> <resource> --namespace=<ns> --as=<user>

# List all permissions
kubectl auth can-i --list --as=<user>

# Check role binding
kubectl get rolebindings -n <namespace> -o yaml
```

### Network Policy Issues

**Problem:** Pods can't communicate
```bash
# 1. Verify labels match
kubectl get pods -n production --show-labels

# 2. Check policy allows the traffic
kubectl describe networkpolicy <name> -n production

# 3. Test DNS (common issue)
kubectl exec -it <pod> -n production -- nslookup kubernetes.default

# 4. Check CNI logs
kubectl logs -n kube-system -l k8s-app=calico-node --tail=50
```

### External Secrets Issues

**Problem:** Secret not syncing
```bash
# Check ExternalSecret status
kubectl describe externalsecret <name> -n production

# Check operator logs
kubectl logs -n external-secrets-system -l app.kubernetes.io/name=external-secrets

# Verify SecretStore connection
kubectl get secretstore -n production
kubectl describe secretstore <name> -n production

# Test provider credentials
# For AWS: aws secretsmanager get-secret-value --secret-id <key>
```

---

## 📚 Additional Resources

### Official Documentation
- [Kubernetes RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Secrets Management](https://kubernetes.io/docs/concepts/configuration/secret/)
- [External Secrets Operator](https://external-secrets.io/)

### Security Tools
- [kube-bench](https://github.com/aquasecurity/kube-bench) - CIS Kubernetes Benchmark
- [Falco](https://falco.org/) - Runtime security monitoring
- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/) - Policy enforcement
- [Trivy](https://github.com/aquasecurity/trivy) - Vulnerability scanner

### Learning Resources
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)
- [OWASP Kubernetes Top 10](https://owasp.org/www-project-kubernetes-top-ten/)
- [NSA Kubernetes Hardening Guide](https://www.nsa.gov/Press-Room/News-Highlights/Article/Article/2716980/)

---

## 💡 Pro Tips

1. **Start Small:** Apply these to one namespace first, test thoroughly, then expand
2. **Document Everything:** Keep track of why each policy exists
3. **Automate Testing:** Use CI/CD to test RBAC and network policies
4. **Monitor Changes:** Set up alerts for RBAC changes, secret access
5. **Regular Audits:** Schedule monthly security audits
6. **Defense in Depth:** Use all three pillars together for maximum security

---

## 🆘 Getting Help

If you encounter issues:

1. Check the troubleshooting section above
2. Review Kubernetes events: `kubectl get events -n <namespace> --sort-by='.lastTimestamp'`
3. Check pod logs: `kubectl logs <pod> -n <namespace>`
4. Describe resources: `kubectl describe <resource> <name> -n <namespace>`

---

## 📝 License

These example files are provided as-is for educational purposes.
Always test in a non-production environment first!

---

**🎬 Companion Video:** [Kubernetes Security Tutorial - RBAC, Network Policies, Secrets Management]

**📧 Questions?** Open an issue on GitHub or leave a comment on the video!

---

**🚀 Ready to Secure Your Cluster!**

Start with RBAC → Add Network Policies → Implement Secrets Management → Audit Regularly

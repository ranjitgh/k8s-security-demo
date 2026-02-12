#!/bin/bash
# Kubernetes Security Demo - Quick Test Script
# This script helps verify your cluster is ready for the tutorial

set -e

echo "🔍 Kubernetes Security Demo - Environment Check"
echo "================================================"
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if kubectl is installed
echo "1️⃣  Checking kubectl..."
if command -v kubectl &> /dev/null; then
    KUBECTL_VERSION=$(kubectl version --client --short 2>/dev/null || kubectl version --client 2>/dev/null | head -n1)
    echo -e "${GREEN}✅ kubectl is installed: $KUBECTL_VERSION${NC}"
else
    echo -e "${RED}❌ kubectl is not installed${NC}"
    echo "   Install from: https://kubernetes.io/docs/tasks/tools/"
    exit 1
fi

# Check cluster connection
echo ""
echo "2️⃣  Checking cluster connection..."
if kubectl cluster-info &> /dev/null; then
    CLUSTER_INFO=$(kubectl cluster-info | head -n1)
    echo -e "${GREEN}✅ Connected to cluster${NC}"
    echo "   $CLUSTER_INFO"
else
    echo -e "${RED}❌ Cannot connect to cluster${NC}"
    echo "   Run: kubectl cluster-info"
    exit 1
fi

# Check current context
echo ""
echo "3️⃣  Current context..."
CURRENT_CONTEXT=$(kubectl config current-context)
echo -e "${YELLOW}📍 Context: $CURRENT_CONTEXT${NC}"

# Check CNI for Network Policies
echo ""
echo "4️⃣  Checking CNI plugin (for Network Policies)..."
if kubectl get pods -n kube-system -l k8s-app=calico-node &> /dev/null; then
    echo -e "${GREEN}✅ Calico CNI detected${NC}"
elif kubectl get pods -n kube-system -l k8s-app=cilium &> /dev/null; then
    echo -e "${GREEN}✅ Cilium CNI detected${NC}"
elif kubectl get pods -n kube-system -l name=weave-net &> /dev/null; then
    echo -e "${GREEN}✅ Weave Net CNI detected${NC}"
else
    echo -e "${YELLOW}⚠️  CNI plugin detection uncertain${NC}"
    echo "   Network Policies require: Calico, Cilium, or Weave Net"
    echo "   Check with: kubectl get pods -n kube-system"
fi

# Check permissions
echo ""
echo "5️⃣  Checking permissions..."
if kubectl auth can-i create namespace &> /dev/null; then
    echo -e "${GREEN}✅ You have admin permissions${NC}"
else
    echo -e "${YELLOW}⚠️  Limited permissions (may need admin for some demos)${NC}"
fi

# Check if namespaces exist
echo ""
echo "6️⃣  Checking demo namespaces..."
if kubectl get namespace dev &> /dev/null; then
    echo -e "${YELLOW}⚠️  'dev' namespace already exists${NC}"
else
    echo "   Creating 'dev' namespace..."
    kubectl create namespace dev
    echo -e "${GREEN}✅ Created 'dev' namespace${NC}"
fi

if kubectl get namespace production &> /dev/null; then
    echo -e "${YELLOW}⚠️  'production' namespace already exists${NC}"
else
    echo "   Creating 'production' namespace..."
    kubectl create namespace production
    echo -e "${GREEN}✅ Created 'production' namespace${NC}"
fi

# Check helm (for External Secrets)
echo ""
echo "7️⃣  Checking Helm (optional, for External Secrets)..."
if command -v helm &> /dev/null; then
    HELM_VERSION=$(helm version --short)
    echo -e "${GREEN}✅ Helm is installed: $HELM_VERSION${NC}"
else
    echo -e "${YELLOW}⚠️  Helm not installed (needed for External Secrets Operator)${NC}"
    echo "   Install from: https://helm.sh/docs/intro/install/"
fi

# Check kubeseal (for Sealed Secrets)
echo ""
echo "8️⃣  Checking kubeseal (optional, for Sealed Secrets)..."
if command -v kubeseal &> /dev/null; then
    KUBESEAL_VERSION=$(kubeseal --version 2>&1 | head -n1)
    echo -e "${GREEN}✅ kubeseal is installed: $KUBESEAL_VERSION${NC}"
else
    echo -e "${YELLOW}⚠️  kubeseal not installed (needed for Sealed Secrets demo)${NC}"
    echo "   Install from: https://github.com/bitnami-labs/sealed-secrets/releases"
fi

# Summary
echo ""
echo "================================================"
echo "📊 Summary"
echo "================================================"
echo ""
echo "Your cluster is ready for the following demos:"
echo ""
echo -e "${GREEN}✅ RBAC Demo${NC} - Ready to go!"
echo ""

if kubectl get pods -n kube-system -l k8s-app=calico-node &> /dev/null || \
   kubectl get pods -n kube-system -l k8s-app=cilium &> /dev/null || \
   kubectl get pods -n kube-system -l name=weave-net &> /dev/null; then
    echo -e "${GREEN}✅ Network Policies Demo${NC} - Ready to go!"
else
    echo -e "${YELLOW}⚠️  Network Policies Demo${NC} - May need compatible CNI"
fi
echo ""

if command -v helm &> /dev/null; then
    echo -e "${GREEN}✅ External Secrets Demo${NC} - Ready (Helm available)"
else
    echo -e "${YELLOW}⚠️  External Secrets Demo${NC} - Install Helm first"
fi
echo ""

if command -v kubeseal &> /dev/null; then
    echo -e "${GREEN}✅ Sealed Secrets Demo${NC} - Ready (kubeseal available)"
else
    echo -e "${YELLOW}⚠️  Sealed Secrets Demo${NC} - Install kubeseal first"
fi
echo ""

echo "================================================"
echo "🚀 Next Steps:"
echo "================================================"
echo ""
echo "1. Start with RBAC:"
echo "   kubectl apply -f rbac/role-dev.yaml"
echo ""
echo "2. Then Network Policies:"
echo "   kubectl apply -f network-policies/deny-all.yaml"
echo ""
echo "3. Finally Secrets Management:"
echo "   See README.md for detailed instructions"
echo ""
echo "📖 Full guide: cat README.md"
echo ""

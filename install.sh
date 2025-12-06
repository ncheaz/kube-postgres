#!/bin/bash

# PostgreSQL with pgvector Installation Script
# This script deploys PostgreSQL with pgvector extension using Helm

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RELEASE_NAME="postgres"
NAMESPACE="postgres"
HELM_REPO="bitnami"
CHART_NAME="postgresql"
CHART_VERSION="18.1.13"

echo "🚀 Starting PostgreSQL deployment with pgvector..."

# Check prerequisites
echo "📋 Checking prerequisites..."
if ! command -v helm &> /dev/null; then
    echo "❌ Helm is not installed. Please install Helm first."
    exit 1
fi

if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl is not installed. Please install kubectl first."
    exit 1
fi

# Check if kubectl can connect to cluster
if ! kubectl cluster-info &> /dev/null; then
    echo "❌ Cannot connect to Kubernetes cluster. Please check your kubeconfig."
    exit 1
fi

echo "✅ Prerequisites check passed"

# Create namespace if it doesn't exist
echo "🏗️  Creating namespace ${NAMESPACE}..."
if ! kubectl get namespace ${NAMESPACE} &> /dev/null; then
    kubectl create namespace ${NAMESPACE}
    echo "✅ Created namespace ${NAMESPACE}"
else
    echo "✅ Namespace ${NAMESPACE} already exists"
fi

# Add Helm repository if not exists
echo "📦 Adding Bitnami Helm repository..."
if ! helm repo list | grep -q "^${HELM_REPO}"; then
    helm repo add ${HELM_REPO} https://charts.bitnami.com/bitnami
    echo "✅ Added ${HELM_REPO} repository"
else
    echo "✅ ${HELM_REPO} repository already exists"
fi

# Update Helm repositories with error handling
echo "🔄 Updating Helm repositories..."
if helm repo update; then
    echo "✅ Helm repositories updated successfully"
else
    echo "⚠️  Warning: Failed to update Helm repositories, but continuing..."
    echo "   This might be due to network connectivity issues."
    echo "   The installation will proceed with cached repository data."
fi

# Check if release already exists
if helm list -n ${NAMESPACE} | grep -q "^${RELEASE_NAME}"; then
    echo "⚠️  Release '${RELEASE_NAME}' already exists. Checking deployment status..."
    
    # Force cleanup if there are any StatefulSet issues or PVC problems
    echo "🧹 Forcing cleanup to ensure clean installation..."
    helm uninstall ${RELEASE_NAME} -n ${NAMESPACE} --ignore-not-found
    kubectl delete pvc --all -n ${NAMESPACE} --ignore-not-found=true
    kubectl delete statefulset --all -n ${NAMESPACE} --ignore-not-found=true
    echo "✅ Cleaned up existing deployment"
    echo "📦 Installing new release '${RELEASE_NAME}'..."
    UPGRADE_MODE=false
else
    echo "📦 Installing new release '${RELEASE_NAME}'..."
    UPGRADE_MODE=false
fi

# Deploy PostgreSQL with Helm
echo "🚀 Deploying PostgreSQL..."
if [ "$UPGRADE_MODE" = true ]; then
    if helm upgrade ${RELEASE_NAME} ${HELM_REPO}/${CHART_NAME} \
        --version ${CHART_VERSION} \
        --namespace ${NAMESPACE} \
        --values ${SCRIPT_DIR}/values.yaml \
        --wait \
        --timeout 1200s; then
        echo "✅ PostgreSQL upgraded successfully"
    else
        echo "❌ Failed to upgrade PostgreSQL"
        echo "🔍 Diagnosing deployment issues..."
        echo "   Checking pod status..."
        kubectl get pods -n ${NAMESPACE} || echo "   Failed to get pods"
        echo "   Checking events..."
        kubectl get events -n ${NAMESPACE} --sort-by='.lastTimestamp' || echo "   Failed to get events"
        echo "   Checking pvc status..."
        kubectl get pvc -n ${NAMESPACE} || echo "   Failed to get PVCs"
        echo "🔍 Checking available charts..."
        helm search repo ${HELM_REPO}/${CHART_NAME}
        exit 1
    fi
else
    if helm install ${RELEASE_NAME} ${HELM_REPO}/${CHART_NAME} \
        --version ${CHART_VERSION} \
        --namespace ${NAMESPACE} \
        --values ${SCRIPT_DIR}/values.yaml \
        --wait \
        --timeout 1200s; then
        echo "✅ PostgreSQL installed successfully"
    else
        echo "❌ Failed to install PostgreSQL"
        echo "🔍 Diagnosing deployment issues..."
        echo "   Checking pod status..."
        kubectl get pods -n ${NAMESPACE} || echo "   Failed to get pods"
        echo "   Checking events..."
        kubectl get events -n ${NAMESPACE} --sort-by='.lastTimestamp' || echo "   Failed to get events"
        echo "   Checking pvc status..."
        kubectl get pvc -n ${NAMESPACE} || echo "   Failed to get PVCs"
        echo "🔍 Checking available charts..."
        helm search repo ${HELM_REPO}/${CHART_NAME}
        exit 1
    fi
fi

# Wait for PostgreSQL pod to be ready
echo "⏳ Waiting for PostgreSQL pod to be ready..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=postgresql -n ${NAMESPACE} --timeout=300s
echo "✅ PostgreSQL pod is ready"

# Apply ingress
echo "🌐 Applying ingress configuration..."
kubectl apply -f ${SCRIPT_DIR}/ingress.yaml
echo "✅ Ingress applied"

# Wait for ingress to be ready
echo "⏳ Waiting for ingress to be ready..."
sleep 5
echo "✅ Ingress configuration completed"

# Display connection information
echo ""
echo "🎉 PostgreSQL deployment completed successfully!"
echo ""
echo "📋 Connection Information:"
echo "   Host: postgres.local"
echo "   Port: 5432"
echo "   Database: postgres"
echo "   Username: postgres"
echo "   Password: changeme123 (change this in production!)"
echo ""
echo "🔗 Test connection:"
echo "   psql -h postgres.local -U postgres -d postgres"
echo ""
echo "📊 Check deployment status:"
echo "   kubectl get pods -l app.kubernetes.io/name=postgresql -n ${NAMESPACE}"
echo "   kubectl get ingress -n ${NAMESPACE}"
echo ""
echo "🧹 To uninstall: run ./uninstall.sh"
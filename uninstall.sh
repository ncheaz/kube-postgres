#!/bin/bash

# PostgreSQL with pgvector Uninstall Script
# This script completely removes the PostgreSQL deployment and optionally cleans up PVCs

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RELEASE_NAME="postgres"
NAMESPACE="postgres"

echo "🧹 Starting PostgreSQL uninstallation..."

# Check prerequisites
echo "📋 Checking prerequisites..."
if ! command -v helm &> /dev/null; then
    echo "❌ Helm is not installed."
    exit 1
fi

if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl is not installed."
    exit 1
fi

# Check if release exists
if ! helm list -n ${NAMESPACE} | grep -q "^${RELEASE_NAME}"; then
    echo "⚠️  Release '${RELEASE_NAME}' does not exist. Nothing to uninstall."
    exit 0
fi

echo "✅ Release '${RELEASE_NAME}' found"

# Ask user if they want to delete PVCs
echo ""
echo "💾 Persistent Volume Claims (PVCs) contain your database data."
read -p "Do you want to delete PVCs? (y/N): " -n 1 -r
echo
DELETE_PVCS=false
if [[ $REPLY =~ ^[Yy]$ ]]; then
    DELETE_PVCS=true
    echo "🗑️  PVCs will be deleted"
else
    echo "💾 PVCs will be preserved"
fi

# Remove ingress first
echo "🌐 Removing ingress..."
kubectl delete -f ${SCRIPT_DIR}/ingress.yaml --ignore-not-found=true
echo "✅ Ingress removed"

# Uninstall Helm release
echo "🚀 Uninstalling Helm release..."
helm uninstall ${RELEASE_NAME} --namespace ${NAMESPACE} --wait
echo "✅ Helm release uninstalled"

# Wait for resources to be cleaned up
echo "⏳ Waiting for resources to be cleaned up..."
sleep 10

# Optionally delete PVCs
if [ "$DELETE_PVCS" = true ]; then
    echo "🗑️  Deleting PVCs..."
    kubectl delete pvc -l app.kubernetes.io/instance=${RELEASE_NAME} -n ${NAMESPACE} --ignore-not-found=true
    echo "✅ PVCs deleted"
fi

# Verify cleanup
echo "🔍 Verifying cleanup..."
if kubectl get pods -l app.kubernetes.io/name=postgresql -n ${NAMESPACE} 2>/dev/null | grep -q "postgres"; then
    echo "⚠️  Some PostgreSQL pods still exist. They should be cleaned up automatically."
else
    echo "✅ No PostgreSQL pods found"
fi

if kubectl get pvc -l app.kubernetes.io/instance=${RELEASE_NAME} -n ${NAMESPACE} 2>/dev/null | grep -q "postgres"; then
    if [ "$DELETE_PVCS" = true ]; then
        echo "⚠️  Some PVCs still exist. They should be cleaned up automatically."
    else
        echo "💾 PVCs preserved as requested"
    fi
else
    echo "✅ No PostgreSQL PVCs found"
fi

if kubectl get ingress -l app.kubernetes.io/instance=${RELEASE_NAME} -n ${NAMESPACE} 2>/dev/null | grep -q "postgres"; then
    echo "⚠️  Some ingress resources still exist. They should be cleaned up automatically."
else
    echo "✅ No PostgreSQL ingress found"
fi

echo ""
echo "🎉 PostgreSQL uninstallation completed!"
echo ""
if [ "$DELETE_PVCS" = false ]; then
    echo "💡 Note: PVCs were preserved. To delete them later, run:"
    echo "   kubectl delete pvc -l app.kubernetes.io/instance=${RELEASE_NAME} -n ${NAMESPACE}"
    echo ""
fi
echo "🔄 You can now re-run ./install.sh to deploy again"
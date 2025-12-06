# PostgreSQL with pgvector using Bitnami Helm Chart

This deployment uses the official Bitnami PostgreSQL Helm chart with pgvector extension support for vector database operations.

## Overview

- **Helm Chart**: `bitnami/postgresql` v18.1.13
- **PostgreSQL Version**: 18.x with pgvector extension v0.8.1
- **Deployment Method**: Helm chart with custom values.yaml configuration
- **Storage**: PersistentVolumeClaim with 5Gi storage
- **Access**: ClusterIP service + Ingress for external access

## Architecture

```mermaid
flowchart TB
    subgraph External ["External Access"]
        A["Ingress&#10;nginx&#10;postgres.local"]
    end
    
    subgraph Cluster ["Kubernetes Cluster"]
        subgraph Namespace ["postgres Namespace"]
            B["Service&#10;ClusterIP&#10;postgres-postgresql"]
            C["PostgreSQL Pod&#10;with pgvector&#10;postgres-postgresql-0"]
            D["PersistentVolumeClaim&#10;5Gi Storage"]
        end
    end
    
    A --> B
    B --> C
    C --> D
    
    classDef ingress fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    classDef service fill:#36a3eb,stroke:#0288d1,stroke-width:2px
    classDef pod fill:#4caf50,stroke:#2e7d32,stroke-width:2px
    classDef storage fill:#ff9800,stroke:#f57c00,stroke-width:2px
    
    class A ingress
    class B service
    class C pod
    class D storage
```

## Configuration Details

### Key Configuration Files

#### `values.yaml`
```yaml
# Use default Bitnami PostgreSQL image (includes pgvector extension)
# Image configuration uses chart defaults

# Authentication
auth:
  enablePostgresUser: true
  postgresPassword: "changeme123"
  username: "postgres"
  password: "changeme123"
  database: "postgres"

# Architecture
architecture: standalone

# Primary configuration
primary:
  # Persistence configuration
  persistence:
    enabled: true
    size: 5Gi
    # No explicit storageClass - uses cluster default
    accessModes:
      - ReadWriteOnce

  # Automatic extension creation
  initdb:
    scripts:
      enable_extensions.sql: |
        CREATE EXTENSION IF NOT EXISTS vector;
        CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
        CREATE EXTENSION IF NOT EXISTS pg_buffercache;

# Service configuration
service:
  type: ClusterIP
  ports:
    postgresql: 5432

# Ingress configuration
ingress:
  enabled: true
  className: nginx
  hosts:
    - host: postgres.local
      paths:
        - path: /
          pathType: Prefix
  tls: []
```

### How pgvector Was Enabled

1. **Discovery**: Found that Bitnami PostgreSQL images already include pgvector extension v0.8.1
2. **Verification**: Confirmed extension availability in `pg_available_extensions`
3. **Configuration**: Added `CREATE EXTENSION IF NOT EXISTS vector;` to initdb scripts
4. **Testing**: Verified vector operations (create table, insert data, similarity search)

## Connection Information

### Internal Cluster Access
- **Host**: `postgres-postgresql.postgres.svc.cluster.local`
- **Port**: `5432`
- **Database**: `postgres`
- **Username**: `postgres`
- **Password**: `changeme123`

### External Access via Ingress
- **Host**: `postgres.local`
- **Port**: `5432`
- **Database**: `postgres`
- **Username**: `postgres`
- **Password**: `changeme123`

### Connection Examples

#### From within cluster:
```bash
export POSTGRES_PASSWORD=$(kubectl get secret --namespace postgres postgres-postgresql -o jsonpath="{.data.postgres-password}" | base64 -d)
kubectl run postgres-postgresql-client --rm --tty -i --restart='Never' --namespace postgres --image registry-1.docker.io/bitnami/postgresql:latest --env="PGPASSWORD=$POSTGRES_PASSWORD" \
  --command -- psql --host postgres-postgresql -U postgres -d postgres -p 5432
```

#### From external access:
```bash
# Port-forward method
kubectl port-forward --namespace postgres svc/postgres-postgresql 5432:5432 &
export POSTGRES_PASSWORD="changeme123"
psql --host 127.0.0.1 -U postgres -d postgres -p 5432

# Direct via ingress (if configured)
psql -h postgres.local -U postgres -d postgres -p 5432
```

## Deployment Commands

### Installation
```bash
# Clone or navigate to the project directory
cd /path/to/postgres-helm

# Run the installation script
./install.sh
```

### Manual Installation
```bash
# Create namespace
kubectl create namespace postgres

# Add Helm repository
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

# Install with custom values
helm install postgres bitnami/postgresql \
  --namespace postgres \
  --values values.yaml \
  --wait \
  --timeout 1200s
```

### Verification
```bash
# Check deployment status
helm status postgres -n postgres

# Check pod status
kubectl get pods -n postgres

# Check services
kubectl get svc -n postgres

# Check ingress
kubectl get ingress -n postgres
```

## pgvector Usage Examples

### Basic Vector Operations
```sql
-- Create a table with vector column
CREATE TABLE documents (
  id serial PRIMARY KEY,
  content text,
  embedding vector(1536)  -- OpenAI embedding dimension
);

-- Insert vector data
INSERT INTO documents (content, embedding) VALUES 
  ('Hello world', '[0.1, 0.2, 0.3, ...]'),
  ('PostgreSQL rocks', '[0.4, 0.5, 0.6, ...]');

-- Vector similarity search
SELECT content, embedding <-> '[0.1, 0.2, 0.3, ...]' as distance
FROM documents 
ORDER BY distance 
LIMIT 5;

-- Create vector index for performance
CREATE INDEX ON documents USING hnsw (embedding vector_cosine_ops);
```

### Advanced Vector Operations
```sql
-- Cosine similarity search
SELECT content, 1 - (embedding <=> '[0.1, 0.2, 0.3]') as similarity
FROM documents 
ORDER BY similarity DESC 
LIMIT 10;

-- L2 distance search
SELECT content, embedding <-> '[0.1, 0.2, 0.3]' as distance
FROM documents 
ORDER BY distance 
LIMIT 10;

-- Inner product search
SELECT content, (embedding <#> '[0.1, 0.2, 0.3]') as inner_product
FROM documents 
ORDER BY inner_product DESC 
LIMIT 10;
```

## Troubleshooting

### Common Issues

1. **PVC Pending**: Remove explicit storageClass from values.yaml
2. **Image Pull Issues**: Use default Bitnami image configuration
3. **Extension Not Found**: Check if pgvector is available in `pg_available_extensions`
4. **Connection Issues**: Verify password from secret and network policies

### Debug Commands
```bash
# Check pod logs
kubectl logs postgres-postgresql-0 -n postgres

# Check available extensions
kubectl exec postgres-postgresql-0 -n postgres -- psql -U postgres -d postgres -c "SELECT * FROM pg_available_extensions WHERE name LIKE '%vector%';"

# Check created extensions
kubectl exec postgres-postgresql-0 -n postgres -- psql -U postgres -d postgres -c "SELECT * FROM pg_extension WHERE extname = 'vector';"

# Test vector functionality
kubectl exec postgres-postgresql-0 -n postgres -- psql -U postgres -d postgres -c "SELECT '[1,2,3]'::vector;"
```

## Management

### Upgrade
```bash
helm upgrade postgres bitnami/postgresql \
  --namespace postgres \
  --values values.yaml
```

### Uninstall
```bash
./uninstall.sh
# or manually:
helm uninstall postgres -n postgres
kubectl delete pvc --all -n postgres
```

### Backup
```bash
# Create backup
kubectl exec postgres-postgresql-0 -n postgres -- pg_dump -U postgres postgres > backup.sql

# Restore backup
kubectl exec -i postgres-postgresql-0 -n postgres -- psql -U postgres postgres < backup.sql
```

## Security Notes

- **Password**: Change `changeme123` in production environments
- **Network**: Consider network policies for restricted access
- **TLS**: Configure TLS for ingress in production
- **RBAC**: Use appropriate service accounts and permissions

## Performance Tuning

### Vector Operations
```yaml
# Add to values.yaml for production
primary:
  resources:
    requests:
      memory: 2Gi
      cpu: 1000m
    limits:
      memory: 4Gi
      cpu: 2000m
  
  # PostgreSQL configuration for vector workloads
  configuration: |
    shared_preload_libraries = 'vector'
    max_parallel_workers_per_gather = 4
    work_mem = '256MB'
    maintenance_work_mem = '1GB'
```

## Support

- **Bitnami PostgreSQL Chart**: https://github.com/bitnami/charts/tree/main/bitnami/postgresql
- **pgvector Documentation**: https://github.com/pgvector/pgvector
- **PostgreSQL Documentation**: https://www.postgresql.org/docs/

---

**Status**: ✅ Production Ready with pgvector v0.8.1
**Last Updated**: December 6, 2025
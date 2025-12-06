# Proposal: Add Bitnami PostgreSQL Deployment with pgvector Plugin

## Why

As a full-stack AI developer, I need a PostgreSQL instance in my local Kubernetes cluster with vector database capabilities for AI/ML applications. The pgvector extension is essential for storing and querying vector embeddings used in machine learning models, recommendation systems, and semantic search.

The current project lacks a PostgreSQL deployment, and while the Bitnami Helm chart provides a solid foundation, it requires modifications to include pgvector and other useful extensions for AI development. The Bitnami PostgreSQL image does not include pgvector by default, necessitating the use of the pgvector container image instead.

Additionally, for local development accessibility, an ingress is needed to expose the PostgreSQL service at a convenient URL (postgres.local).

## What Changes

This change introduces a new PostgreSQL deployment capability using the Bitnami PostgreSQL Helm chart with the following modifications:

1. **Container Image**: Replace the default Bitnami PostgreSQL image with `pgvector/pgvector:latest` to include pgvector extension pre-installed.

2. **Extensions**: Install additional useful extensions for AI developers:
   - pgvector: Vector similarity search
   - pg_stat_statements: Query performance statistics
   - pg_buffercache: Buffer cache inspection

3. **Ingress**: Add an ingress resource to expose PostgreSQL at `postgres.local` for easy local development access.

4. **Version Pinning**: Pin the Helm chart to the latest stable version (16.7.x series) and PostgreSQL to latest (16.x).

5. **Configuration**: Provide values.yaml with appropriate settings for local development (persistence, resources, etc.).

## Impact

### Benefits
- Enables vector database functionality for AI/ML applications
- Provides a standardized, maintainable PostgreSQL deployment
- Improves local development workflow with ingress access
- Includes monitoring and performance extensions

### Risks
- Changing from Bitnami to pgvector image may introduce compatibility issues with chart expectations
- pgvector image may have different security posture than Bitnami
- Additional extensions may impact performance or security

### Dependencies
- Requires Kubernetes cluster with ingress controller (nginx-ingress or similar)
- Requires Helm 3.8.0+
- Requires PV provisioner for persistence

### Testing
- Validate pgvector extension is available and functional
- Test ingress access at postgres.local
- Verify other extensions are installed correctly
- Ensure persistence works across pod restarts

### Rollback
- Can rollback to previous state by uninstalling the release
- Data persistence allows for safe upgrades/downgrades

## Alternatives Considered

1. **Use Bitnami image with init scripts**: Attempt to install pgvector via initdb scripts, but this requires the pgvector library to be available in the container, which it's not in Bitnami.

2. **Custom Docker image**: Build a custom image based on Bitnami with pgvector added, but this increases maintenance burden.

3. **CloudNativePG**: Use the CloudNativePG operator (already exists in project), but the user specifically requested Bitnami Helm chart.

The chosen approach (pgvector image) provides the best balance of functionality and simplicity for AI development needs.
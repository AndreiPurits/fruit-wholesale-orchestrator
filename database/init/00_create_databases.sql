-- This runs inside postgres container on first start via docker-entrypoint-initdb.d
-- Creates the business state database separate from n8n's own DB

SELECT 'CREATE DATABASE fruit_orchestrator'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'fruit_orchestrator')\gexec

\connect fruit_orchestrator

-- Grant permissions to the orchestrator user
GRANT ALL PRIVILEGES ON DATABASE fruit_orchestrator TO orchestrator;

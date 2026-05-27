\set ON_ERROR_STOP on

SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = 'sql_injection_lab'
  AND pid <> pg_backend_pid();

DROP DATABASE IF EXISTS sql_injection_lab;

DO $$
DECLARE
    r text;
BEGIN
    FOREACH r IN ARRAY ARRAY['app_web','app_reporter','app_owner']
    LOOP
        EXECUTE format('DROP ROLE IF EXISTS %I', r);
    END LOOP;
END $$;

CREATE DATABASE sql_injection_lab;
\c sql_injection_lab

REVOKE ALL ON SCHEMA public FROM PUBLIC;
CREATE SCHEMA app;
REVOKE ALL ON SCHEMA app FROM PUBLIC;

CREATE TABLE app.users (
    user_id SERIAL PRIMARY KEY,
    username TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role_name TEXT NOT NULL CHECK (role_name IN ('user','manager','admin')),
    is_active BOOLEAN DEFAULT TRUE
);

CREATE TABLE app.tasks (
    task_id SERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    status TEXT NOT NULL CHECK (status IN ('todo','in_progress','done')),
    owner_id INTEGER REFERENCES app.users(user_id),
    is_public BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.audit_log (
    log_id SERIAL PRIMARY KEY,
    username TEXT,
    action TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO app.users (username, password_hash, role_name) VALUES
('alice','hash_alice','user'),
('bob','hash_bob','manager'),
('admin','hash_admin','admin');

INSERT INTO app.tasks (title, description, status, owner_id, is_public) VALUES
('Public onboarding','Visible task','todo',1,true),
('Payroll export','Sensitive internal task','in_progress',2,false),
('Admin rotation','Rotate service passwords','todo',3,false),
('Release checklist','Public release notes','done',2,true);

CREATE ROLE app_owner NOLOGIN;
CREATE ROLE app_web LOGIN PASSWORD 'WebApp123!';
CREATE ROLE app_reporter LOGIN PASSWORD 'Reporter123!';

GRANT CONNECT ON DATABASE sql_injection_lab TO app_web, app_reporter;
GRANT USAGE ON SCHEMA app TO app_web, app_reporter;

GRANT SELECT (user_id, username, role_name, is_active) ON app.users TO app_web;
GRANT SELECT (task_id, title, description, status, owner_id, is_public, created_at) ON app.tasks TO app_web;
GRANT INSERT ON app.audit_log TO app_web;
GRANT USAGE, SELECT ON SEQUENCE app.audit_log_log_id_seq TO app_web;

GRANT SELECT ON app.tasks TO app_reporter;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON app.audit_log FROM app_web;
GRANT INSERT ON app.audit_log TO app_web;

SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'app'
ORDER BY grantee, table_name, privilege_type;

SELECT grantee, table_name, column_name, privilege_type
FROM information_schema.column_privileges
WHERE table_schema = 'app'
  AND grantee = 'app_web'
ORDER BY table_name, column_name, privilege_type;

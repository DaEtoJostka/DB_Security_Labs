\set ON_ERROR_STOP on

SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = 'lab2_task_management'
  AND pid <> pg_backend_pid();

DROP DATABASE IF EXISTS lab2_task_management;

DO $$
DECLARE
    r text;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'lab2_guest','lab2_alice','lab2_bob','lab2_charlie','lab2_diana','lab2_eve',
        'lab2_app_superuser','lab2_app_admin','lab2_app_manager','lab2_app_employee','lab2_app_guest'
    ]
    LOOP
        EXECUTE format('DROP ROLE IF EXISTS %I', r);
    END LOOP;
END $$;

CREATE DATABASE lab2_task_management;
\c lab2_task_management

REVOKE ALL ON SCHEMA public FROM PUBLIC;
CREATE SCHEMA app;
REVOKE ALL ON SCHEMA app FROM PUBLIC;

CREATE TABLE app.users (
    user_id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    db_role_name VARCHAR(63) UNIQUE NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.projects (
    project_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    owner_id INTEGER NOT NULL REFERENCES app.users(user_id),
    visibility VARCHAR(20) DEFAULT 'public'
        CHECK (visibility IN ('public', 'internal', 'private')),
    status VARCHAR(20) DEFAULT 'active'
        CHECK (status IN ('planned', 'active', 'completed', 'archived')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.tasks (
    task_id SERIAL PRIMARY KEY,
    project_id INTEGER NOT NULL REFERENCES app.projects(project_id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    status VARCHAR(20) DEFAULT 'todo'
        CHECK (status IN ('todo', 'in_progress', 'review', 'done')),
    priority INTEGER DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
    assignee_id INTEGER REFERENCES app.users(user_id),
    created_by INTEGER NOT NULL REFERENCES app.users(user_id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.comments (
    comment_id SERIAL PRIMARY KEY,
    task_id INTEGER NOT NULL REFERENCES app.tasks(task_id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES app.users(user_id),
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.task_history (
    history_id SERIAL PRIMARY KEY,
    task_id INTEGER NOT NULL REFERENCES app.tasks(task_id) ON DELETE CASCADE,
    changed_by INTEGER REFERENCES app.users(user_id),
    changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    field_name VARCHAR(50) NOT NULL,
    old_value TEXT,
    new_value TEXT
);

CREATE TABLE app.access_logs (
    log_id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES app.users(user_id),
    action VARCHAR(50) NOT NULL,
    resource_type VARCHAR(50),
    resource_id INTEGER,
    ip_address INET,
    logged_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION app.current_app_user_id()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = app, pg_temp
AS $$
    SELECT user_id FROM app.users WHERE db_role_name = session_user
$$;

INSERT INTO app.users (username, email, password_hash, full_name, db_role_name) VALUES
('alice','alice@company.com','hash1','Alice Johnson','lab2_alice'),
('bob','bob@company.com','hash2','Bob Smith','lab2_bob'),
('charlie','charlie@company.com','hash3','Charlie Brown','lab2_charlie'),
('diana','diana@company.com','hash4','Diana Prince','lab2_diana'),
('eve','eve@company.com','hash5','Eve Wilson','lab2_eve');

INSERT INTO app.projects (name, description, owner_id, visibility, status) VALUES
('Website Redesign','Public web project',1,'public','active'),
('Mobile App','Internal customer app',4,'internal','active');

INSERT INTO app.tasks (project_id, title, description, status, priority, assignee_id, created_by) VALUES
(1,'Design homepage','Create homepage mockup','in_progress',1,2,1),
(1,'Implement navigation','Responsive navigation','todo',2,2,1),
(1,'Prepare content plan','Landing content','review',3,3,1),
(1,'Accessibility audit','Check WCAG issues','todo',2,3,1),
(1,'Deploy staging','Publish staging build','done',1,1,1),
(2,'Set up project','Initialize mobile app','done',1,3,4),
(2,'Create login screen','Login UI','in_progress',2,2,4),
(2,'Push notifications','Notification provider','todo',3,3,4),
(2,'API integration','Backend API','todo',2,2,4),
(2,'QA regression','Regression scenarios','review',4,1,4);

INSERT INTO app.comments (task_id, user_id, content) VALUES
(1,1,'Check brand book'),(2,2,'Navigation is adaptive'),(6,4,'Repository configured'),
(7,2,'Need validation update'),(9,3,'API format must be synced'),(10,1,'Prepare defect list');

INSERT INTO app.access_logs (user_id, action, resource_type, resource_id, ip_address) VALUES
(1,'LOGIN','session',NULL,'10.10.0.11'),(2,'SELECT','task',1,'10.10.0.12'),
(4,'UPDATE','user',2,'10.10.0.13'),(5,'DELETE','task',10,'10.10.0.14');

CREATE ROLE lab2_app_guest NOLOGIN;
CREATE ROLE lab2_app_employee NOLOGIN;
CREATE ROLE lab2_app_manager NOLOGIN;
CREATE ROLE lab2_app_admin NOLOGIN;
CREATE ROLE lab2_app_superuser NOLOGIN;

CREATE USER lab2_guest PASSWORD 'GuestSecure123!';
CREATE USER lab2_alice PASSWORD 'AliceSecure123!';
CREATE USER lab2_bob PASSWORD 'BobSecure456!';
CREATE USER lab2_charlie PASSWORD 'CharlieSecure789!';
CREATE USER lab2_diana PASSWORD 'DianaSecure012!';
CREATE USER lab2_eve PASSWORD 'EveSecure345!';

GRANT CONNECT ON DATABASE lab2_task_management TO
    lab2_app_guest, lab2_app_employee, lab2_app_manager, lab2_app_admin, lab2_app_superuser;
GRANT USAGE ON SCHEMA app TO
    lab2_app_guest, lab2_app_employee, lab2_app_manager, lab2_app_admin, lab2_app_superuser;

GRANT SELECT ON app.projects TO lab2_app_guest;

GRANT SELECT (user_id, username, full_name, is_active, created_at) ON app.users TO lab2_app_employee;
GRANT SELECT ON app.projects, app.tasks TO lab2_app_employee;
GRANT SELECT, INSERT ON app.tasks TO lab2_app_employee;
GRANT UPDATE (status, updated_at) ON app.tasks TO lab2_app_employee;
GRANT SELECT, INSERT ON app.comments TO lab2_app_employee;
GRANT USAGE, SELECT ON SEQUENCE app.tasks_task_id_seq, app.comments_comment_id_seq TO lab2_app_employee;

GRANT lab2_app_employee TO lab2_app_manager;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.projects, app.tasks, app.comments TO lab2_app_manager;
GRANT SELECT ON app.task_history TO lab2_app_manager;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA app TO lab2_app_manager;

GRANT lab2_app_manager TO lab2_app_admin;
GRANT SELECT, INSERT, UPDATE, DELETE ON app.users TO lab2_app_admin;
GRANT SELECT ON app.access_logs TO lab2_app_admin;
GRANT CREATE ON SCHEMA app TO lab2_app_admin;

GRANT lab2_app_admin TO lab2_app_superuser;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA app TO lab2_app_superuser;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA app TO lab2_app_superuser;
GRANT CREATE ON SCHEMA app TO lab2_app_superuser;

GRANT lab2_app_guest TO lab2_guest;
GRANT lab2_app_manager TO lab2_alice;
GRANT lab2_app_employee TO lab2_bob;
GRANT lab2_app_employee TO lab2_charlie;
GRANT lab2_app_admin TO lab2_diana;
GRANT lab2_app_superuser TO lab2_eve;

ALTER TABLE app.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.users ENABLE ROW LEVEL SECURITY;

CREATE POLICY guest_public_projects ON app.projects
FOR SELECT TO lab2_app_guest USING (visibility = 'public');

CREATE POLICY employee_projects_select ON app.projects
FOR SELECT TO lab2_app_employee USING (TRUE);

CREATE POLICY manager_projects_all ON app.projects
FOR ALL TO lab2_app_manager
USING (TRUE) WITH CHECK (TRUE);

CREATE POLICY admin_projects_all ON app.projects
FOR ALL TO lab2_app_admin
USING (TRUE) WITH CHECK (TRUE);

CREATE POLICY employee_tasks_select ON app.tasks
FOR SELECT TO lab2_app_employee
USING (assignee_id = app.current_app_user_id() OR created_by = app.current_app_user_id());

CREATE POLICY employee_tasks_insert ON app.tasks
FOR INSERT TO lab2_app_employee
WITH CHECK (assignee_id = app.current_app_user_id() AND created_by = app.current_app_user_id());

CREATE POLICY employee_tasks_update ON app.tasks
FOR UPDATE TO lab2_app_employee
USING (assignee_id = app.current_app_user_id())
WITH CHECK (assignee_id = app.current_app_user_id());

CREATE POLICY manager_tasks_all ON app.tasks
FOR ALL TO lab2_app_manager
USING (TRUE) WITH CHECK (TRUE);

CREATE POLICY admin_tasks_all ON app.tasks
FOR ALL TO lab2_app_admin
USING (TRUE) WITH CHECK (TRUE);

CREATE POLICY employee_users_select ON app.users
FOR SELECT TO lab2_app_employee
USING (db_role_name = current_user);

CREATE POLICY manager_users_select ON app.users
FOR SELECT TO lab2_app_manager
USING (TRUE);

CREATE POLICY admin_users_all ON app.users
FOR ALL TO lab2_app_admin
USING (TRUE) WITH CHECK (TRUE);

SELECT 'users' AS object_name, COUNT(*) AS row_count FROM app.users
UNION ALL SELECT 'projects', COUNT(*) FROM app.projects
UNION ALL SELECT 'tasks', COUNT(*) FROM app.tasks
UNION ALL SELECT 'comments', COUNT(*) FROM app.comments
UNION ALL SELECT 'access_logs', COUNT(*) FROM app.access_logs
ORDER BY object_name;

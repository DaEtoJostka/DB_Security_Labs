\set ON_ERROR_STOP on

SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = 'corporate_tasks'
  AND pid <> pg_backend_pid();

DROP DATABASE IF EXISTS corporate_tasks;

DO $$
DECLARE
    role_name text;
BEGIN
    FOREACH role_name IN ARRAY ARRAY[
        'marketing_eve','admin_diana','dev_charlie','pm_bob','dev_alice',
        'app_admin','app_manager','app_user','app_audit_read','app_history_read',
        'app_internal_comments','app_task_worker','app_read_reference','app_read_all','app_connect'
    ]
    LOOP
        EXECUTE format('DROP ROLE IF EXISTS %I', role_name);
    END LOOP;
END $$;

CREATE DATABASE corporate_tasks;
\c corporate_tasks

REVOKE ALL ON SCHEMA public FROM PUBLIC;
CREATE SCHEMA app;
REVOKE ALL ON SCHEMA app FROM PUBLIC;

CREATE TABLE app.departments (
    department_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.positions (
    position_id SERIAL PRIMARY KEY,
    title VARCHAR(100) NOT NULL,
    level INTEGER NOT NULL CHECK (level BETWEEN 1 AND 5),
    description TEXT
);

CREATE TABLE app.users (
    user_id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(100),
    department_id INTEGER REFERENCES app.departments(department_id),
    position_id INTEGER REFERENCES app.positions(position_id),
    db_role_name VARCHAR(63) UNIQUE,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.projects (
    project_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    owner_id INTEGER REFERENCES app.users(user_id),
    department_id INTEGER REFERENCES app.departments(department_id),
    status VARCHAR(20) DEFAULT 'active'
        CHECK (status IN ('planning', 'active', 'on_hold', 'completed', 'cancelled')),
    budget NUMERIC(12, 2),
    start_date DATE,
    end_date DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.tasks (
    task_id SERIAL PRIMARY KEY,
    project_id INTEGER REFERENCES app.projects(project_id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    status VARCHAR(20) DEFAULT 'todo'
        CHECK (status IN ('todo', 'in_progress', 'review', 'done', 'cancelled')),
    priority INTEGER DEFAULT 3 CHECK (priority BETWEEN 1 AND 5),
    assignee_id INTEGER REFERENCES app.users(user_id),
    created_by INTEGER REFERENCES app.users(user_id),
    estimated_hours NUMERIC(6, 2),
    actual_hours NUMERIC(6, 2),
    due_date DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.comments (
    comment_id SERIAL PRIMARY KEY,
    task_id INTEGER REFERENCES app.tasks(task_id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES app.users(user_id),
    content TEXT NOT NULL,
    is_internal BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE app.task_history (
    history_id SERIAL PRIMARY KEY,
    task_id INTEGER REFERENCES app.tasks(task_id) ON DELETE CASCADE,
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

REVOKE ALL ON ALL TABLES IN SCHEMA app FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA app FROM PUBLIC;

INSERT INTO app.departments (name, description) VALUES
('IT Department','Information Technology'),
('Marketing','Marketing and Communications'),
('Sales','Sales Department');

INSERT INTO app.positions (title, level, description) VALUES
('Intern',1,'Entry level trainee'),
('Junior Specialist',2,'Junior employee'),
('Specialist',3,'Regular employee'),
('Senior Specialist',4,'Experienced employee'),
('Manager',5,'Team or project manager');

INSERT INTO app.users (username, email, password_hash, full_name, department_id, position_id, db_role_name) VALUES
('alice','alice@company.com','hash_alice','Alice Johnson',1,4,'dev_alice'),
('bob','bob@company.com','hash_bob','Bob Smith',1,5,'pm_bob'),
('charlie','charlie@company.com','hash_charlie','Charlie Brown',1,3,'dev_charlie'),
('diana','diana@company.com','hash_diana','Diana Prince',2,5,'admin_diana'),
('eve','eve@company.com','hash_eve','Eve Wilson',3,2,'marketing_eve');

INSERT INTO app.projects (name, description, owner_id, department_id, status, budget, start_date, end_date) VALUES
('Website Redesign','Redesign company website and client portal',2,1,'active',50000,'2026-03-01','2026-06-30'),
('Marketing Campaign','Launch Q2 campaign',4,2,'planning',25000,'2026-04-01','2026-06-30');

INSERT INTO app.tasks (project_id, title, description, status, priority, assignee_id, created_by, estimated_hours, actual_hours, due_date) VALUES
(1,'Audit current website','Collect usability and SEO issues','done',2,1,2,12,10.5,'2026-03-05'),
(1,'Design homepage mockup','Prepare homepage mockup','in_progress',1,1,2,24,8,'2026-03-20'),
(1,'Implement navigation','Add responsive menu','todo',2,3,2,16,NULL,'2026-03-25'),
(1,'Prepare design system','Define components','review',2,1,2,20,18,'2026-03-22'),
(1,'Backend integration','Connect UI with endpoints','todo',3,3,2,30,NULL,'2026-03-28'),
(1,'Security regression check','Verify auth and sessions','todo',1,2,4,10,NULL,'2026-03-30'),
(2,'Define campaign goals','Set KPIs','done',2,4,4,8,7,'2026-04-02'),
(2,'Prepare media plan','Allocate channels','in_progress',2,4,4,14,5,'2026-04-08'),
(2,'Write ad copy','Create copy','todo',3,5,4,12,NULL,'2026-04-10'),
(2,'Design banners','Produce banners','todo',2,4,4,18,NULL,'2026-04-12'),
(2,'Sales enablement kit','Prepare promo materials','todo',4,5,4,10,NULL,'2026-04-15'),
(2,'Campaign analytics setup','Configure dashboards','todo',2,2,4,10,NULL,'2026-04-18');

INSERT INTO app.comments (task_id, user_id, content, is_internal) VALUES
(2,2,'Homepage concept must follow brand book',false),
(2,1,'First wireframe is ready',false),
(5,2,'Need clarification on API rate limits',true),
(8,4,'Budget reserve approved',true),
(9,5,'Draft copy will be ready tomorrow',false);

INSERT INTO app.task_history (task_id, changed_by, field_name, old_value, new_value) VALUES
(2,2,'status','todo','in_progress'),
(4,1,'status','in_progress','review'),
(7,4,'status','in_progress','done'),
(8,4,'budget_note','draft','approved');

INSERT INTO app.access_logs (user_id, action, resource_type, resource_id, ip_address) VALUES
(2,'LOGIN','session',NULL,'127.0.0.1'),
(1,'SELECT','task',2,'127.0.0.1'),
(4,'INSERT','project',2,'127.0.0.1'),
(5,'SELECT','project',2,'127.0.0.1'),
(2,'UPDATE','task',6,'127.0.0.1');

CREATE OR REPLACE FUNCTION app.current_app_user_id()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = app, pg_temp
AS $$
    SELECT user_id FROM app.users WHERE db_role_name = session_user
$$;

CREATE VIEW app.users_safe AS
SELECT user_id, username, email, full_name, department_id, position_id, db_role_name, is_active, created_at, updated_at
FROM app.users;

CREATE VIEW app.comments_user AS
SELECT comment_id, task_id, user_id, content, created_at
FROM app.comments
WHERE is_internal = false
WITH LOCAL CHECK OPTION;

CREATE VIEW app.tasks_user AS
SELECT task_id, project_id, title, description, status, priority, assignee_id, created_by, due_date, created_at, updated_at
FROM app.tasks
WHERE assignee_id = app.current_app_user_id() OR created_by = app.current_app_user_id()
WITH LOCAL CHECK OPTION;

CREATE ROLE app_connect NOLOGIN;
GRANT CONNECT ON DATABASE corporate_tasks TO app_connect;
GRANT USAGE ON SCHEMA app TO app_connect;

CREATE ROLE app_read_reference NOLOGIN;
GRANT app_connect TO app_read_reference;
GRANT SELECT ON TABLE app.departments, app.positions TO app_read_reference;

CREATE ROLE app_task_worker NOLOGIN;
GRANT app_read_reference TO app_task_worker;
GRANT SELECT ON TABLE app.projects, app.tasks_user, app.users_safe, app.comments_user TO app_task_worker;
GRANT UPDATE (status) ON TABLE app.tasks_user TO app_task_worker;
GRANT SELECT, INSERT ON TABLE app.comments_user TO app_task_worker;
GRANT UPDATE (content) ON TABLE app.comments_user TO app_task_worker;
GRANT USAGE, SELECT ON SEQUENCE app.comments_comment_id_seq TO app_task_worker;

CREATE ROLE app_internal_comments NOLOGIN;
GRANT SELECT, UPDATE (is_internal) ON TABLE app.comments TO app_internal_comments;

CREATE ROLE app_history_read NOLOGIN;
GRANT SELECT ON TABLE app.task_history TO app_history_read;

CREATE ROLE app_audit_read NOLOGIN;
GRANT SELECT ON TABLE app.access_logs TO app_audit_read;

CREATE ROLE app_read_all NOLOGIN;
GRANT app_connect TO app_read_all;
GRANT SELECT ON TABLE app.departments, app.positions, app.projects, app.tasks, app.comments_user, app.task_history, app.users_safe TO app_read_all;

CREATE ROLE app_user WITH LOGIN PASSWORD 'UserPass123!' INHERIT CONNECTION LIMIT 20;
GRANT app_connect, app_read_reference, app_task_worker TO app_user;

CREATE ROLE app_manager WITH LOGIN PASSWORD 'ManagerPass456!' INHERIT CONNECTION LIMIT 50;
GRANT app_user, app_internal_comments, app_history_read TO app_manager;
GRANT SELECT ON TABLE app.projects, app.tasks, app.comments, app.task_history, app.departments, app.positions, app.users_safe TO app_manager;
GRANT INSERT, UPDATE ON TABLE app.projects TO app_manager;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE app.tasks TO app_manager;
GRANT SELECT, INSERT, UPDATE ON TABLE app.comments TO app_manager;
GRANT INSERT ON TABLE app.task_history TO app_manager;
GRANT USAGE, SELECT ON SEQUENCE app.projects_project_id_seq, app.tasks_task_id_seq, app.comments_comment_id_seq, app.task_history_history_id_seq TO app_manager;

CREATE ROLE app_admin WITH LOGIN PASSWORD 'AdminPass789!' CREATEDB INHERIT CONNECTION LIMIT 10;
GRANT app_manager, app_audit_read TO app_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA app TO app_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA app TO app_admin;
GRANT CREATE ON SCHEMA app TO app_admin;

CREATE USER dev_alice WITH PASSWORD 'AliceDev123!';
CREATE USER pm_bob WITH PASSWORD 'BobPM456!';
CREATE USER dev_charlie WITH PASSWORD 'CharlieDev789!';
CREATE USER admin_diana WITH PASSWORD 'DianaAdmin012!';
CREATE USER marketing_eve WITH PASSWORD 'EveMarket345!';

GRANT app_user TO dev_alice;
GRANT app_manager TO pm_bob;
GRANT app_user TO dev_charlie;
GRANT app_admin TO admin_diana;
GRANT app_read_all TO marketing_eve;

ALTER ROLE dev_alice IN DATABASE corporate_tasks SET search_path = app, public;
ALTER ROLE pm_bob IN DATABASE corporate_tasks SET search_path = app, public;
ALTER ROLE dev_charlie IN DATABASE corporate_tasks SET search_path = app, public;
ALTER ROLE admin_diana IN DATABASE corporate_tasks SET search_path = app, public;
ALTER ROLE marketing_eve IN DATABASE corporate_tasks SET search_path = app, public;

SELECT 'departments' AS object_name, COUNT(*) AS row_count FROM app.departments
UNION ALL SELECT 'positions', COUNT(*) FROM app.positions
UNION ALL SELECT 'users', COUNT(*) FROM app.users
UNION ALL SELECT 'projects', COUNT(*) FROM app.projects
UNION ALL SELECT 'tasks', COUNT(*) FROM app.tasks
UNION ALL SELECT 'comments', COUNT(*) FROM app.comments
UNION ALL SELECT 'task_history', COUNT(*) FROM app.task_history
UNION ALL SELECT 'access_logs', COUNT(*) FROM app.access_logs
ORDER BY object_name;

SELECT COUNT(*) AS orphan_tasks
FROM app.tasks t LEFT JOIN app.projects p ON p.project_id = t.project_id
WHERE p.project_id IS NULL;

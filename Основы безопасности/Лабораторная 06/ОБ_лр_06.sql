\set ON_ERROR_STOP on
\c corporate_tasks

CREATE INDEX IF NOT EXISTS idx_tasks_assignee_created ON app.tasks(assignee_id, created_by);
CREATE INDEX IF NOT EXISTS idx_projects_owner_department ON app.projects(owner_id, department_id);
CREATE INDEX IF NOT EXISTS idx_users_db_role_department ON app.users(db_role_name, department_id);
CREATE INDEX IF NOT EXISTS idx_comments_task_internal ON app.comments(task_id, is_internal);

CREATE OR REPLACE FUNCTION app.current_app_department_id()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = app, pg_temp
AS $$
    SELECT department_id
    FROM app.users
    WHERE db_role_name = session_user
$$;

CREATE OR REPLACE FUNCTION app.project_in_current_department(p_project_id integer)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = app, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM app.projects
        WHERE project_id = p_project_id
          AND department_id = app.current_app_department_id()
    )
$$;

CREATE OR REPLACE FUNCTION app.task_in_current_department(p_task_id integer)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = app, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM app.tasks t
        JOIN app.projects p ON p.project_id = t.project_id
        WHERE t.task_id = p_task_id
          AND p.department_id = app.current_app_department_id()
    )
$$;

GRANT SELECT (user_id, username, email, full_name, department_id, position_id, db_role_name, is_active, created_at, updated_at)
ON app.users TO app_user, app_manager;
GRANT SELECT ON app.projects, app.tasks, app.comments TO app_user;
GRANT UPDATE (status) ON app.tasks TO app_user;

ALTER TABLE app.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.task_history ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS users_user_self ON app.users;
DROP POLICY IF EXISTS users_manager_department ON app.users;
DROP POLICY IF EXISTS users_admin_all ON app.users;
DROP POLICY IF EXISTS projects_user_related ON app.projects;
DROP POLICY IF EXISTS projects_manager_department ON app.projects;
DROP POLICY IF EXISTS projects_admin_all ON app.projects;
DROP POLICY IF EXISTS tasks_user_own ON app.tasks;
DROP POLICY IF EXISTS tasks_manager_department ON app.tasks;
DROP POLICY IF EXISTS tasks_admin_all ON app.tasks;
DROP POLICY IF EXISTS comments_user_visible ON app.comments;
DROP POLICY IF EXISTS comments_manager_department ON app.comments;
DROP POLICY IF EXISTS comments_admin_all ON app.comments;
DROP POLICY IF EXISTS history_manager_department ON app.task_history;
DROP POLICY IF EXISTS history_admin_all ON app.task_history;

CREATE POLICY users_user_self
ON app.users
FOR SELECT TO app_user
USING (db_role_name = current_user);

CREATE POLICY users_manager_department
ON app.users
FOR SELECT TO app_manager
USING (department_id = app.current_app_department_id());

CREATE POLICY users_admin_all
ON app.users
FOR ALL TO app_admin
USING (true) WITH CHECK (true);

CREATE POLICY projects_user_related
ON app.projects
FOR SELECT TO app_user
USING (
    owner_id = app.current_app_user_id()
    OR department_id = app.current_app_department_id()
);

CREATE POLICY projects_manager_department
ON app.projects
FOR ALL TO app_manager
USING (department_id = app.current_app_department_id())
WITH CHECK (department_id = app.current_app_department_id());

CREATE POLICY projects_admin_all
ON app.projects
FOR ALL TO app_admin
USING (true) WITH CHECK (true);

CREATE POLICY tasks_user_own
ON app.tasks
FOR ALL TO app_user
USING (
    assignee_id = app.current_app_user_id()
    OR created_by = app.current_app_user_id()
)
WITH CHECK (
    assignee_id = app.current_app_user_id()
    OR created_by = app.current_app_user_id()
);

CREATE POLICY tasks_manager_department
ON app.tasks
FOR ALL TO app_manager
USING (app.project_in_current_department(project_id))
WITH CHECK (app.project_in_current_department(project_id));

CREATE POLICY tasks_admin_all
ON app.tasks
FOR ALL TO app_admin
USING (true) WITH CHECK (true);

CREATE POLICY comments_user_visible
ON app.comments
FOR SELECT TO app_user
USING (
    is_internal = false
    AND task_id IN (
        SELECT task_id FROM app.tasks
        WHERE assignee_id = app.current_app_user_id()
           OR created_by = app.current_app_user_id()
    )
);

CREATE POLICY comments_manager_department
ON app.comments
FOR ALL TO app_manager
USING (app.task_in_current_department(task_id))
WITH CHECK (app.task_in_current_department(task_id));

CREATE POLICY comments_admin_all
ON app.comments
FOR ALL TO app_admin
USING (true) WITH CHECK (true);

CREATE POLICY history_manager_department
ON app.task_history
FOR SELECT TO app_manager
USING (app.task_in_current_department(task_id));

CREATE POLICY history_admin_all
ON app.task_history
FOR ALL TO app_admin
USING (true) WITH CHECK (true);

SELECT
    schemaname,
    tablename,
    policyname,
    roles,
    cmd
FROM pg_policies
WHERE schemaname = 'app'
ORDER BY tablename, policyname;

SELECT
    relname AS table_name,
    relrowsecurity AS rls_enabled,
    relforcerowsecurity AS force_rls
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'app'
  AND relname IN ('users','projects','tasks','comments','task_history','access_logs')
ORDER BY relname;

EXPLAIN ANALYZE SELECT * FROM app.tasks WHERE assignee_id = app.current_app_user_id();

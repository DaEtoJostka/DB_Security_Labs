\set ON_ERROR_STOP on
\c corporate_tasks

-- Аудит до перенастройки
SELECT grantee, table_schema, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'app'
  AND grantee IN ('app_user','app_manager','app_admin')
ORDER BY grantee, table_name, privilege_type;

-- Сброс прямых объектных привилегий основных ролей.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA app FROM app_user, app_manager, app_admin;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA app FROM app_user, app_manager, app_admin;
REVOKE CREATE ON SCHEMA app FROM app_user, app_manager, app_admin;

-- Базовое подключение.
GRANT CONNECT ON DATABASE corporate_tasks TO app_connect;
GRANT USAGE ON SCHEMA app TO app_connect;

-- Справочники.
GRANT SELECT ON TABLE app.departments, app.positions TO app_read_reference;

-- Обычный пользователь: чтение безопасных данных, комментарии и статус своих задач через представления.
GRANT SELECT ON TABLE app.projects, app.tasks_user, app.users_safe, app.comments_user TO app_task_worker;
GRANT UPDATE (status) ON TABLE app.tasks_user TO app_task_worker;
GRANT SELECT, INSERT ON TABLE app.comments_user TO app_task_worker;
GRANT UPDATE (content) ON TABLE app.comments_user TO app_task_worker;
GRANT USAGE, SELECT ON SEQUENCE app.comments_comment_id_seq TO app_task_worker;

-- Менеджер: бизнес-таблицы без доступа к access_logs.
GRANT SELECT ON TABLE app.departments, app.positions, app.projects, app.tasks, app.comments, app.task_history, app.users_safe TO app_manager;
GRANT INSERT, UPDATE ON TABLE app.projects TO app_manager;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE app.tasks TO app_manager;
GRANT SELECT, INSERT, UPDATE ON TABLE app.comments TO app_manager;
GRANT INSERT ON TABLE app.task_history TO app_manager;
GRANT USAGE, SELECT ON SEQUENCE
    app.projects_project_id_seq,
    app.tasks_task_id_seq,
    app.comments_comment_id_seq,
    app.task_history_history_id_seq
TO app_manager;

-- Администратор: полный доступ к схеме, включая аудит.
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA app TO app_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA app TO app_admin;
GRANT CREATE ON SCHEMA app TO app_admin;
GRANT app_audit_read TO app_admin;

-- DEFAULT PRIVILEGES для новых объектов, создаваемых app_admin.
ALTER DEFAULT PRIVILEGES FOR ROLE app_admin IN SCHEMA app
GRANT SELECT ON TABLES TO app_manager;
ALTER DEFAULT PRIVILEGES FOR ROLE app_admin IN SCHEMA app
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_admin;
ALTER DEFAULT PRIVILEGES FOR ROLE app_admin IN SCHEMA app
GRANT USAGE, SELECT ON SEQUENCES TO app_admin;

DROP TABLE IF EXISTS app.default_privileges_check;
SET ROLE app_admin;
CREATE TABLE app.default_privileges_check (
    check_id SERIAL PRIMARY KEY,
    note TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO app.default_privileges_check (note) VALUES ('default privileges test');
RESET ROLE;

SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'app'
  AND table_name = 'default_privileges_check'
ORDER BY grantee, privilege_type;

SELECT
    grantee,
    table_name,
    string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema = 'app'
  AND grantee IN ('app_user','app_manager','app_admin','app_task_worker','app_audit_read')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;

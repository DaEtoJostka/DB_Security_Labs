# ОБ_лр_09_vulnerable.py
# Уязвимые примеры. Нельзя использовать в реальном приложении.

def login_vulnerable(conn, username, password):
    sql = (
        "SELECT user_id, username, role_name FROM app.users "
        "WHERE username = '" + username + "' "
        "AND password_hash = '" + password + "' "
        "AND is_active = true"
    )
    return conn.execute(sql).fetchone()


def search_tasks_vulnerable(conn, query):
    sql = (
        "SELECT task_id, title, status FROM app.tasks "
        "WHERE title ILIKE '%" + query + "%' "
        "OR description ILIKE '%" + query + "%'"
    )
    return conn.execute(sql).fetchall()


def list_tasks_vulnerable(conn, sort_by):
    sql = "SELECT task_id, title, status FROM app.tasks ORDER BY " + sort_by
    return conn.execute(sql).fetchall()

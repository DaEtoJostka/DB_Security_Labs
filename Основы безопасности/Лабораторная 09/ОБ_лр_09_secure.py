# ОБ_лр_09_secure.py
# Исправленные варианты: параметризация + белый список для ORDER BY.

ALLOWED_SORT_COLUMNS = {
    "title": "title",
    "status": "status",
    "created_at": "created_at",
}


def login_secure(conn, username, password_hash):
    sql = '''
        SELECT user_id, username, role_name
        FROM app.users
        WHERE username = %s
          AND password_hash = %s
          AND is_active = true
    '''
    with conn.cursor() as cur:
        cur.execute(sql, (username, password_hash))
        return cur.fetchone()


def search_tasks_secure(conn, query):
    sql = '''
        SELECT task_id, title, status
        FROM app.tasks
        WHERE title ILIKE %s
           OR description ILIKE %s
    '''
    pattern = f"%{query}%"
    with conn.cursor() as cur:
        cur.execute(sql, (pattern, pattern))
        return cur.fetchall()


def list_tasks_secure(conn, sort_by):
    column = ALLOWED_SORT_COLUMNS.get(sort_by, "created_at")
    sql = f'''
        SELECT task_id, title, status
        FROM app.tasks
        ORDER BY {column}
    '''
    with conn.cursor() as cur:
        cur.execute(sql)
        return cur.fetchall()

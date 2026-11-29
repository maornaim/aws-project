import os
import psycopg2


def get_connection():

    connection = psycopg2.connect(
        host=os.environ["DB_HOST"],
        port=os.environ["DB_PORT"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        database=os.environ["DB_NAME"]
    )

    return connection


def insert_user(username, email, password_hash):
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            """
            INSERT INTO users (username, email, password_hash)
            VALUES (%s, %s, %s)
            """,
            (username, email, password_hash)
        )

        connection.commit()

    except Exception:
        if connection:
            connection.rollback()

        raise

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def find_user_by_username(username):
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            """
            SELECT id, username, password_hash
            FROM users
            WHERE username = %s
            """,
            (username,)
        )

        return cursor.fetchone()

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def save_high_score(user_id, score):
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            """
            INSERT INTO game_scores (user_id, high_score)
            VALUES (%s, %s)
            ON CONFLICT (user_id)
            DO UPDATE SET
                high_score = GREATEST(
                    game_scores.high_score,
                    EXCLUDED.high_score
                ),
                updated_at = CASE
                    WHEN EXCLUDED.high_score > game_scores.high_score
                    THEN CURRENT_TIMESTAMP
                    ELSE game_scores.updated_at
                END
            RETURNING high_score
            """,
            (user_id, score)
        )

        high_score = cursor.fetchone()[0]
        connection.commit()

        return high_score

    except Exception:
        if connection:
            connection.rollback()

        raise

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def fetch_leaderboard():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            """
            SELECT users.username, game_scores.high_score
            FROM game_scores
            JOIN users ON users.id = game_scores.user_id
            ORDER BY game_scores.high_score DESC, users.username ASC
            """
        )

        rows = cursor.fetchall()

        return [
            {"username": username, "high_score": high_score}
            for username, high_score in rows
        ]

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()


def fetch_users():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute(
            "SELECT id, username, email FROM users"
        )

        return cursor.fetchall()

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()

import os

from flask import Flask, render_template, request, jsonify, redirect, url_for, session
from database import (
    get_connection,
    insert_user,
    find_user_by_username,
    save_high_score,
    fetch_leaderboard,
    fetch_users,
)
from prometheus_flask_exporter import PrometheusMetrics
from psycopg2.errors import UniqueViolation
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)
app.secret_key = os.environ["SECRET_KEY"]
metrics = PrometheusMetrics(app, path=None)
metrics.start_http_server(8000)

@app.route("/")
def home():
    environment = os.getenv("APP_ENV") or "Development"
    registration_success = request.args.get("registered") == "1"

    return render_template(
        "index.html",
        environment=environment,
        registration_success=registration_success
    )


@app.route("/register", methods=["POST"])
def register():
    username = request.form.get("username", "").strip()
    email = request.form.get("email", "").strip()
    password = request.form.get("password", "")
    confirm_password = request.form.get("confirm_password", "")

    error = None

    if not username or not email or not password or not confirm_password:
        error = "יש למלא את כל השדות."
    elif "@" not in email:
        error = "כתובת הדואר אינה תקינה."
    elif password != confirm_password:
        error = "הסיסמאות אינן זהות."
    elif len(password) < 8:
        error = "הסיסמה חייבת להכיל לפחות 8 תווים."

    if error:
        return render_template(
            "index.html",
            environment=os.getenv("APP_ENV") or "Development",
            registration_error=error
        ), 400

    password_hash = generate_password_hash(password)

    try:
        insert_user(username, email, password_hash)
        return redirect(url_for("home", registered="1"))

    except UniqueViolation:
        return render_template(
            "index.html",
            environment=os.getenv("APP_ENV") or "Development",
            registration_error="שם המשתמש או כתובת הדואר כבר קיימים."
        ), 409

    except Exception:
        app.logger.exception("Registration failed")
        return render_template(
            "index.html",
            environment=os.getenv("APP_ENV") or "Development",
            registration_error="לא ניתן ליצור חשבון כרגע."
        ), 503


@app.route("/login", methods=["POST"])
def login():
    username = request.form.get("username", "").strip()
    password = request.form.get("password", "")

    if not username or not password:
        return render_template(
            "index.html",
            environment=os.getenv("APP_ENV") or "Development",
            login_error="יש למלא שם משתמש וסיסמה."
        ), 400

    user = find_user_by_username(username)

    if not user or not check_password_hash(user[2], password):
        return render_template(
            "index.html",
            environment=os.getenv("APP_ENV") or "Development",
            login_error="שם המשתמש או הסיסמה אינם נכונים."
        ), 401

    session.clear()
    session["user_id"] = user[0]
    session["username"] = user[1]

    return redirect(url_for("game"))


@app.route("/game")
def game():
    if "user_id" not in session:
        return redirect(url_for("home"))

    return render_template(
        "game.html",
        username=session["username"]
    )


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("home"))


@app.route("/score", methods=["POST"])
def save_score():
    if "user_id" not in session:
        return {"error": "Login is required"}, 401

    data = request.get_json(silent=True)

    if not data or "score" not in data:
        return {"error": "Score is required"}, 400

    score = data["score"]

    if isinstance(score, bool) or not isinstance(score, int):
        return {"error": "Score must be an integer"}, 400

    if score < 0 or score > 100000:
        return {"error": "Score is outside the allowed range"}, 400

    try:
        high_score = save_high_score(session["user_id"], score)
        return {"high_score": high_score}, 200

    except Exception:
        app.logger.exception("Failed to save score")
        return {"error": "Score could not be saved"}, 503


@app.route("/leaderboard")
def leaderboard():
    if "user_id" not in session:
        return {"error": "Login is required"}, 401

    try:
        players = fetch_leaderboard()

        return jsonify({
            "players": players,
            "current_user": session["username"]
        }), 200

    except Exception:
        app.logger.exception("Failed to load leaderboard")
        return {"error": "Leaderboard could not be loaded"}, 503


@app.route("/health")
def health():
    return {"status": "healthy"}, 200


@app.route("/ready")
def ready():
    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("SELECT 1")

        cursor.close()
        connection.close()

        return {"status": "ready"}, 200

    except Exception:
        return {"status": "not ready"}, 503


@app.route("/test-db")
def test_db():

    try:
        connection = get_connection()
        connection.close()

        return {"status": "Database connection OK"}, 200

    except Exception:
        app.logger.exception("Database connection failed")
        return {"error": "Database unavailable"}, 503


@app.route("/users", methods=["POST"])
def create_user():

    data = request.get_json(silent=True)

    if not data:
        return {"error": "JSON body is required"}, 400

    username = data.get("username")
    email = data.get("email")
    password = data.get("password")

    if not username or not email or not password:
        return {"error": "username, email and password are required"}, 400

    if "@" not in email:
        return {"error": "Email format is invalid"}, 400

    try:
        password_hash = generate_password_hash(password)
        insert_user(username, email, password_hash)

        return jsonify({
            "message": "User created"
        }), 201

    except UniqueViolation:
        app.logger.warning("Duplicate email rejected")
        return {"error": "Email already exists"}, 409

    except Exception:
        app.logger.exception("Failed to create user")
        return {"error": "Database unavailable"}, 503

@app.route("/users", methods=["GET"])
def get_users():
    try:
        users = fetch_users()

        return jsonify(users), 200

    except Exception:
        app.logger.exception("Failed to get users")
        return {"error": "Database unavailable"}, 503

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)

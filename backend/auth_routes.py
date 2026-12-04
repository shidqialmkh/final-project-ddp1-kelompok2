"""Authentication API routes for PINOT."""

import re
import sqlite3

from flask import Blueprint, jsonify, request
from werkzeug.security import check_password_hash, generate_password_hash

from backend.db import get_db_connection, initialize_database


auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")
EMAIL_PATTERN = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
MIN_PASSWORD_LENGTH = 8


@auth_bp.post("/register")
def register():
    """Validate registration details and create a user account."""
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400

    full_name = data.get("full_name")
    email = data.get("email")
    password = data.get("password")

    if not all(isinstance(value, str) for value in (full_name, email, password)):
        return jsonify(success=False, message="Nama, email, dan password wajib diisi."), 400

    full_name = full_name.strip()
    email = email.strip().lower()

    if not full_name:
        return jsonify(success=False, message="Nama lengkap wajib diisi."), 400
    if not EMAIL_PATTERN.fullmatch(email):
        return jsonify(success=False, message="Format email tidak valid."), 400
    if len(password) < MIN_PASSWORD_LENGTH:
        return jsonify(success=False, message="Password minimal 8 karakter."), 400

    initialize_database()
    password_hash = generate_password_hash(password)

    try:
        with get_db_connection() as connection:
            cursor = connection.execute(
                "INSERT INTO users (full_name, email, password_hash) VALUES (?, ?, ?)",
                (full_name, email, password_hash),
            )
            user_id = cursor.lastrowid
    except sqlite3.IntegrityError:
        return jsonify(success=False, message="Email sudah terdaftar."), 409

    return jsonify(
        success=True,
        message="Akun berhasil dibuat.",
        user={"id": user_id, "full_name": full_name, "email": email},
    ), 201


@auth_bp.post("/login")
def login():
    """Authenticate a user without exposing credential data."""
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400

    email = data.get("email")
    password = data.get("password")
    if not isinstance(email, str) or not isinstance(password, str):
        return jsonify(success=False, message="Email dan password wajib diisi."), 400

    email = email.strip().lower()
    if not EMAIL_PATTERN.fullmatch(email):
        return jsonify(success=False, message="Format email tidak valid."), 400
    if not password:
        return jsonify(success=False, message="Email dan password wajib diisi."), 400

    initialize_database()
    with get_db_connection() as connection:
        user = connection.execute(
            "SELECT id, full_name, email, password_hash FROM users WHERE email = ?",
            (email,),
        ).fetchone()

    if user is None or not check_password_hash(user["password_hash"], password):
        return jsonify(success=False, message="Email atau password salah."), 401

    return jsonify(
        success=True,
        message="Login berhasil.",
        user={"id": user["id"], "full_name": user["full_name"], "email": user["email"]},
    ), 200

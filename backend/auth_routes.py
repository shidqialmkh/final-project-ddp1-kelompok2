"""Flask routes backed by the same PINOT authentication store as the core API."""

from flask import Blueprint, jsonify, request

from backend.cashflow_api import CashFlowRepository, DEFAULT_DB_PATH


auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")
auth_repository: CashFlowRepository | None = None


def _repository() -> CashFlowRepository:
    global auth_repository
    if auth_repository is None:
        auth_repository = CashFlowRepository(DEFAULT_DB_PATH)
    return auth_repository


def _bearer_token() -> str:
    scheme, _, token = request.headers.get("Authorization", "").partition(" ")
    return token.strip() if scheme.lower() == "bearer" else ""


@auth_bp.post("/register")
def register():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400
    try:
        user = _repository().register_account(
            str(data.get("full_name", "")),
            str(data.get("email", "")),
            str(data.get("password", "")),
        )
        token = _repository().create_login_session(str(user["id"]))
        return jsonify(success=True, user=user, token=token), 201
    except ValueError as exc:
        status = 409 if "already registered" in str(exc).lower() else 400
        return jsonify(success=False, message=str(exc)), status


@auth_bp.post("/login")
def login():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400
    try:
        user = _repository().login_account(
            str(data.get("email", "")),
            str(data.get("password", "")),
            auto_provision_demo=False,
        )
        token = _repository().create_login_session(str(user["id"]))
        return jsonify(success=True, user=user, token=token), 200
    except ValueError as exc:
        return jsonify(success=False, message=str(exc)), 401


@auth_bp.post("/forgot-password")
def forgot_password():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400
    try:
        result = _repository().request_password_reset(str(data.get("email", "")))
        return jsonify(success=True, **result), 200
    except ValueError as exc:
        return jsonify(success=False, message=str(exc)), 400


@auth_bp.post("/reset-password")
def reset_password():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="Permintaan harus berisi JSON yang valid."), 400
    try:
        result = _repository().confirm_password_reset(
            str(data.get("email", "")),
            str(data.get("token", "")),
            str(data.get("new_password", "")),
        )
        return jsonify(success=True, **result), 200
    except ValueError as exc:
        return jsonify(success=False, message=str(exc)), 400


@auth_bp.post("/logout")
def logout():
    token = _bearer_token()
    if not token or not _repository().logout_session(token):
        return jsonify(success=False, message="Session is invalid or expired."), 401
    return jsonify(success=True, message="Signed out."), 200

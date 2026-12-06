"""Flask routes backed by the same PINOT account and data stores as the core API."""

from datetime import datetime

from flask import Blueprint, jsonify, request

from backend.cashflow_api import (
    CashFlowRepository,
    DEFAULT_DB_PATH,
    user_repository_for,
)


auth_bp = Blueprint("auth", __name__, url_prefix="/api/auth")
api_bp = Blueprint("api", __name__, url_prefix="/api")
auth_repository: CashFlowRepository | None = None


def _repository() -> CashFlowRepository:
    global auth_repository
    if auth_repository is None:
        auth_repository = CashFlowRepository(DEFAULT_DB_PATH)
    return auth_repository


def _bearer_token() -> str:
    scheme, _, token = request.headers.get("Authorization", "").partition(" ")
    return token.strip() if scheme.lower() == "bearer" else ""


def _authenticated_account_repository() -> CashFlowRepository | None:
    repository = _repository()
    user = repository.get_session_user(_bearer_token())
    return user_repository_for(repository, user) if user is not None else None


@api_bp.get("/bootstrap")
def bootstrap():
    repository = _repository()
    user = repository.get_session_user(_bearer_token())
    if user is None:
        return jsonify(success=False, message="Please sign in to continue."), 401

    now = datetime.now()
    year = request.args.get("year", default=now.year, type=int)
    month = request.args.get("month", default=now.month, type=int)
    if year is None or month is None or not 1 <= month <= 12:
        return jsonify(success=False, message="Invalid year or month."), 400
    period = request.args.get("period", default="weekly")

    account_repository = user_repository_for(repository, user)
    return jsonify(
        account_repository.build_bootstrap_payload(year, month, period=period)
    )


@api_bp.route("/profile", methods=["GET", "POST", "PUT"])
def profile():
    repository = _repository()
    user = repository.get_session_user(_bearer_token())
    if user is None:
        return jsonify(success=False, message="Please sign in to continue."), 401

    if request.method == "GET":
        return jsonify(success=True, user=user), 200

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    if "user_id" in data:
        return jsonify(success=False, message="User ID cannot be changed."), 400

    if request.method == "PUT" and ("full_name" in data or "email" in data):
        full_name = data.get("full_name")
        email = data.get("email")
        if not isinstance(full_name, str) or not isinstance(email, str):
            return jsonify(success=False, message="Name and email are required."), 400

        try:
            updated_user = repository.update_account_profile(
                str(user["id"]), full_name, email
            )
        except ValueError as exc:
            return jsonify(success=False, message=str(exc)), 400

        user_repository_for(repository, updated_user).set_user_name(
            str(updated_user["full_name"])
        )
        return jsonify(success=True, user=updated_user), 200

    if "preferences" in data and not isinstance(data["preferences"], dict):
        return jsonify(success=False, message="Preferences must be an object."), 400
    if "alert_thresholds" in data and not isinstance(
        data["alert_thresholds"], list
    ):
        return jsonify(success=False, message="Alert thresholds must be a list."), 400
    monthly_budget = data.get("monthly_budget_rp")
    if monthly_budget is not None and (
        isinstance(monthly_budget, bool)
        or not isinstance(monthly_budget, int)
        or monthly_budget < 0
    ):
        return jsonify(success=False, message="Monthly budget must be non-negative."), 400

    account_repository = user_repository_for(repository, user)
    if "user_name" in data:
        account_repository.set_user_name(str(data["user_name"]))
    if monthly_budget is not None:
        account_repository.set_monthly_budget(monthly_budget)
    if "alert_thresholds" in data:
        account_repository.set_alert_thresholds(data["alert_thresholds"])
    if "preferences" in data:
        account_repository.update_preferences(data["preferences"])
    return jsonify(
        success=True,
        user_name=account_repository.get_user_name(),
        monthly_budget_rp=account_repository.get_monthly_budget(),
        alert_thresholds=account_repository.get_alert_thresholds(),
        preferences=account_repository.get_preferences(),
    ), 200


@api_bp.post("/categories")
def create_category():
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    try:
        return jsonify(account_repository.add_category(data)), 201
    except ValueError as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.post("/transactions")
def create_transaction():
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    try:
        return jsonify(account_repository.upsert_transaction(data)), 201
    except (TypeError, ValueError) as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.route("/transactions/<transaction_id>", methods=["PUT", "DELETE"])
def transaction(transaction_id: str):
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    if request.method == "DELETE":
        deleted = account_repository.delete_transaction(transaction_id)
        return jsonify(deleted=deleted, id=transaction_id), 200

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    data["id"] = transaction_id
    try:
        return jsonify(account_repository.upsert_transaction(data)), 200
    except (TypeError, ValueError) as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.post("/budget")
def update_budget():
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    limit_rp = data.get("limit_rp")
    if isinstance(limit_rp, bool) or not isinstance(limit_rp, int):
        return jsonify(success=False, message="Monthly budget must be an integer."), 400
    try:
        return jsonify(monthly_budget_rp=account_repository.set_monthly_budget(limit_rp)), 200
    except ValueError as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.post("/savings-goals")
def create_savings_goal():
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    try:
        return jsonify(account_repository.upsert_savings_goal(data)), 201
    except (TypeError, ValueError) as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.route("/savings-goals/<goal_id>", methods=["PUT", "DELETE"])
def savings_goal(goal_id: str):
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    if request.method == "DELETE":
        deleted = account_repository.delete_savings_goal(goal_id)
        return jsonify(deleted=deleted, id=goal_id), 200

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    data["id"] = goal_id
    try:
        return jsonify(account_repository.upsert_savings_goal(data)), 200
    except (TypeError, ValueError) as exc:
        return jsonify(success=False, message=str(exc)), 400


@api_bp.post("/savings-goals/<goal_id>/contribute")
def contribute_to_savings_goal(goal_id: str):
    account_repository = _authenticated_account_repository()
    if account_repository is None:
        return jsonify(success=False, message="Please sign in to continue."), 401
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return jsonify(success=False, message="A valid JSON object is required."), 400
    try:
        updated_goal = account_repository.contribute_savings_goal(
            goal_id, int(data.get("amount_rp", 0))
        )
    except (TypeError, ValueError) as exc:
        return jsonify(success=False, message=str(exc)), 400
    if updated_goal is None:
        return jsonify(success=False, message="Savings goal not found."), 404
    return jsonify(updated_goal), 200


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

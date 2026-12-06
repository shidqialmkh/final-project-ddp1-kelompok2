from flask import Flask, render_template, request
from backend.auth_routes import api_bp, auth_bp

app = Flask(__name__)
app.register_blueprint(api_bp)
app.register_blueprint(auth_bp)


@app.after_request
def add_api_cors_headers(response):
    if request.path.startswith("/api/"):
        response.headers["Access-Control-Allow-Origin"] = "*"
        response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
        response.headers["Access-Control-Allow-Methods"] = (
            "GET, POST, PUT, DELETE, OPTIONS"
        )
    return response


# Landing Page
@app.route("/")
def landing():
    return render_template("landing.html")

# Login Page
@app.route("/login")
def login():
    return render_template("login.html")

# Sign Up Page
@app.route("/signup")
def signup():
    return render_template("signup.html")

# Forgot Password Page
@app.route("/forgot-password")
def forgot_password():
    return render_template("forgot_password.html")

if __name__ == "__main__":
    app.run(debug=True, port=5001)

from flask import Flask, render_template
from backend.auth_routes import auth_bp

app = Flask(__name__)
app.register_blueprint(auth_bp)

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
    app.run(debug=True)

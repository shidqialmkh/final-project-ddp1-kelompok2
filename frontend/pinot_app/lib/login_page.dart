import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'pinot_logo.dart';
import 'forgot_password.dart';
import 'cashflow_store.dart';
import 'main_shell.dart';

const Color primary = Color(0xFF2563EB);
const Color secondary = Color(0xFF0060AC);
const Color darkNavy = Color(0xFF0F172A);
const Color background = Color(0xFFF8FAFC);
const Color outline = Color(0xFFBEC6E0);

class LoginPage extends StatefulWidget {
  final bool showRegister;

  const LoginPage({super.key, this.showRegister = false});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class RegisterPage extends LoginPage {
  const RegisterPage({super.key}) : super(showRegister: true);
}

class _LoginPageState extends State<LoginPage> {
  bool obscurePassword = true;
  bool _isSubmitting = false;
  bool get isLogin => !widget.showRegister;

  final _formKey = GlobalKey<FormState>();

  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    fullNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = PinotPalette.of(context);
    return Scaffold(
      backgroundColor: p.scaffoldBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              children: [
                // BACK BUTTON
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Color(0xFF0F172A),
                      size: 21,
                    ),
                  ),
                ),

                // LOGO
                const PinotLogo(size: 43),

                const SizedBox(height: 10),

                Text(
                  'PINOT',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  'Spend Smart. Stay in Control.',
                  style: GoogleFonts.instrumentSans(
                    fontSize: 13,
                    color: p.textSecondary,
                  ),
                ),

                const SizedBox(height: 25),

                // AUTHENTICATION CARD
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                    boxShadow: p.isDark
                        ? const []
                        : [
                            BoxShadow(
                              color: darkNavy.withValues(alpha: 0.04),
                              blurRadius: 18,
                              offset: const Offset(0, 5),
                            ),
                          ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isLogin) ...[
                          _buildLabel('Full name'),
                          _buildInput(
                            controller: fullNameController,
                            hint: 'e.g. Nadia Kusuma',
                            icon: Icons.person_outline,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Full name cannot be empty!';
                              }

                              return null;
                            },
                          ),
                          const SizedBox(height: 17),
                        ],

                        _buildLabel('Email'),
                        _buildInput(
                          controller: emailController,
                          hint: 'nadia@domain.com',
                          icon: Icons.mail_outline,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Email cannot be empty!';
                            }

                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(value.trim())) {
                              return 'Please enter a valid email address';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 17),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildLabel(
                              isLogin ? 'Password' : 'Create password',
                            ),
                            if (isLogin)
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ForgotPasswordPage(),
                                    ),
                                  );
                                },
                                child: Text(
                                  'Forgot password?',
                                  style: GoogleFonts.instrumentSans(
                                    color: primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        _buildInput(
                          controller: passwordController,
                          hint: isLogin
                              ? 'Enter your password'
                              : 'Minimum 8 characters',
                          icon: Icons.lock_outline,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Password cannot be empty!';
                            }

                            if (value.length < 8) {
                              return 'Password must be at least 8 characters';
                            }

                            return null;
                          },
                          obscureText: obscurePassword,
                          suffix: IconButton(
                            onPressed: () {
                              setState(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 19,
                              color: const Color(0xFF6F778E),
                            ),
                          ),
                        ),

                        if (!isLogin) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Use at least 8 characters for your password.',
                            style: GoogleFonts.instrumentSans(
                              fontSize: 10,
                              color: const Color(0xFF6F778E),
                            ),
                          ),
                        ],
                        if (!isLogin) ...[
                          const SizedBox(height: 17),

                          _buildLabel('Confirm password'),
                          _buildInput(
                            controller: confirmPasswordController,
                            hint: 'Re-enter your password',
                            icon: Icons.lock_outline,
                            obscureText: obscurePassword,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please confirm your password';
                              }

                              if (value != passwordController.text) {
                                return 'Passwords do not match';
                              }

                              return null;
                            },
                          ),
                        ],

                        const SizedBox(height: 24),

                        // MAIN BUTTON
                        SizedBox(
                          width: double.infinity,
                          height: 49,
                          child: ElevatedButton(
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    if (!_formKey.currentState!.validate()) {
                                      return;
                                    }
                                    setState(() => _isSubmitting = true);
                                    final errorMsg = await CashFlowStore
                                        .instance
                                        .authenticateWithPython(
                                          isLogin: isLogin,
                                          fullName: fullNameController.text,
                                          email: emailController.text,
                                          password: passwordController.text,
                                        );
                                    if (!context.mounted) return;
                                    setState(() => _isSubmitting = false);

                                    if (errorMsg != null) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          backgroundColor: const Color(
                                            0xFFEF4444,
                                          ),
                                          content: Text(errorMsg),
                                        ),
                                      );
                                      return;
                                    }

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => const MainShell(),
                                      ),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: _isSubmitting
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Verifying...',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    isLogin ? 'Sign In' : 'Create Account',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 19),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  'Protected by end-to-end receipt encryption.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.instrumentSans(
                    fontSize: 10,
                    color: const Color(0xFF6F778E),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    final p = PinotPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffix,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final p = PinotPalette.of(context);
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      style: GoogleFonts.instrumentSans(fontSize: 12, color: p.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.instrumentSans(
          fontSize: 12,
          color: p.textSecondary.withValues(alpha: 0.7),
        ),
        prefixIcon: Icon(icon, size: 18, color: p.textSecondary),
        suffixIcon: suffix,
        filled: true,
        fillColor: p.nestedBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }
}

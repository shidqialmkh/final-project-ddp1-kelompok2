import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'cashflow_store.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController codeController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _codeRequested = false;
  bool _isSubmitting = false;

  static const Color primary = Color(0xFF2563EB);
  static const Color darkNavy = Color(0xFF0F172A);
  static const Color background = Color(0xFFF8FAFC);

  @override
  void dispose() {
    emailController.dispose();
    codeController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> sendResetLink() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      if (!_codeRequested) {
        final res = await CashFlowStore.instance.requestPasswordResetWithPython(
          emailController.text,
        );
        if (!mounted) return;
        if (res == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not reach the PINOT Python server.'),
            ),
          );
          return;
        }
        final code = res['reset_code']?.toString();
        if (code == null || code.isEmpty) {
          final message =
              (res['message'] ??
                      'Password recovery is not configured on this server.')
                  .toString();
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
          return;
        }
        setState(() => _codeRequested = true);
        final message =
            'Demo recovery code: $code. It expires in 15 minutes and was not emailed.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
        return;
      }

      final res = await CashFlowStore.instance.resetPasswordWithPython(
        email: emailController.text,
        code: codeController.text,
        newPassword: passwordController.text,
      );
      if (!mounted) return;
      if (res == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reach the PINOT Python server.'),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated. Sign in with your new password.'),
        ),
      );
      Navigator.pop(context);
    } on PythonApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 15),

                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: darkNavy,
                    ),
                  ),

                  const SizedBox(height: 35),

                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 55,
                          height: 55,
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Center(
                            child: Text(
                              'P',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'PINOT',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: darkNavy,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 55),

                  Text(
                    'Forgot Password?',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      color: darkNavy,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'Recovery requires the local demo recovery mode. Email delivery is not configured.',
                    style: GoogleFonts.instrumentSans(
                      fontSize: 14,
                      height: 1.6,
                      color: const Color(0xFF6F778E),
                    ),
                  ),

                  const SizedBox(height: 30),

                  Text(
                    'Email address',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: darkNavy,
                    ),
                  ),

                  const SizedBox(height: 9),

                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Email cannot be empty';
                      }

                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(value.trim())) {
                        return 'Please enter a valid email address';
                      }

                      return null;
                    },
                    decoration: InputDecoration(
                      hintText: 'e.g. nadia@domain.com',
                      prefixIcon: const Icon(Icons.email_outlined),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFBEC6E0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFBEC6E0)),
                      ),
                    ),
                  ),

                  if (_codeRequested) ...[
                    const SizedBox(height: 18),
                    Text(
                      'Recovery code',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: darkNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: codeController,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          value == null || value.trim().length != 6
                          ? 'Enter the 6-digit recovery code'
                          : null,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.pin_outlined),
                        hintText: '6-digit code',
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'New password',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: darkNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: passwordController,
                      obscureText: true,
                      validator: (value) => value == null || value.length < 8
                          ? 'Password must be at least 8 characters'
                          : null,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline),
                        hintText: 'At least 8 characters',
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Confirm new password',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: darkNavy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: confirmPasswordController,
                      obscureText: true,
                      validator: (value) => value != passwordController.text
                          ? 'Passwords do not match'
                          : null,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline),
                        hintText: 'Re-enter your new password',
                      ),
                    ),
                  ],

                  const SizedBox(height: 25),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : sendResetLink,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _isSubmitting
                            ? 'Please wait…'
                            : (_codeRequested
                                  ? 'Reset Password'
                                  : 'Get Recovery Code'),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ), // SafeArea
    );
  }
}

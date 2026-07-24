import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');

void main() => runApp(const SecureAuthApp());

class SecureAuthApp extends StatelessWidget {
  const SecureAuthApp({super.key});

  @override
  Widget build(BuildContext context) {
    final fragment = Uri.base.fragment;
    Widget home = const LoginPage();
    if (fragment.startsWith('/reset-password')) {
      home = ResetPasswordPage(initialToken: Uri.base.queryParameters['token'] ?? _tokenFromFragment(fragment));
    } else if (fragment.startsWith('/verify-email')) {
      home = VerifyEmailPage(initialToken: Uri.base.queryParameters['token'] ?? _tokenFromFragment(fragment));
    }

    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2563EB),
      brightness: Brightness.light,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SecureAuth Portal',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF6F8FC),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.4)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: const TextStyle(fontWeight: FontWeight.w700))),
      ),
      home: home,
    );
  }
}

String _tokenFromFragment(String fragment) {
  final uri = Uri.tryParse(fragment.replaceFirst('/', 'https://local/'));
  return uri?.queryParameters['token'] ?? '';
}

class ApiService {
  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final response = await http.post(
      Uri.parse('$apiBaseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    final data = _decodeResponse(response);

    if (response.statusCode >= 400) {
      throw Exception(_extractError(data, response.statusCode));
    }

    return data;
  }

  static Future<Map<String, dynamic>> get(
    String endpoint, {
    String? token,
  }) async {
    final response = await http.get(
      Uri.parse('$apiBaseUrl$endpoint'),
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );

    final data = _decodeResponse(response);

    if (response.statusCode >= 400) {
      throw Exception(_extractError(data, response.statusCode));
    }

    return data;
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    final body = response.body.trim();

    if (body.isEmpty) {
      return {};
    }

    try {
      final decoded = jsonDecode(body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }

      return {'message': decoded.toString()};
    } catch (_) {
      return {
        'message':
            'Server returned a non-JSON response '
            '(HTTP ${response.statusCode}).',
      };
    }
  }

  static String _extractError(
    Map<String, dynamic> data,
    int statusCode,
  ) {
    final message = data['message'];
    if (message != null && message.toString().trim().isNotEmpty) {
      return message.toString();
    }

    final detail = data['detail'];
    if (detail != null && detail.toString().trim().isNotEmpty) {
      return detail.toString();
    }

    final nonFieldErrors = data['non_field_errors'];
    if (nonFieldErrors is List && nonFieldErrors.isNotEmpty) {
      return nonFieldErrors.first.toString();
    }

    for (final entry in data.entries) {
      final value = entry.value;

      if (value is List && value.isNotEmpty) {
        return value.first.toString();
      }

      if (value is String && value.trim().isNotEmpty) {
        return value;
      }

      if (value is Map && value.isNotEmpty) {
        return value.values.join(', ');
      }
    }

    return 'Request failed with HTTP status $statusCode.';
  }
}


class TokenStorage {
  static Future<void> save(String access, String refresh) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('access', access);
    await p.setString('refresh', refresh);
  }

  static Future<String?> access() async => (await SharedPreferences.getInstance()).getString('access');
  static Future<String?> refresh() async => (await SharedPreferences.getInstance()).getString('refresh');
  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('access');
    await p.remove('refresh');
  }
}

class AuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF8FBFF), Color(0xFFEAF1FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;
                  final form = _AuthCard(title: title, subtitle: subtitle, child: child);
                  if (!wide) return form;
                  return Row(
                    children: [
                      const Expanded(child: _BrandPanel()),
                      const SizedBox(width: 28),
                      Expanded(child: form),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();
  @override
  Widget build(BuildContext context) => Container(
        height: 640,
        padding: const EdgeInsets.all(42),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF60A5FA)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.14), blurRadius: 32, offset: const Offset(0, 18))],
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LogoMark(),
            Spacer(),
            Text('SecureAuth Portal', style: TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900, height: 1.05)),
            SizedBox(height: 18),
            Text('A professional web authentication experience with secure sign-up, email verification, JWT login, and encrypted password storage.', style: TextStyle(color: Color(0xFFEFF6FF), fontSize: 17, height: 1.55)),
            SizedBox(height: 32),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _FeatureChip(icon: Icons.verified_user, label: 'Email verification'),
              _FeatureChip(icon: Icons.lock, label: 'Secure passwords'),
              _FeatureChip(icon: Icons.cloud_done, label: 'REST API + SSL'),
            ]),
          ],
        ),
      );
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();
  @override Widget build(BuildContext context) => Row(children: [Container(width: 52, height: 52, decoration: BoxDecoration(color: Colors.white.withOpacity(.16), borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.shield_rounded, color: Colors.white, size: 30)), const SizedBox(width: 14), const Text('SecureAuth', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800))]);
}

class _FeatureChip extends StatelessWidget {
  final IconData icon; final String label; const _FeatureChip({required this.icon, required this.label});
  @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: Colors.white.withOpacity(.15), borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white.withOpacity(.25))), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 8), Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]));
}

class _AuthCard extends StatelessWidget {
  final String title; final String subtitle; final Widget child; const _AuthCard({required this.title, required this.subtitle, required this.child});
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(34),
    decoration: BoxDecoration(color: Colors.white.withOpacity(.92), borderRadius: BorderRadius.circular(32), border: Border.all(color: Colors.white), boxShadow: [BoxShadow(color: Colors.black.withOpacity(.10), blurRadius: 34, offset: const Offset(0, 18))]),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _LogoMarkDark(), const SizedBox(height: 30),
      Text(title, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Color(0xFF111827))),
      const SizedBox(height: 8), Text(subtitle, style: const TextStyle(fontSize: 15.5, color: Color(0xFF6B7280), height: 1.5)),
      const SizedBox(height: 28), child,
    ]),
  );
}

class _LogoMarkDark extends StatelessWidget { const _LogoMarkDark(); @override Widget build(BuildContext context) => Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.shield_rounded, color: Color(0xFF2563EB))), const SizedBox(width: 10), const Text('SecureAuth', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF111827)))]); }

class MessageText extends StatelessWidget {
  final String text; final bool success; const MessageText(this.text, {super.key, this.success = false});
  @override Widget build(BuildContext context) => text.isEmpty ? const SizedBox.shrink() : Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: success ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(14), border: Border.all(color: success ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA))), child: Text(text, style: TextStyle(color: success ? const Color(0xFF047857) : const Color(0xFFDC2626), fontWeight: FontWeight.w700)));
}

class PasswordRules extends StatelessWidget {
  final String password; const PasswordRules({super.key, required this.password});
  bool get hasLength => password.length >= 8; bool get hasUpper => RegExp(r'[A-Z]').hasMatch(password); bool get hasLower => RegExp(r'[a-z]').hasMatch(password); bool get hasNumber => RegExp(r'[0-9]').hasMatch(password); bool get hasSpecial => RegExp(r'[^A-Za-z0-9]').hasMatch(password);
  int get score => [hasLength, hasUpper, hasLower, hasNumber, hasSpecial].where((x) => x).length;
  String get label => score <= 2 ? 'Weak' : score == 3 ? 'Fair' : score == 4 ? 'Good' : 'Strong';
  Widget row(bool ok, String text) => Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: ok ? const Color(0xFF059669) : const Color(0xFF9CA3AF)), const SizedBox(width: 8), Flexible(child: Text(text, style: const TextStyle(color: Color(0xFF4B5563))))]));
  @override Widget build(BuildContext context) => Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE5E7EB))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Password strength: $label', style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 8), LinearProgressIndicator(value: score / 5, minHeight: 7, borderRadius: BorderRadius.circular(999)), row(hasLength, 'Minimum 8 characters'), row(hasUpper, 'One uppercase letter'), row(hasLower, 'One lowercase letter'), row(hasNumber, 'One number'), row(hasSpecial, 'One special character')]));
}

class AppTextField extends StatelessWidget {
  final TextEditingController controller; final String label; final IconData icon; final bool obscure; final TextInputType? keyboard; final Widget? suffix; final ValueChanged<String>? onChanged;
  const AppTextField({super.key, required this.controller, required this.label, required this.icon, this.obscure = false, this.keyboard, this.suffix, this.onChanged});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextField(controller: controller, obscureText: obscure, keyboardType: keyboard, onChanged: onChanged, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), suffixIcon: suffix)));
}

class LoginPage extends StatefulWidget { const LoginPage({super.key}); @override State<LoginPage> createState() => _LoginPageState(); }
class _LoginPageState extends State<LoginPage> { final email = TextEditingController(); final password = TextEditingController(); bool hide = true, loading = false; String message = '';
  Future<void> login() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/login/', {'email': email.text.trim(), 'password': password.text}); await TokenStorage.save(data['access'], data['refresh']); if (!mounted) return; Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const ProfilePage())); } catch (e) { setState(() => message = e.toString().replaceFirst('Exception: ', '')); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Welcome back', subtitle: 'Sign in with your verified email account to continue.', child: Column(children: [AppTextField(controller: email, label: 'Email address', icon: Icons.mail_outline, keyboard: TextInputType.emailAddress), AppTextField(controller: password, label: 'Password', icon: Icons.lock_outline, obscure: hide, suffix: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide))), MessageText(message), FilledButton(onPressed: loading ? null : login, child: Text(loading ? 'Signing in...' : 'Sign In')), const SizedBox(height: 14), Wrap(alignment: WrapAlignment.center, spacing: 8, children: [TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupPage())), child: const Text('Create account')), TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordPage())), child: const Text('Forgot password?')), TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ResendVerificationPage())), child: const Text('Resend verification'))]) ]));
}

class SignupPage extends StatefulWidget { const SignupPage({super.key}); @override State<SignupPage> createState() => _SignupPageState(); }
class _SignupPageState extends State<SignupPage> { final name = TextEditingController(), email = TextEditingController(), password = TextEditingController(), confirm = TextEditingController(); bool hide = true, loading = false; String message = ''; bool success = false;
  Future<void> signup() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/signup/', {'name': name.text.trim(), 'email': email.text.trim(), 'password': password.text, 'confirm_password': confirm.text}); setState(() { message = data['message']; success = true; }); } catch (e) { setState(() { message = e.toString().replaceFirst('Exception: ', ''); success = false; }); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Create account', subtitle: 'Register once, verify your email, then sign in securely.', child: Column(children: [AppTextField(controller: name, label: 'Full name', icon: Icons.person_outline), AppTextField(controller: email, label: 'Email address', icon: Icons.mail_outline, keyboard: TextInputType.emailAddress), AppTextField(controller: password, label: 'Password', icon: Icons.lock_outline, obscure: hide, onChanged: (_) => setState(() {}), suffix: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide))), PasswordRules(password: password.text), const SizedBox(height: 14), AppTextField(controller: confirm, label: 'Confirm password', icon: Icons.lock_reset_outlined, obscure: true), MessageText(message, success: success), FilledButton(onPressed: loading ? null : signup, child: Text(loading ? 'Creating account...' : 'Create Account')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back to sign in'))]));
}

class ForgotPasswordPage extends StatefulWidget { const ForgotPasswordPage({super.key}); @override State<ForgotPasswordPage> createState() => _ForgotPasswordPageState(); }
class _ForgotPasswordPageState extends State<ForgotPasswordPage> { final email = TextEditingController(); String message = ''; bool loading = false;
  Future<void> send() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/forgot-password/', {'email': email.text.trim()}); setState(() => message = data['message']); } catch (e) { setState(() => message = e.toString().replaceFirst('Exception: ', '')); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Reset access', subtitle: 'Enter your email and we will send a secure reset link.', child: Column(children: [AppTextField(controller: email, label: 'Email address', icon: Icons.mail_outline), MessageText(message, success: message.isNotEmpty), FilledButton(onPressed: loading ? null : send, child: Text(loading ? 'Sending...' : 'Send Reset Link')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back'))]));
}

class ResetPasswordPage extends StatefulWidget { final String initialToken; const ResetPasswordPage({super.key, this.initialToken = ''}); @override State<ResetPasswordPage> createState() => _ResetPasswordPageState(); }
class _ResetPasswordPageState extends State<ResetPasswordPage> { late final token = TextEditingController(text: widget.initialToken); final password = TextEditingController(), confirm = TextEditingController(); bool hide = true, loading = false; String message = ''; bool success = false;
  Future<void> reset() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/reset-password/', {'token': token.text.trim(), 'password': password.text, 'confirm_password': confirm.text}); setState(() { message = data['message']; success = true; }); } catch (e) { setState(() { message = e.toString().replaceFirst('Exception: ', ''); success = false; }); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Set new password', subtitle: 'Use the reset token from your email to secure your account.', child: Column(children: [AppTextField(controller: token, label: 'Reset token', icon: Icons.key_outlined), AppTextField(controller: password, label: 'New password', icon: Icons.lock_outline, obscure: hide, onChanged: (_) => setState(() {}), suffix: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide))), PasswordRules(password: password.text), const SizedBox(height: 14), AppTextField(controller: confirm, label: 'Confirm new password', icon: Icons.lock_reset_outlined, obscure: true), MessageText(message, success: success), FilledButton(onPressed: loading ? null : reset, child: Text(loading ? 'Resetting...' : 'Reset Password')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage())), child: const Text('Back to sign in'))]));
}

class VerifyEmailPage extends StatefulWidget { final String initialToken; const VerifyEmailPage({super.key, this.initialToken = ''}); @override State<VerifyEmailPage> createState() => _VerifyEmailPageState(); }
class _VerifyEmailPageState extends State<VerifyEmailPage> { late final token = TextEditingController(text: widget.initialToken); String message = ''; bool loading = false, success = false;
  @override void initState() { super.initState(); if (widget.initialToken.isNotEmpty) { token.text = widget.initialToken; WidgetsBinding.instance.addPostFrameCallback((_) => verify()); } }
  Future<void> verify() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/verify-email/', {'token': token.text.trim()}); setState(() { message = data['message']; success = true; }); } catch (e) { setState(() { message = e.toString().replaceFirst('Exception: ', ''); success = false; }); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Verify email', subtitle: 'Confirm your email address before signing in.', child: Column(children: [AppTextField(controller: token, label: 'Verification token', icon: Icons.verified_outlined), MessageText(message, success: success), FilledButton(onPressed: loading ? null : verify, child: Text(loading ? 'Verifying...' : 'Verify Email')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage())), child: const Text('Back to sign in'))]));
}

class ResendVerificationPage extends StatefulWidget { const ResendVerificationPage({super.key}); @override State<ResendVerificationPage> createState() => _ResendVerificationPageState(); }
class _ResendVerificationPageState extends State<ResendVerificationPage> { final email = TextEditingController(); String message = ''; bool loading = false;
  Future<void> resend() async { setState(() { loading = true; message = ''; }); try { final data = await ApiService.post('/api/auth/resend-verification/', {'email': email.text.trim()}); setState(() => message = data['message']); } catch (e) { setState(() => message = e.toString().replaceFirst('Exception: ', '')); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Resend verification', subtitle: 'Request a new verification message for your account.', child: Column(children: [AppTextField(controller: email, label: 'Email address', icon: Icons.mail_outline), MessageText(message, success: message.isNotEmpty), FilledButton(onPressed: loading ? null : resend, child: Text(loading ? 'Sending...' : 'Send Verification Email')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back'))]));
}

class ChangePasswordPage extends StatefulWidget { const ChangePasswordPage({super.key}); @override State<ChangePasswordPage> createState() => _ChangePasswordPageState(); }
class _ChangePasswordPageState extends State<ChangePasswordPage> { final current = TextEditingController(), password = TextEditingController(), confirm = TextEditingController(); bool hide = true, loading = false; String message = ''; bool success = false;
  Future<void> change() async { setState(() { loading = true; message = ''; }); try { final access = await TokenStorage.access(); final data = await ApiService.post('/api/auth/change-password/', {'current_password': current.text, 'new_password': password.text, 'confirm_new_password': confirm.text}, token: access); setState(() { message = data['message']; success = true; }); } catch (e) { setState(() { message = e.toString().replaceFirst('Exception: ', ''); success = false; }); } finally { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Change password', subtitle: 'Update your password while keeping your account secure.', child: Column(children: [AppTextField(controller: current, label: 'Current password', icon: Icons.lock_clock_outlined, obscure: true), AppTextField(controller: password, label: 'New password', icon: Icons.lock_outline, obscure: hide, onChanged: (_) => setState(() {}), suffix: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide))), PasswordRules(password: password.text), const SizedBox(height: 14), AppTextField(controller: confirm, label: 'Confirm new password', icon: Icons.lock_reset_outlined, obscure: true), MessageText(message, success: success), FilledButton(onPressed: loading ? null : change, child: Text(loading ? 'Updating...' : 'Change Password')), const SizedBox(height: 12), TextButton(onPressed: () => Navigator.pop(context), child: const Text('Back'))]));
}

class ProfilePage extends StatefulWidget { const ProfilePage({super.key}); @override State<ProfilePage> createState() => _ProfilePageState(); }
class _ProfilePageState extends State<ProfilePage> { Map<String, dynamic>? profile; String message = ''; bool loading = false;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { setState(() => loading = true); try { final access = await TokenStorage.access(); final data = await ApiService.get('/api/user/profile/', token: access); setState(() => profile = data); } catch (e) { setState(() => message = e.toString().replaceFirst('Exception: ', '')); } finally { if (mounted) setState(() => loading = false); } }
  Future<void> logout() async { try { final access = await TokenStorage.access(); final refresh = await TokenStorage.refresh(); if (access != null && refresh != null) await ApiService.post('/api/auth/logout/', {'refresh': refresh}, token: access); } catch (_) {} await TokenStorage.clear(); if (!mounted) return; Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage())); }
  @override Widget build(BuildContext context) => AuthScaffold(title: 'Account dashboard', subtitle: 'Your verified profile and account controls.', child: Column(children: [if (loading) const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()), if (profile != null) Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE5E7EB))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(profile!['name'] ?? '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)), const SizedBox(height: 8), Text(profile!['email'] ?? '', style: const TextStyle(color: Color(0xFF4B5563))), const SizedBox(height: 12), Chip(avatar: Icon((profile!['is_email_verified'] ?? false) ? Icons.verified : Icons.warning_amber_rounded, size: 18), label: Text((profile!['is_email_verified'] ?? false) ? 'Email verified' : 'Email not verified'))])), MessageText(message), const SizedBox(height: 18), FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordPage())), icon: const Icon(Icons.password_outlined), label: const Text('Change Password')), const SizedBox(height: 10), TextButton.icon(onPressed: logout, icon: const Icon(Icons.logout), label: const Text('Logout'))]));
}

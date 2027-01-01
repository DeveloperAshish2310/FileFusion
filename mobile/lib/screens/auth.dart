import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../data/api.dart';
import '../data/session.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import '../widgets/panel.dart' show BrandMark;
import 'links.dart' show openLink;

/// Login, register and the 2FA code.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _username = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController(),
      _code = TextEditingController();
  late final _server = TextEditingController(text: App.instance.session.server);
  bool _register = false, _busy = false, _showPassword = false, _showServer = false;
  String? _challenge, _error;
  bool _codeByEmail = false;

  @override
  void dispose() {
    for (final c in [_name, _username, _email, _password, _code, _server]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final server = Session.cleanServer(_server.text);
    if (server == null) return setState(() => _error = 'The server address must start with https://');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = Api(server);
      final device = {'device_name': '${Platform.operatingSystem} phone'};
      final Json reply;
      if (_challenge != null) {
        reply = await api.post('/app/login/2fa', {'challenge': _challenge, 'code': _code.text.trim(), ...device});
      } else if (_register) {
        reply = await api.post('/app/register', {
          'name': _name.text.trim(),
          'username': _username.text.trim(),
          'email': _email.text.trim(),
          'password': _password.text,
          'password_confirmation': _password.text,
          ...device,
        });
      } else {
        reply = await api.post('/app/login', {'email': _email.text.trim(), 'password': _password.text, ...device});
      }

      if (reply['two_factor'] case final Json step) {
        setState(() {
          _challenge = step['challenge'] as String;
          _codeByEmail = step['email'] == true;
        });
        return;
      }
      final token = reply['token'] as String?;
      if (token == null) throw ApiException('This does not look like a FileFusion server.');
      final email = (reply['user'] as Json)['email'] as String;
      if (App.instance.wouldReplaceData(server, email)) {
        if (!mounted ||
            !await confirm(context, 'Replace the data on this phone?', 'Another account has changes here that were never synced. Signing in as $email removes them.', 'Replace')) {
          return;
        }
      }
      await App.instance.signedInAs(server, token, email);
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          if (e.status == 410) _challenge = null;
        });
      }
    } catch (e) {
      debugPrint('Sign in failed: $e');
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() => attempt(context, () async {
    await Api(Session.cleanServer(_server.text)!).post('/app/login/2fa/resend', {'challenge': _challenge});
    if (mounted) toast(context, 'A new code is on its way');
  });

  Widget _field(
    TextEditingController controller,
    String label,
    String hint,
    IconData icon, {
    TextInputType? type,
    String? autofill,
    String? Function(String?)? check,
    bool last = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Labeled(
      label,
      TextFormField(
        controller: controller,
        keyboardType: type,
        autocorrect: false,
        autofillHints: [?autofill],
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: last ? (_) => _submit() : null,
        decoration: InputDecoration(hintText: hint, prefixIcon: Icon(icon, size: 17)),
        validator: check ?? notEmpty,
      ),
    ),
  );

  void _switch(bool register) => setState(() {
    _register = register;
    _error = null;
  });

  @override
  Widget build(BuildContext context) => Theme(
    data: appTheme(Brightness.dark), // the website's sign-in page is always dark
    child: AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    const ff = Ff.dark;
    final asksCode = _challenge != null;
    return Scaffold(
      backgroundColor: const Color(0xFF08090F),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    children: [
                      if (!asksCode)
                        Container(
                          width: 204,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: ff.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: ff.border),
                          ),
                          child: Row(
                            children: [
                              for (final (label, register) in const [('Sign in', false), ('Sign up', true)])
                                Expanded(
                                  child: Semantics(
                                    button: true,
                                    selected: _register == register,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => _switch(register),
                                      child: Container(
                                        height: 38,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(gradient: _register == register ? accentGradient : null, borderRadius: BorderRadius.circular(8)),
                                        child: Text(
                                          label,
                                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _register == register ? Colors.white : ff.textSoft),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
                        decoration: BoxDecoration(
                          color: ff.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: ff.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(child: BrandMark(size: 58)),
                            const SizedBox(height: 20),
                            Text(asksCode ? 'Enter Your Code' : (_register ? 'Create Account' : 'Welcome Back'), textAlign: TextAlign.center, style: heading(27)),
                            const SizedBox(height: 8),
                            Text(
                              asksCode
                                  ? (_codeByEmail
                                        ? 'We emailed you a code. Your authenticator app or a recovery code also works.'
                                        : 'Use your authenticator app or a recovery code.')
                                  : (_register ? 'Enter your details to get started' : 'Enter your credentials to continue'),
                              textAlign: TextAlign.center,
                              style: TextStyle(height: 1.5, color: ff.textSoft),
                            ),
                            const SizedBox(height: 28),
                            if (asksCode)
                              _field(_code, 'Code', '123456', LucideIcons.keyRound, type: TextInputType.visiblePassword, autofill: AutofillHints.oneTimeCode, last: true)
                            else ...[
                              if (_register) ...[
                                _field(_name, 'Name', 'Your name', LucideIcons.user, autofill: AutofillHints.name),
                                _field(_username, 'Username', 'username', LucideIcons.atSign, autofill: AutofillHints.newUsername),
                              ],
                              _field(
                                _email,
                                'Email Address',
                                'you@company.com',
                                LucideIcons.mail,
                                type: TextInputType.emailAddress,
                                autofill: AutofillHints.email,
                                check: (v) => v != null && v.contains('@') ? null : 'Please enter your email',
                              ),
                              Labeled(
                                'Password',
                                TextFormField(
                                  controller: _password,
                                  obscureText: !_showPassword,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    hintText: _register ? 'Min 6 characters' : '••••••••••',
                                    prefixIcon: const Icon(LucideIcons.lock, size: 17),
                                    suffixIcon: IconButton(
                                      tooltip: _showPassword ? 'Hide password' : 'Show password',
                                      icon: Icon(_showPassword ? LucideIcons.eyeOff : LucideIcons.eye, size: 17),
                                      onPressed: () => setState(() => _showPassword = !_showPassword),
                                    ),
                                  ),
                                  validator: (v) => (v ?? '').length >= (_register ? 6 : 1) ? null : (_register ? 'Use at least 6 characters' : 'Please enter your password'),
                                ),
                              ),
                            ],
                            if (!asksCode && !_register)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                  onPressed: () => openLink(context, '${Session.cleanServer(_server.text) ?? defaultServer}/forgot-password'),
                                  child: const Text('Forgot password?'),
                                ),
                              ),
                            if (_showServer)
                              Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: _field(_server, 'Server Address', 'https://files.example.com', LucideIcons.server, type: TextInputType.url),
                              ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(_error!, style: TextStyle(color: ff.danger)),
                              ),
                            const SizedBox(height: 16),
                            GradientButton(
                              _busy ? 'Please wait...' : (asksCode ? 'Continue' : (_register ? 'Create Account' : 'Sign In')),
                              icon: LucideIcons.logIn,
                              wide: true,
                              onTap: _busy ? null : _submit,
                            ),
                            const SizedBox(height: 14),
                            if (asksCode) ...[
                              if (_codeByEmail) TextButton(onPressed: _resend, child: const Text('Send a new code')),
                              TextButton(onPressed: () => setState(() => _challenge = null), child: const Text('Back')),
                            ] else
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(_register ? 'Already have an account?' : "Don't have an account?", style: TextStyle(fontSize: 13.5, color: ff.textSoft)),
                                  TextButton(
                                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 40)),
                                    onPressed: () => _switch(!_register),
                                    child: Text(_register ? 'Sign in' : 'Sign up'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!_showServer && !asksCode)
                        TextButton(
                          onPressed: () => setState(() => _showServer = true),
                          child: Text('Server: ${Uri.parse(_server.text).host}', style: TextStyle(fontSize: 12, color: ff.textSoft)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

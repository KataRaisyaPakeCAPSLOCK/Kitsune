import 'package:flutter/material.dart';

import '../../../core/widgets/kitsune_mark.dart';
import '../data/auth_service.dart';

const _background = Color(0xFF0D0B13);
const _surface = Color(0xFF1D1726);
const _muted = Color(0xFFA69BAF);
const _accent = Color(0xFFF178A7);

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.onAuthenticated,
    required this.auth,
    super.key,
  });

  final ValueChanged<KitsuneUser> onAuthenticated;
  final KitsuneAuth auth;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _creatingAccount = false;
  bool _hidePassword = true;
  bool _submitting = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting || !_formKey.currentState!.validate()) return;
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _submitting = true;
      _message = null;
    });

    try {
      final user = _creatingAccount
          ? await widget.auth.signUp(username, password)
          : await widget.auth.signIn(username, password);
      if (!mounted) return;
      widget.onAuthenticated(user);
    } on KitsuneAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _message = error.message;
        _messageIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _message = 'Terjadi kesalahan. Coba lagi.';
        _messageIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: KitsuneMark(size: 92)),
                      const SizedBox(height: 22),
                      Text(
                        _creatingAccount
                            ? 'Buat akun Kitsune'
                            : 'Masuk ke Kitsune',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _creatingAccount
                            ? 'Buat nama pengguna dan password untuk mulai.'
                            : 'Masuk untuk lanjut menikmati koleksi anime.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _muted, fontSize: 13, height: 1.45),
                      ),
                      const SizedBox(height: 30),
                      _label('Username'),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const ValueKey('username-field'),
                        controller: _usernameController,
                        enabled: !_submitting,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.none,
                        autocorrect: false,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration(
                          hint: 'Masukkan username',
                          icon: Icons.person_outline_rounded,
                        ),
                        validator: (value) {
                          final username = value?.trim() ?? '';
                          if (username.isEmpty) return 'Username wajib diisi';
                          if (username.length < 3) {
                            return 'Username minimal 3 karakter';
                          }
                          if (!RegExp(r'^[a-zA-Z0-9._-]+$')
                              .hasMatch(username)) {
                            return 'Gunakan huruf, angka, titik, atau garis bawah';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      _label('Password'),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const ValueKey('password-field'),
                        controller: _passwordController,
                        enabled: !_submitting,
                        obscureText: _hidePassword,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration(
                          hint: 'Masukkan password',
                          icon: Icons.lock_outline_rounded,
                        ).copyWith(
                          suffixIcon: IconButton(
                            tooltip: _hidePassword
                                ? 'Tampilkan password'
                                : 'Sembunyikan password',
                            onPressed: () =>
                                setState(() => _hidePassword = !_hidePassword),
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: _muted,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if ((value ?? '').length < 8) {
                            return 'Password minimal 8 karakter';
                          }
                          return null;
                        },
                      ),
                      if (_message case final message?) ...[
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(
                            message,
                            key: ValueKey(message),
                            style: TextStyle(
                              color: _messageIsError
                                  ? const Color(0xFFFF9B9B)
                                  : const Color(0xFF8DDFC1),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            gradient: const LinearGradient(
                              colors: [Color(0xFFED699F), Color(0xFF8952B6)],
                            ),
                          ),
                          child: ElevatedButton(
                            key: const ValueKey('submit-auth-button'),
                            onPressed: _submitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.transparent,
                              disabledBackgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15)),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _creatingAccount ? 'Buat akun' : 'Masuk',
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 17),
                      Center(
                        child: TextButton(
                          key: const ValueKey('create-account-button'),
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                    _creatingAccount = !_creatingAccount;
                                    _message = null;
                                  }),
                          style: TextButton.styleFrom(
                              foregroundColor: _accent,
                              minimumSize: const Size(44, 44)),
                          child: Text(_creatingAccount
                              ? 'Sudah punya akun? Masuk'
                              : 'Belum punya akun? Buat akun'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.auth.isRemote
                            ? 'Username dan password disimpan aman di Supabase. '
                                'Favorit dan riwayat tontonan tersinkron otomatis.'
                            : 'Akun hanya tersimpan selama sesi ini.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _muted, fontSize: 10, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            color: Color(0xFFE5DDEB),
            fontSize: 12,
            fontWeight: FontWeight.w600),
      );

  InputDecoration _inputDecoration(
          {required String hint, required IconData icon}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 13),
        prefixIcon: Icon(icon, color: _muted, size: 20),
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF31293A)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFF7777)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFF7777), width: 1.4),
        ),
      );
}

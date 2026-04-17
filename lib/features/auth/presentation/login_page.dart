import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../domain/auth_provider.dart';

/// Halaman masuk pengguna.
///
/// Menyediakan kolom email, kata sandi (dengan toggle tampil/sembunyikan),
/// tombol masuk, tombol Google Sign-In, tautan "Lupa Kata Sandi?", dan
/// tautan "Belum punya akun? Daftar".
///
/// Menggunakan [AuthNotifier] untuk operasi autentikasi dan [GoRouter]
/// untuk navigasi setelah berhasil masuk.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  /// Mengekstrak pesan yang dapat ditampilkan dari exception.
  String _extractMessage(Object e) {
    if (e is AppException) return e.message;
    final raw = e.toString();
    // Hapus prefix "Exception: " atau "AppException(...): " jika ada
    if (raw.startsWith('Exception: ')) return raw.substring(11);
    return raw;
  }

  // ── Handlers ─────────────────────────────────────────────────────────────

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authNotifierProvider.notifier).signInWithEmail(
          _emailController.text.trim(),
          _passwordController.text,
        );
  }

  Future<void> _handleGoogleSignIn() async {
    await ref.read(authNotifierProvider.notifier).signInWithGoogle();
  }

  void _handleForgotPassword() {
    context.push('/lupa-kata-sandi');
  }

  void _handleNavigateToRegister() {
    context.push('/daftar');
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Listener untuk menangani error dan navigasi.
    ref.listen(authNotifierProvider, (previous, next) {
      // Jika ada error, tampilkan SnackBar.
      if (next.error != null && next.error != previous?.error) {
        _showError(_extractMessage(next.error!));
      }
      // Jika login berhasil (user non-null), navigasi ke halaman beranda.
      if (next.user != null) {
        context.go('/beranda');
      }
    });

    final isLoading = ref.watch(
      authNotifierProvider.select((s) => s.isLoading),
    );

    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Header ──────────────────────────────────────────────
                  Text(
                    'Selamat Datang',
                    style: textTheme.headlineLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masuk ke akun Anda untuk melanjutkan',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  // ── Form ────────────────────────────────────────────────
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Email
                        Semantics(
                          label: 'Kolom email',
                          child: TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              hintText: 'contoh@email.com',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: Validators.validateEmail,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Kata sandi
                        Semantics(
                          label: 'Kolom kata sandi',
                          child: TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _handleLogin(),
                            decoration: InputDecoration(
                              labelText: 'Kata Sandi',
                              hintText: 'Minimal 8 karakter',
                              prefixIcon: const Icon(Icons.lock_outlined),
                              suffixIcon: Semantics(
                                label: _obscurePassword
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                button: true,
                                child: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            validator: Validators.validatePassword,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Lupa kata sandi
                        Align(
                          alignment: Alignment.centerRight,
                          child: Semantics(
                            label: 'Lupa kata sandi',
                            button: true,
                            child: TextButton(
                              onPressed: _handleForgotPassword,
                              child: const Text('Lupa Kata Sandi?'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Tombol masuk
                        Semantics(
                          label: 'Tombol masuk',
                          button: true,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : _handleLogin,
                            child: isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Masuk'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Divider
                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'atau',
                                style: textTheme.bodySmall,
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Tombol Google Sign-In
                        Semantics(
                          label: 'Masuk dengan Google',
                          button: true,
                          child: OutlinedButton.icon(
                            onPressed: isLoading ? null : _handleGoogleSignIn,
                            icon: const _GoogleIcon(),
                            label: const Text('Masuk dengan Google'),
                          ),
                        ),

                        // ── Tombol Login Demo (debug only) ───────────────
                        if (kDebugMode) ...[
                          const SizedBox(height: 24),
                          const _DemoLoginSection(),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Tautan daftar ────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Belum punya akun?',
                        style: textTheme.bodyMedium,
                      ),
                      Semantics(
                        label: 'Daftar akun baru',
                        button: true,
                        child: TextButton(
                          onPressed: _handleNavigateToRegister,
                          child: const Text('Daftar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Google icon widget
// ---------------------------------------------------------------------------

/// Ikon Google sederhana menggunakan teks berwarna.
class _GoogleIcon extends StatelessWidget {
  const _GoogleIcon();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: _GoogleLetterIcon(),
    );
  }
}

class _GoogleLetterIcon extends StatelessWidget {
  const _GoogleLetterIcon();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GoogleLogoPainter(),
    );
  }
}

/// Painter sederhana untuk logo Google (huruf G berwarna).
class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Lingkaran latar
    final bgPaint = Paint()..color = Colors.white;
    canvas.drawCircle(center, radius, bgPaint);

    // Huruf "G" disederhanakan sebagai teks
    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Demo Login Section (debug only)
// ---------------------------------------------------------------------------

/// Bagian login demo yang hanya muncul pada build debug.
/// Menyediakan tombol cepat untuk login sebagai pengguna atau penyelenggara demo.
class _DemoLoginSection extends ConsumerWidget {
  const _DemoLoginSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Label
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Login Demo (Debug)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 12),

        // Dua tombol demo berdampingan
        Row(
          children: [
            Expanded(
              child: _DemoLoginButton(
                label: 'Pengguna Demo',
                email: 'pengguna@demo.com',
                password: 'Demo1234',
                icon: Icons.person_outline,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DemoLoginButton(
                label: 'Penyelenggara',
                email: 'penyelenggara@demo.com',
                password: 'Demo1234',
                icon: Icons.manage_accounts_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DemoLoginButton extends ConsumerStatefulWidget {
  final String label;
  final String email;
  final String password;
  final IconData icon;

  const _DemoLoginButton({
    required this.label,
    required this.email,
    required this.password,
    required this.icon,
  });

  @override
  ConsumerState<_DemoLoginButton> createState() => _DemoLoginButtonState();
}

class _DemoLoginButtonState extends ConsumerState<_DemoLoginButton> {
  bool _loading = false;

  Future<void> _login() async {
    setState(() => _loading = true);
    try {
      await ref.read(authNotifierProvider.notifier).signInWithEmail(
            widget.email,
            widget.password,
          );
      if (mounted) context.go('/beranda');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Login demo gagal. Pastikan data dummy sudah dimuat.\n${e.toString()}',
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _loading ? null : _login,
      icon: _loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(widget.icon, size: 16),
      label: Text(widget.label, style: const TextStyle(fontSize: 12)),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
        ),
      ),
    );
  }
}

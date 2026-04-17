import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../domain/auth_provider.dart';

/// Halaman lupa kata sandi.
///
/// Menyediakan kolom email dan tombol "Kirim Tautan Reset" untuk mengirimkan
/// tautan reset kata sandi ke alamat email pengguna.
///
/// Menggunakan [AuthNotifier.sendPasswordResetEmail] untuk operasi reset.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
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

  String _extractMessage(Object e) {
    if (e is AppException) return e.message;
    final raw = e.toString();
    if (raw.startsWith('Exception: ')) return raw.substring(11);
    return raw;
  }

  // ── Handler ───────────────────────────────────────────────────────────────

  Future<void> _handleSendResetLink() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      await ref
          .read(authNotifierProvider.notifier)
          .sendPasswordResetEmail(_emailController.text.trim());

      if (mounted) {
        setState(() => _emailSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tautan reset kata sandi telah dikirim ke email Anda.',
            ),
          ),
        );
      }
    } catch (e) {
      _showError(_extractMessage(e));
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(
      authNotifierProvider.select((s) => s.isLoading),
    );

    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lupa Kata Sandi'),
        leading: Semantics(
          label: 'Kembali ke halaman masuk',
          button: true,
          child: const BackButton(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Ikon ────────────────────────────────────────────────
                  Semantics(
                    label: 'Ikon kunci',
                    image: true,
                    child: Icon(
                      Icons.lock_reset_outlined,
                      size: 72,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Header ──────────────────────────────────────────────
                  Text(
                    'Reset Kata Sandi',
                    style: textTheme.headlineLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan alamat email yang terdaftar. Kami akan mengirimkan tautan untuk mereset kata sandi Anda.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  if (_emailSent) ...[
                    // ── Status berhasil ──────────────────────────────────
                    Semantics(
                      label: 'Email berhasil dikirim',
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF057A55),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              color: Color(0xFF057A55),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Tautan reset kata sandi telah dikirim ke ${_emailController.text.trim()}. Silakan cek kotak masuk email Anda.',
                                style: textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF057A55),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      label: 'Kirim ulang tautan reset kata sandi',
                      button: true,
                      child: OutlinedButton(
                        onPressed: () => setState(() {
                          _emailSent = false;
                          _emailController.clear();
                        }),
                        child: const Text('Kirim Ulang'),
                      ),
                    ),
                  ] else ...[
                    // ── Form ────────────────────────────────────────────
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            label: 'Kolom email untuk reset kata sandi',
                            child: TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              autocorrect: false,
                              onFieldSubmitted: (_) => _handleSendResetLink(),
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                hintText: 'contoh@email.com',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: Validators.validateEmail,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Tombol kirim
                          Semantics(
                            label: 'Tombol kirim tautan reset kata sandi',
                            button: true,
                            child: ElevatedButton(
                              onPressed:
                                  isLoading ? null : _handleSendResetLink,
                              child: isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Kirim Tautan Reset'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // ── Tautan kembali ───────────────────────────────────────
                  Semantics(
                    label: 'Kembali ke halaman masuk',
                    button: true,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: const Text('Kembali ke Halaman Masuk'),
                    ),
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

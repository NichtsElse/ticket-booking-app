import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/booking_provider.dart';
import '../domain/profile_provider.dart';

/// Halaman profil pengguna lengkap dengan upload foto lintas platform,
/// pemilih tema (Sistem/Terang/Gelap), pengalih peran demo, dan riwayat tiket.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isEditing = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _startEdit(UserModel user) {
    _nameController.text = user.name;
    _phoneController.text = user.phone;
    setState(() => _isEditing = true);
  }

  Future<void> _saveProfile(UserModel user) async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await ref.read(profileNotifierProvider.notifier).updateProfile(
            user.id,
            name: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
          );
      if (mounted) {
        setState(() => _isEditing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppException.extractMessage(e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _pickAndUploadPhoto(UserModel user) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        imageQuality: 70,
      );
      if (picked == null) return;

      await ref
          .read(profileNotifierProvider.notifier)
          .uploadProfilePhoto(user.id, picked);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto profil diperbarui.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppException.extractMessage(e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda perlu masuk kembali untuk mengakses tiket dan pemesanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authNotifierProvider.notifier).signOut();
    }
  }

  Future<void> _toggleDemoRole(UserModel user) async {
    final nextRole = user.role == UserRole.penyelenggara
        ? UserRole.pengguna
        : UserRole.penyelenggara;
    try {
      await ref
          .read(profileNotifierProvider.notifier)
          .updateProfile(user.id, role: nextRole);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextRole == UserRole.penyelenggara
                  ? 'Peran diubah ke Penyelenggara — tab Penyelenggara kini aktif!'
                  : 'Peran diubah ke Pengguna biasa.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppException.extractMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = ref.watch(authStateProvider).valueOrNull;
    final authLoading =
        ref.watch(authNotifierProvider.select((s) => s.isLoading));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Saya'),
        actions: [
          if (authUser != null)
            IconButton(
              tooltip: 'Keluar',
              onPressed: authLoading ? null : _confirmSignOut,
              icon: authLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout_rounded),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: authUser == null
          ? AppEmptyState(
              icon: Icons.person_off_outlined,
              title: 'Anda belum masuk',
              actionLabel: 'Masuk',
              onAction: () => context.go(AppRoutes.masuk),
            )
          : _buildProfileBody(context, authUser),
    );
  }

  Widget _buildProfileBody(BuildContext context, UserModel authUser) {
    final profileAsync = ref.watch(userProfileProvider(authUser.id));
    final profileState = ref.watch(profileNotifierProvider);
    final bookingsAsync = ref.watch(userBookingsProvider(authUser.id));
    final themeMode = ref.watch(themeModeProvider);
    final isDemoMode = ref.watch(isDemoModeProvider);

    final user = profileAsync.valueOrNull ?? authUser;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final isOrganizer =
        user.role == UserRole.penyelenggara || user.role == UserRole.admin;

    return ResponsiveCenter(
      maxWidth: 740,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // ── Avatar & Identitas ──────────────────────────────────────────
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      _ProfileAvatar(
                        name: user.name,
                        photoUrl: user.photoUrl,
                        isUploading: profileState.isUploadingPhoto,
                      ),
                      Material(
                        color: cs.primary,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: IconButton(
                          tooltip: 'Ubah foto profil',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: profileState.isUploadingPhoto
                              ? null
                              : () => _pickAndUploadPhoto(user),
                          icon: Icon(
                            Icons.camera_alt_rounded,
                            size: 20,
                            color: cs.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user.name.isNotEmpty ? user.name : 'Pengguna TiketKu',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.mutedText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  StatusBadge(
                    label: isOrganizer ? 'Penyelenggara Acara' : 'Pengguna',
                    backgroundColor:
                        isOrganizer ? c.infoContainer : cs.primaryContainer,
                    foregroundColor: isOrganizer
                        ? c.onInfoContainer
                        : cs.onPrimaryContainer,
                    icon: isOrganizer
                        ? Icons.storefront_rounded
                        : Icons.person_rounded,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // ── Informasi Akun & Edit Form ──────────────────────────────────
          SectionHeader(
            title: 'Informasi Akun',
            actionLabel: _isEditing ? 'Batal' : 'Edit',
            onAction: () {
              if (_isEditing) {
                setState(() => _isEditing = false);
              } else {
                _startEdit(user);
              }
            },
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _isEditing
                  ? Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Lengkap',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: Validators.validateFullName,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Nomor Telepon',
                              hintText: '08xxxxxxxxxx',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: Validators.validatePhone,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: profileState.isLoading
                                  ? null
                                  : () => _saveProfile(user),
                              child: Text(
                                profileState.isLoading
                                    ? 'Menyimpan...'
                                    : 'Simpan Profil',
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        _ProfileRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Nama Lengkap',
                          value: user.name.isNotEmpty ? user.name : '-',
                        ),
                        const Divider(height: 18),
                        _ProfileRow(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: user.email,
                        ),
                        const Divider(height: 18),
                        _ProfileRow(
                          icon: Icons.phone_outlined,
                          label: 'Nomor Telepon',
                          value: user.phone.isNotEmpty
                              ? user.phone
                              : 'Belum diisi',
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 18),

          // ── Pengaturan Tampilan & Akses Cepat ───────────────────────────
          const SectionHeader(title: 'Tampilan & Preferensi'),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Tema Aplikasi', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded, size: 18),
                        label: Text('Sistem'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                        label: Text('Terang'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                        label: Text('Gelap'),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (sel) {
                      ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(sel.first);
                    },
                  ),
                ],
              ),
            ),
          ),

          if (isOrganizer || isDemoMode || kDebugMode) ...[
            const SizedBox(height: 18),
            const SectionHeader(title: 'Alat & Akses Cepat'),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (isOrganizer) ...[
                    ListTile(
                      leading: Icon(Icons.dashboard_outlined, color: cs.primary),
                      title: const Text('Panel Penyelenggara'),
                      subtitle: const Text('Kelola acara dan lihat statistik'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.go(AppRoutes.penyelenggara),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: cs.primary,
                      ),
                      title: const Text('Pemindai QR Tiket'),
                      subtitle: const Text('Verifikasi tiket di pintu masuk'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.pemindaiQr),
                    ),
                    const Divider(height: 1),
                  ],
                  if (isDemoMode) ...[
                    ListTile(
                      leading: Icon(
                        Icons.swap_horiz_rounded,
                        color: c.accent,
                      ),
                      title: Text(
                        isOrganizer
                            ? 'Beralih ke Mode Pembeli'
                            : 'Beralih ke Mode Penyelenggara (Demo)',
                      ),
                      subtitle: const Text(
                        'Uji fitur penyelenggara & pemindai QR secara instan',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _toggleDemoRole(user),
                    ),
                    if (kDebugMode) const Divider(height: 1),
                  ],
                  if (kDebugMode)
                    ListTile(
                      leading: Icon(
                        Icons.developer_mode_rounded,
                        color: c.mutedText,
                      ),
                      title: const Text('Pengaturan Developer'),
                      subtitle: const Text('Kelola mode demo & reset data'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(AppRoutes.pengaturanDeveloper),
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),
          SectionHeader(
            title: 'Pemesanan Terbaru',
            actionLabel: 'Lihat Semua',
            onAction: () => context.go(AppRoutes.tiketSaya),
          ),
          const SizedBox(height: 8),
          bookingsAsync.when(
            loading: () => const AppShimmer(width: double.infinity, height: 84),
            error: (err, _) => AppErrorState(error: err),
            data: (bookings) {
              if (bookings.isEmpty) {
                return Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Belum ada riwayat pemesanan.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: c.mutedText,
                      ),
                    ),
                  ),
                );
              }
              final recent = bookings.take(3).toList();
              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: recent.asMap().entries.map((entry) {
                    final b = entry.value;
                    return Column(
                      children: [
                        ListTile(
                          onTap: () => context.push('/tiket/${b.id}'),
                          title: Text(
                            b.eventName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${b.ticketTypeName} (${b.quantity}×) • ${AppFormatters.formatCurrencyOrFree(b.totalAmount)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: StatusBadge.booking(context, b.status),
                        ),
                        if (entry.key < recent.length - 1)
                          const Divider(height: 1),
                      ],
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final bool isUploading;

  const _ProfileAvatar({
    required this.name,
    required this.photoUrl,
    required this.isUploading,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final initial = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : 'U';

    Widget avatarContent;
    final url = photoUrl?.trim();
    if (url != null && url.startsWith('data:image')) {
      final comma = url.indexOf(',');
      if (comma != -1) {
        try {
          final bytes = base64Decode(url.substring(comma + 1));
          avatarContent = CircleAvatar(
            radius: 48,
            backgroundImage: MemoryImage(bytes),
          );
        } catch (_) {
          avatarContent = _fallbackCircle(cs, initial);
        }
      } else {
        avatarContent = _fallbackCircle(cs, initial);
      }
    } else if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      avatarContent = CircleAvatar(
        radius: 48,
        backgroundImage: CachedNetworkImageProvider(url),
      );
    } else {
      avatarContent = _fallbackCircle(cs, initial);
    }

    if (!isUploading) return avatarContent;
    return Stack(
      alignment: Alignment.center,
      children: [
        avatarContent,
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _fallbackCircle(ColorScheme cs, String initial) {
    return CircleAvatar(
      radius: 48,
      backgroundColor: cs.primaryContainer,
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: cs.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: context.appColors.mutedText),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelSmall),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

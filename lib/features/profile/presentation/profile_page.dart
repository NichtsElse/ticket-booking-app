import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../features/booking/domain/booking_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../domain/profile_provider.dart';

/// Halaman profil pengguna.
///
/// Menampilkan foto profil, nama lengkap, email, dan nomor telepon.
/// Menyediakan form edit nama dan telepon, fitur unggah foto profil,
/// serta tab riwayat pemesanan (placeholder untuk task 5.2).
///
/// Requirements: 2.1, 2.2, 2.4, 2.5
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  late TabController _tabController;
  bool _isEditing = false;
  bool _isLoggingOut = false;

  /// Filter status pemesanan yang aktif; null berarti tampilkan semua.
  BookingStatus? _selectedBookingFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : const Color(0xFF057A55),
      ),
    );
  }

  String _extractMessage(Object e) {
    if (e is AppException) return e.message;
    final raw = e.toString();
    if (raw.startsWith('Exception: ')) return raw.substring(11);
    return raw;
  }

  /// Mengisi controller form dengan data profil saat ini.
  void _populateForm(String name, String phone) {
    _nameController.text = name;
    _phoneController.text = phone;
  }

  // ── Handlers ─────────────────────────────────────────────────────────────

  /// Membuka image picker dan memvalidasi foto sebelum upload.
  Future<void> _handlePickPhoto(String userId) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );

    if (pickedFile == null) return;

    final file = File(pickedFile.path);

    // Validasi ukuran foto (maks 2MB) — Requirements 2.4
    final fileSize = await file.length();
    final sizeError = Validators.validatePhotoSize(fileSize);
    if (sizeError != null) {
      _showSnackBar(sizeError, isError: true);
      return;
    }

    // Validasi format foto (JPG/PNG) — Requirements 2.5
    final extension = pickedFile.path.split('.').last;
    final formatError = Validators.validatePhotoFormat(extension);
    if (formatError != null) {
      _showSnackBar(formatError, isError: true);
      return;
    }

    try {
      await ref
          .read(profileNotifierProvider.notifier)
          .uploadProfilePhoto(userId, file);
      _showSnackBar('Foto profil berhasil diperbarui.');
    } catch (e) {
      _showSnackBar(_extractMessage(e), isError: true);
    }
  }

  /// Menyimpan perubahan nama dan nomor telepon ke Firestore.
  Future<void> _handleSaveProfile(String userId) async {
    if (!_formKey.currentState!.validate()) return;

    try {
      await ref.read(profileNotifierProvider.notifier).updateProfile(
            userId,
            name: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
          );
      setState(() => _isEditing = false);
      // Requirements 2.2: tampilkan konfirmasi setelah update berhasil
      _showSnackBar('Profil berhasil diperbarui.');
    } catch (e) {
      _showSnackBar(_extractMessage(e), isError: true);
    }
  }

  // ── Logout Handlers ───────────────────────────────────────────────────────

  /// Menampilkan dialog konfirmasi logout.
  void _showLogoutDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar Akun?'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: _handleLogout,
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  /// Menangani proses logout.
  Future<void> _handleLogout() async {
    // Close dialog first
    Navigator.of(context).pop();

    // Show loading state
    setState(() => _isLoggingOut = true);

    try {
      await ref.read(authNotifierProvider.notifier).signOut();
      // Navigation handled automatically by GoRouter
      // Show success message
      if (mounted) {
        _showSnackBar('Berhasil keluar dari akun');
      }
    } catch (e) {
      // Error handling already done by auth provider
      // Error will be shown via SnackBar automatically
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        body: Center(child: Text('Terjadi kesalahan: ${e.toString()}')),
      ),
      data: (user) {
        if (user == null) {
          return const Scaffold(
            body: Center(child: Text('Pengguna tidak ditemukan.')),
          );
        }

        final profileAsync = ref.watch(userProfileProvider(user.id));

        return profileAsync.when(
          loading: () => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Scaffold(
            appBar: AppBar(title: const Text('Profil')),
            body: Center(
              child: Text(
                'Gagal memuat profil: ${e is AppException ? e.message : e.toString()}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (profile) {
            // Isi form saat pertama kali data dimuat dan belum dalam mode edit
            if (!_isEditing &&
                _nameController.text.isEmpty &&
                _phoneController.text.isEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _populateForm(profile.name, profile.phone);
              });
            }

            return _buildProfileScaffold(context, profile.id, profile);
          },
        );
      },
    );
  }

  Widget _buildProfileScaffold(
    BuildContext context,
    String userId,
    dynamic profile,
  ) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final notifierState = ref.watch(profileNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          if (!_isEditing)
            Semantics(
              label: 'Edit profil',
              button: true,
              child: IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit Profil',
                onPressed: () {
                  _populateForm(profile.name, profile.phone);
                  setState(() => _isEditing = true);
                },
              ),
            ),
          Semantics(
            label: 'Keluar dari akun',
            button: true,
            child: _isLoggingOut
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.logout_outlined),
                    tooltip: 'Keluar',
                    onPressed: _showLogoutDialog,
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Header profil ──────────────────────────────────────────────
          _ProfileHeader(
            userId: userId,
            name: profile.name,
            email: profile.email,
            photoUrl: profile.photoUrl,
            isUploadingPhoto: notifierState.isUploadingPhoto,
            onPickPhoto: () => _handlePickPhoto(userId),
          ),

          // ── Tab bar ────────────────────────────────────────────────────
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Informasi Profil'),
              Tab(text: 'Riwayat Pemesanan'),
            ],
          ),

          // ── Tab content ────────────────────────────────────────────────
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Informasi Profil
                _buildProfileInfoTab(
                  context,
                  userId,
                  profile,
                  textTheme,
                  notifierState,
                ),
                // Tab 2: Riwayat Pemesanan (task 5.2)
                _buildOrderHistoryTab(context, textTheme, userId),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab: Informasi Profil ─────────────────────────────────────────────────

  Widget _buildProfileInfoTab(
    BuildContext context,
    String userId,
    dynamic profile,
    TextTheme textTheme,
    ProfileNotifierState notifierState,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Email (read-only)
            _InfoField(
              label: 'Email',
              value: profile.email,
              icon: Icons.email_outlined,
            ),
            const SizedBox(height: 16),

            // Nama lengkap
            if (_isEditing) ...[
              Semantics(
                label: 'Kolom nama lengkap',
                child: TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    prefixIcon: Icon(Icons.person_outlined),
                  ),
                  validator: Validators.validateFullName,
                ),
              ),
              const SizedBox(height: 16),

              // Nomor telepon
              Semantics(
                label: 'Kolom nomor telepon',
                child: TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Telepon',
                    hintText: '08xxxxxxxxxx',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: Validators.validatePhone,
                ),
              ),
              const SizedBox(height: 24),

              // Tombol simpan dan batal
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label: 'Batal edit profil',
                      button: true,
                      child: OutlinedButton(
                        onPressed: notifierState.isLoading
                            ? null
                            : () => setState(() => _isEditing = false),
                        child: const Text('Batal'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      label: 'Simpan perubahan profil',
                      button: true,
                      child: ElevatedButton(
                        onPressed: notifierState.isLoading
                            ? null
                            : () => _handleSaveProfile(userId),
                        child: notifierState.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Simpan Perubahan'),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              _InfoField(
                label: 'Nama Lengkap',
                value: profile.name,
                icon: Icons.person_outlined,
              ),
              const SizedBox(height: 16),
              _InfoField(
                label: 'Nomor Telepon',
                value: profile.phone,
                icon: Icons.phone_outlined,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Tab: Riwayat Pemesanan ────────────────────────────────────────────────

  Widget _buildOrderHistoryTab(
    BuildContext context,
    TextTheme textTheme,
    String userId,
  ) {
    final bookingsAsync = ref.watch(userBookingsProvider(userId));

    return bookingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Gagal memuat riwayat pemesanan: '
            '${e is AppException ? e.message : e.toString()}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      data: (bookings) {
        // Terapkan filter berdasarkan status yang dipilih
        final filtered = _selectedBookingFilter == null
            ? bookings
            : bookings
                .where((b) => b.status == _selectedBookingFilter)
                .toList();

        return Column(
          children: [
            // ── Filter chips ──────────────────────────────────────────
            _buildFilterChips(context),

            // ── Daftar pemesanan ──────────────────────────────────────
            Expanded(
              child: filtered.isEmpty
                  ? _buildEmptyBookings(context, textTheme)
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _BookingHistoryCard(booking: filtered[index]),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    final theme = Theme.of(context);

    // Definisi label chip filter — hanya status yang relevan
    final filters = <BookingStatus?, String>{
      null: 'Semua',
      BookingStatus.berhasil: 'Berhasil',
      BookingStatus.dibatalkan: 'Dibatalkan',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: filters.entries.map((entry) {
          final isSelected = _selectedBookingFilter == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              label: 'Filter ${entry.value}',
              button: true,
              child: FilterChip(
                label: Text(entry.value),
                selected: isSelected,
                onSelected: (_) {
                  setState(() => _selectedBookingFilter = entry.key);
                },
                selectedColor:
                    theme.colorScheme.primaryContainer,
                checkmarkColor: theme.colorScheme.primary,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyBookings(BuildContext context, TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada riwayat pemesanan.',
              style: textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profile header widget
// ---------------------------------------------------------------------------

/// Widget header profil yang menampilkan foto profil, nama, dan email.
///
/// Menyediakan tombol kamera untuk mengganti foto profil.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.userId,
    required this.name,
    required this.email,
    required this.photoUrl,
    required this.isUploadingPhoto,
    required this.onPickPhoto,
  });

  final String userId;
  final String name;
  final String email;
  final String? photoUrl;
  final bool isUploadingPhoto;
  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Foto profil dengan tombol kamera
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              Semantics(
                label: 'Foto profil ${name}',
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: isUploadingPhoto
                      ? const CircularProgressIndicator()
                      : _buildAvatarContent(context, photoUrl, name),
                ),
              ),
              Semantics(
                label: 'Ganti foto profil',
                button: true,
                child: GestureDetector(
                  onTap: isUploadingPhoto ? null : onPickPhoto,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.colorScheme.surface,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      size: 16,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Nama
          Text(
            name,
            style: textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),

          // Email
          Text(
            email,
            style: textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarContent(
    BuildContext context,
    String? photoUrl,
    String name,
  ) {
    if (photoUrl != null && photoUrl.isNotEmpty) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: photoUrl,
          width: 96,
          height: 96,
          fit: BoxFit.cover,
          placeholder: (context, url) => const CircularProgressIndicator(),
          errorWidget: (context, url, error) => _buildInitialsAvatar(
            context,
            name,
          ),
        ),
      );
    }
    return _buildInitialsAvatar(context, name);
  }

  Widget _buildInitialsAvatar(BuildContext context, String name) {
    final theme = Theme.of(context);
    final initials = name.isNotEmpty
        ? name.trim().split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
        : '?';

    return Text(
      initials,
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: theme.colorScheme.onPrimaryContainer,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Info field widget (read-only)
// ---------------------------------------------------------------------------

/// Widget untuk menampilkan field informasi profil dalam mode read-only.
class _InfoField extends StatelessWidget {
  const _InfoField({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD1D5DB)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.outline),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Booking history card widget
// ---------------------------------------------------------------------------

/// Widget kartu untuk menampilkan satu item riwayat pemesanan.
///
/// Menampilkan nama acara, tanggal pemesanan, jumlah tiket, total harga,
/// dan badge status pemesanan.
///
/// Requirements: 2.6
class _BookingHistoryCard extends StatelessWidget {
  const _BookingHistoryCard({required this.booking});

  final BookingModel booking;

  // Format harga Rupiah: Rp X.XXX.XXX
  static final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Format tanggal: dd MMMM yyyy
  static final _dateFormat = DateFormat('dd MMMM yyyy', 'id_ID');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Semantics(
      label: 'Pemesanan ${booking.eventName}, status ${_statusLabel(booking.status)}',
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: theme.colorScheme.outlineVariant,
            width: 0.5,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Baris atas: nama acara + badge status ──────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      booking.eventName,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(status: booking.status),
                ],
              ),
              const SizedBox(height: 8),

              // ── Jenis tiket ────────────────────────────────────────
              Text(
                booking.ticketTypeName,
                style: textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(height: 8),

              const Divider(height: 1),
              const SizedBox(height: 8),

              // ── Detail baris bawah ─────────────────────────────────
              Row(
                children: [
                  // Tanggal pemesanan
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _dateFormat.format(booking.createdAt),
                    style: textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Jumlah tiket
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: 14,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${booking.quantity} tiket',
                    style: textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // ── Total harga ────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total',
                    style: textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  Text(
                    _currencyFormat.format(booking.totalAmount),
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel(BookingStatus status) {
    switch (status) {
      case BookingStatus.berhasil:
        return 'Berhasil';
      case BookingStatus.menungguPembayaran:
        return 'Menunggu Pembayaran';
      case BookingStatus.dibatalkan:
        return 'Dibatalkan';
      case BookingStatus.kadaluarsa:
        return 'Kadaluarsa';
      case BookingStatus.gagal:
        return 'Gagal';
      case BookingStatus.selesai:
        return 'Selesai';
    }
  }
}

// ---------------------------------------------------------------------------
// Status badge widget
// ---------------------------------------------------------------------------

/// Badge berwarna untuk menampilkan status pemesanan.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, bgColor, textColor) = _statusStyle(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  (String, Color, Color) _statusStyle(BuildContext context) {
    switch (status) {
      case BookingStatus.berhasil:
        return ('Berhasil', const Color(0xFFD1FAE5), const Color(0xFF065F46));
      case BookingStatus.menungguPembayaran:
        return ('Menunggu', const Color(0xFFFEF3C7), const Color(0xFF92400E));
      case BookingStatus.dibatalkan:
        return ('Dibatalkan', const Color(0xFFFEE2E2), const Color(0xFF991B1B));
      case BookingStatus.kadaluarsa:
        return ('Kadaluarsa', const Color(0xFFF3F4F6), const Color(0xFF374151));
      case BookingStatus.gagal:
        return ('Gagal', const Color(0xFFFEE2E2), const Color(0xFF991B1B));
      case BookingStatus.selesai:
        return ('Selesai', const Color(0xFFD1FAE5), const Color(0xFF065F46));
    }
  }
}

import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/validators.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../features/events/domain/event_provider.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/ticket_type_model.dart';

// ---------------------------------------------------------------------------
// Halaman Buat Acara
// ---------------------------------------------------------------------------

/// Halaman formulir untuk membuat acara baru.
///
/// Menampilkan form lengkap: nama, deskripsi, tanggal/waktu, lokasi, kota,
/// kategori, upload banner, dan penambahan beberapa jenis tiket.
///
/// Requirements: 9.2, 9.3, 9.4, 9.5, 9.6
class CreateEventPage extends ConsumerStatefulWidget {
  const CreateEventPage({super.key});

  @override
  ConsumerState<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends ConsumerState<CreateEventPage> {
  final _formKey = GlobalKey<FormState>();

  // ── Controller field teks ──────────────────────────────────────────────
  final _namaController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final _lokasiController = TextEditingController();
  final _kotaController = TextEditingController();

  // ── State tanggal & waktu ──────────────────────────────────────────────
  DateTime? _tanggalMulai;
  DateTime? _tanggalSelesai;

  // ── Kategori ──────────────────────────────────────────────────────────
  String _kategori = 'musik';

  static const List<String> _kategoriList = [
    'musik',
    'olahraga',
    'teater',
    'seminar',
    'pameran',
  ];

  // ── Banner ────────────────────────────────────────────────────────────
  XFile? _bannerFile;
  bool _isUploadingBanner = false;

  // ── Jenis tiket ───────────────────────────────────────────────────────
  final List<_TicketTypeFormData> _ticketTypes = [_TicketTypeFormData()];

  // ── State submit ──────────────────────────────────────────────────────
  bool _isSubmitting = false;

  @override
  void dispose() {
    _namaController.dispose();
    _deskripsiController.dispose();
    _lokasiController.dispose();
    _kotaController.dispose();
    for (final t in _ticketTypes) {
      t.dispose();
    }
    super.dispose();
  }

  // ── Pilih banner dari galeri ───────────────────────────────────────────
  Future<void> _pilihBanner() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file != null) {
      setState(() => _bannerFile = file);
    }
  }

  // ── Upload banner ke Firebase Storage ─────────────────────────────────
  Future<String?> _uploadBanner(String eventId) async {
    if (_bannerFile == null) return null;

    setState(() => _isUploadingBanner = true);
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final ref = FirebaseStorage.instance
          .ref()
          .child('event_banners/$eventId/$timestamp.jpg');

      final uploadTask = await ref.putFile(File(_bannerFile!.path));
      return await uploadTask.ref.getDownloadURL();
    } finally {
      if (mounted) setState(() => _isUploadingBanner = false);
    }
  }

  // ── Pilih tanggal & waktu ──────────────────────────────────────────────
  Future<DateTime?> _pilihTanggalWaktu(
    BuildContext context, {
    DateTime? initialDate,
  }) async {
    final now = DateTime.now();
    final tanggal = await showDatePicker(
      context: context,
      initialDate: initialDate ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365 * 5)),
      locale: const Locale('id', 'ID'),
    );
    if (tanggal == null || !context.mounted) return null;

    final waktu = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initialDate ?? now),
    );
    if (waktu == null) return null;

    return DateTime(
      tanggal.year,
      tanggal.month,
      tanggal.day,
      waktu.hour,
      waktu.minute,
    );
  }

  // ── Tambah jenis tiket ─────────────────────────────────────────────────
  void _tambahJenisTiket() {
    setState(() => _ticketTypes.add(_TicketTypeFormData()));
  }

  // ── Hapus jenis tiket ──────────────────────────────────────────────────
  void _hapusJenisTiket(int index) {
    if (_ticketTypes.length <= 1) return;
    setState(() {
      _ticketTypes[index].dispose();
      _ticketTypes.removeAt(index);
    });
  }

  // ── Submit form ────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_tanggalMulai == null) {
      _tampilkanError('Tanggal mulai harus diisi.');
      return;
    }
    if (_tanggalSelesai == null) {
      _tampilkanError('Tanggal selesai harus diisi.');
      return;
    }
    if (_tanggalSelesai!.isBefore(_tanggalMulai!)) {
      _tampilkanError('Tanggal selesai tidak boleh sebelum tanggal mulai.');
      return;
    }

    final authUser = ref.read(authStateProvider).valueOrNull;
    if (authUser == null) {
      _tampilkanError('Sesi tidak ditemukan. Silakan masuk kembali.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Buat ID sementara untuk path upload banner
      const uuid = Uuid();
      final tempEventId = uuid.v4();

      // Upload banner jika ada
      final bannerUrl = await _uploadBanner(tempEventId);

      // Buat daftar jenis tiket
      final now = DateTime.now();
      final ticketTypes = _ticketTypes.map((t) {
        return TicketTypeModel(
          id: uuid.v4(),
          eventId: tempEventId,
          name: t.namaController.text.trim(),
          price: double.tryParse(t.hargaController.text.trim()) ?? 0,
          quota: int.tryParse(t.kuotaController.text.trim()) ?? 1,
          description: t.deskripsiController.text.trim().isEmpty
              ? null
              : t.deskripsiController.text.trim(),
        );
      }).toList();

      // Buat EventModel
      final event = EventModel(
        id: tempEventId,
        organizerId: authUser.id,
        organizerName: authUser.name,
        name: _namaController.text.trim(),
        description: _deskripsiController.text.trim(),
        startDate: _tanggalMulai!,
        endDate: _tanggalSelesai!,
        location: _lokasiController.text.trim(),
        city: _kotaController.text.trim(),
        category: _kategori,
        bannerUrl: bannerUrl,
        status: EventStatus.akanDatang,
        ticketTypes: ticketTypes,
        createdAt: now,
        updatedAt: now,
      );

      final repository = ref.read(eventRepositoryProvider);
      await repository.createEvent(event);

      if (mounted) {
        context.go(AppRoutes.penyelenggara);
      }
    } catch (e) {
      if (mounted) {
        _tampilkanError('Gagal membuat acara. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _tampilkanError(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat Acara'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => context.pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Informasi Dasar ──────────────────────────────────────
              _SectionHeader(title: 'Informasi Acara'),
              const SizedBox(height: 12),

              // Nama acara
              TextFormField(
                controller: _namaController,
                decoration: const InputDecoration(
                  labelText: 'Nama Acara',
                  hintText: 'Masukkan nama acara',
                  prefixIcon: Icon(Icons.event_outlined),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    Validators.validateRequired(v, fieldName: 'Nama acara'),
              ),
              const SizedBox(height: 16),

              // Deskripsi
              TextFormField(
                controller: _deskripsiController,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi',
                  hintText: 'Deskripsikan acara Anda',
                  prefixIcon: Icon(Icons.description_outlined),
                  alignLabelWithHint: true,
                ),
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) =>
                    Validators.validateRequired(v, fieldName: 'Deskripsi'),
              ),
              const SizedBox(height: 16),

              // Tanggal mulai
              _DateTimeField(
                label: 'Tanggal Mulai',
                value: _tanggalMulai != null
                    ? dateFormat.format(_tanggalMulai!)
                    : null,
                icon: Icons.calendar_today_outlined,
                onTap: () async {
                  final dt = await _pilihTanggalWaktu(
                    context,
                    initialDate: _tanggalMulai,
                  );
                  if (dt != null) setState(() => _tanggalMulai = dt);
                },
              ),
              const SizedBox(height: 16),

              // Tanggal selesai
              _DateTimeField(
                label: 'Tanggal Selesai',
                value: _tanggalSelesai != null
                    ? dateFormat.format(_tanggalSelesai!)
                    : null,
                icon: Icons.calendar_today_outlined,
                onTap: () async {
                  final dt = await _pilihTanggalWaktu(
                    context,
                    initialDate: _tanggalSelesai ?? _tanggalMulai,
                  );
                  if (dt != null) setState(() => _tanggalSelesai = dt);
                },
              ),
              const SizedBox(height: 16),

              // Lokasi/venue
              TextFormField(
                controller: _lokasiController,
                decoration: const InputDecoration(
                  labelText: 'Lokasi / Venue',
                  hintText: 'Nama gedung atau tempat acara',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    Validators.validateRequired(v, fieldName: 'Lokasi'),
              ),
              const SizedBox(height: 16),

              // Kota
              TextFormField(
                controller: _kotaController,
                decoration: const InputDecoration(
                  labelText: 'Kota',
                  hintText: 'Kota penyelenggaraan',
                  prefixIcon: Icon(Icons.location_city_outlined),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    Validators.validateRequired(v, fieldName: 'Kota'),
              ),
              const SizedBox(height: 16),

              // Kategori
              DropdownButtonFormField<String>(
                initialValue: _kategori,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: _kategoriList
                    .map(
                      (k) => DropdownMenuItem(
                        value: k,
                        child: Text(_labelKategori(k)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _kategori = v);
                },
              ),
              const SizedBox(height: 24),

              // ── Banner ───────────────────────────────────────────────
              _SectionHeader(title: 'Banner Acara'),
              const SizedBox(height: 12),
              _BannerPicker(
                bannerFile: _bannerFile,
                isUploading: _isUploadingBanner,
                onPick: _pilihBanner,
              ),
              const SizedBox(height: 24),

              // ── Jenis Tiket ──────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _SectionHeader(title: 'Jenis Tiket'),
                  TextButton.icon(
                    onPressed: _tambahJenisTiket,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah Jenis Tiket'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              ..._ticketTypes.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                return _TicketTypeFormCard(
                  key: ValueKey(data.id),
                  index: index,
                  data: data,
                  canRemove: _ticketTypes.length > 1,
                  onRemove: () => _hapusJenisTiket(index),
                );
              }),

              const SizedBox(height: 32),

              // ── Tombol Buat Acara ────────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Buat Acara',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  String _labelKategori(String k) {
    return switch (k) {
      'musik' => 'Musik',
      'olahraga' => 'Olahraga',
      'teater' => 'Teater',
      'seminar' => 'Seminar',
      'pameran' => 'Pameran',
      _ => k,
    };
  }
}

// ---------------------------------------------------------------------------
// Data form jenis tiket
// ---------------------------------------------------------------------------

class _TicketTypeFormData {
  final String id = const Uuid().v4();
  final TextEditingController namaController = TextEditingController();
  final TextEditingController hargaController = TextEditingController();
  final TextEditingController kuotaController = TextEditingController();
  final TextEditingController deskripsiController = TextEditingController();

  void dispose() {
    namaController.dispose();
    hargaController.dispose();
    kuotaController.dispose();
    deskripsiController.dispose();
  }
}

// ---------------------------------------------------------------------------
// Widget kartu form jenis tiket
// ---------------------------------------------------------------------------

class _TicketTypeFormCard extends StatelessWidget {
  const _TicketTypeFormCard({
    super.key,
    required this.index,
    required this.data,
    required this.canRemove,
    required this.onRemove,
  });

  final int index;
  final _TicketTypeFormData data;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header kartu
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Jenis Tiket ${index + 1}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (canRemove)
                Semantics(
                  label: 'Hapus jenis tiket ${index + 1}',
                  button: true,
                  child: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    color: theme.colorScheme.error,
                    tooltip: 'Hapus jenis tiket',
                    onPressed: onRemove,
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Nama tiket
          TextFormField(
            controller: data.namaController,
            decoration: const InputDecoration(
              labelText: 'Nama Tiket',
              hintText: 'Contoh: Reguler, VIP, VVIP',
              isDense: true,
            ),
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                Validators.validateRequired(v, fieldName: 'Nama tiket'),
          ),
          const SizedBox(height: 12),

          // Harga & Kuota dalam satu baris
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: data.hargaController,
                  decoration: const InputDecoration(
                    labelText: 'Harga (Rp)',
                    hintText: '0',
                    isDense: true,
                    prefixText: 'Rp ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+\.?\d{0,2}'),
                    ),
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Harga tiket tidak boleh kosong.';
                    }
                    final price = double.tryParse(v.trim());
                    return Validators.validateTicketPrice(price);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: data.kuotaController,
                  decoration: const InputDecoration(
                    labelText: 'Kuota',
                    hintText: '1',
                    isDense: true,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Kuota tiket tidak boleh kosong.';
                    }
                    final quota = int.tryParse(v.trim());
                    return Validators.validateTicketQuota(quota);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Deskripsi (opsional)
          TextFormField(
            controller: data.deskripsiController,
            decoration: const InputDecoration(
              labelText: 'Deskripsi (opsional)',
              hintText: 'Keuntungan atau fasilitas tiket ini',
              isDense: true,
            ),
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget pemilih banner
// ---------------------------------------------------------------------------

class _BannerPicker extends StatelessWidget {
  const _BannerPicker({
    required this.bannerFile,
    required this.isUploading,
    required this.onPick,
  });

  final XFile? bannerFile;
  final bool isUploading;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: bannerFile != null ? 'Banner dipilih' : 'Pilih banner acara',
      button: true,
      child: GestureDetector(
        onTap: isUploading ? null : onPick,
        child: Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.outlineVariant,
              width: 1,
            ),
          ),
          child: isUploading
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 8),
                      Text('Mengunggah banner...'),
                    ],
                  ),
                )
              : bannerFile != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(bannerFile!.path),
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            bottom: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_outlined,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Ganti',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 48,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pilih Banner Acara',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Opsional — dari galeri',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget field tanggal & waktu
// ---------------------------------------------------------------------------

class _DateTimeField extends StatelessWidget {
  const _DateTimeField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: '$label: ${value ?? "Belum dipilih"}',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: Text(
            value ?? 'Pilih tanggal dan waktu',
            style: value != null
                ? theme.textTheme.bodyMedium
                : theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget header seksi
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

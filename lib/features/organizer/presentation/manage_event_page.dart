import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/validators.dart';
import '../../../features/events/domain/event_provider.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/ticket_type_model.dart';

// ---------------------------------------------------------------------------
// Halaman Kelola Acara
// ---------------------------------------------------------------------------

/// Halaman formulir untuk mengedit acara yang sudah ada.
///
/// Memuat data acara dari Firestore, mengisi semua field form secara otomatis,
/// dan menyimpan perubahan via [EventRepository.updateEvent].
///
/// Requirements: 9.3, 9.4, 9.5, 9.6
class ManageEventPage extends ConsumerStatefulWidget {
  const ManageEventPage({super.key, required this.eventId});

  /// ID dokumen acara di Firestore.
  final String eventId;

  @override
  ConsumerState<ManageEventPage> createState() => _ManageEventPageState();
}

class _ManageEventPageState extends ConsumerState<ManageEventPage> {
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
  /// URL banner yang sudah ada di Firestore (ditampilkan jika belum diganti).
  String? _existingBannerUrl;

  /// File banner baru yang dipilih pengguna (menggantikan banner lama).
  XFile? _bannerFile;
  bool _isUploadingBanner = false;

  // ── Jenis tiket ───────────────────────────────────────────────────────
  final List<_TicketTypeFormData> _ticketTypes = [];

  // ── State loading & submit ────────────────────────────────────────────
  bool _isLoading = true;
  String? _loadError;
  bool _isSubmitting = false;

  /// Model acara asli yang dimuat dari Firestore.
  EventModel? _originalEvent;

  @override
  void initState() {
    super.initState();
    _loadEvent();
  }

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

  // ── Muat data acara dari Firestore ─────────────────────────────────────
  Future<void> _loadEvent() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final repository = ref.read(eventRepositoryProvider);
      final event = await repository.getEventById(widget.eventId);
      _populateForm(event);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = 'Gagal memuat data acara. Silakan coba lagi.';
          _isLoading = false;
        });
      }
    }
  }

  // ── Isi form dengan data acara ─────────────────────────────────────────
  void _populateForm(EventModel event) {
    _originalEvent = event;
    _namaController.text = event.name;
    _deskripsiController.text = event.description;
    _lokasiController.text = event.location;
    _kotaController.text = event.city;
    _tanggalMulai = event.startDate;
    _tanggalSelesai = event.endDate;
    _kategori = event.category;
    _existingBannerUrl = event.bannerUrl;

    // Isi jenis tiket dari data acara
    _ticketTypes.clear();
    for (final tt in event.ticketTypes) {
      _ticketTypes.add(_TicketTypeFormData.fromTicketType(tt));
    }
    // Pastikan minimal ada satu jenis tiket
    if (_ticketTypes.isEmpty) {
      _ticketTypes.add(_TicketTypeFormData());
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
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
  Future<String?> _uploadBanner() async {
    if (_bannerFile == null) return _existingBannerUrl;

    setState(() => _isUploadingBanner = true);
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final ref = FirebaseStorage.instance
          .ref()
          .child('event_banners/${widget.eventId}/$timestamp.jpg');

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
      firstDate: now.subtract(const Duration(days: 365 * 5)),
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

  // ── Simpan perubahan ───────────────────────────────────────────────────
  Future<void> _simpan() async {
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

    if (_originalEvent == null) {
      _tampilkanError('Data acara tidak ditemukan. Silakan muat ulang.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Upload banner baru jika ada, atau gunakan URL lama
      final bannerUrl = await _uploadBanner();

      // Buat daftar jenis tiket yang diperbarui
      const uuid = Uuid();
      final ticketTypes = _ticketTypes.map((t) {
        // Pertahankan ID tiket yang sudah ada jika tersedia
        final existingId = t.existingId ?? uuid.v4();
        return TicketTypeModel(
          id: existingId,
          eventId: widget.eventId,
          name: t.namaController.text.trim(),
          price: double.tryParse(t.hargaController.text.trim()) ?? 0,
          quota: int.tryParse(t.kuotaController.text.trim()) ?? 1,
          sold: t.existingSold,
          reserved: t.existingReserved,
          description: t.deskripsiController.text.trim().isEmpty
              ? null
              : t.deskripsiController.text.trim(),
        );
      }).toList();

      // Buat EventModel yang diperbarui
      final updatedEvent = _originalEvent!.copyWith(
        name: _namaController.text.trim(),
        description: _deskripsiController.text.trim(),
        startDate: _tanggalMulai,
        endDate: _tanggalSelesai,
        location: _lokasiController.text.trim(),
        city: _kotaController.text.trim(),
        category: _kategori,
        bannerUrl: bannerUrl,
        ticketTypes: ticketTypes,
        updatedAt: DateTime.now(),
        clearBannerUrl: bannerUrl == null,
      );

      final repository = ref.read(eventRepositoryProvider);
      await repository.updateEvent(widget.eventId, updatedEvent);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Acara berhasil diperbarui.'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        _tampilkanError('Gagal memperbarui acara. Silakan coba lagi.');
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

  // ── Batalkan acara ─────────────────────────────────────────────────────
  Future<void> _batalkanAcara() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Acara'),
        content: const Text(
          'Apakah Anda yakin ingin membatalkan acara ini? '
          'Semua pemegang tiket akan mendapatkan notifikasi pembatalan. '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (konfirmasi != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      final repository = ref.read(eventRepositoryProvider);
      await repository.cancelEvent(widget.eventId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Acara berhasil dibatalkan.'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        _tampilkanError('Gagal membatalkan acara. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Ekspor laporan penjualan ke CSV ────────────────────────────────────
  Future<void> _eksporLaporanCSV() async {
    setState(() => _isSubmitting = true);
    try {
      // Ambil semua pemesanan untuk acara ini
      final snapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('eventId', isEqualTo: widget.eventId)
          .get();

      // Header kolom CSV
      final rows = <List<dynamic>>[
        [
          'Nama Pemesan',
          'Email',
          'Telepon',
          'Jenis Tiket',
          'Jumlah',
          'Total Pembayaran',
          'Status',
          'Tanggal Pemesanan',
        ],
      ];

      final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');
      final currencyFormat = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final createdAt = data['createdAt'] != null
            ? (data['createdAt'] as Timestamp).toDate()
            : DateTime.now();

        rows.add([
          data['ordererName'] ?? '',
          data['ordererEmail'] ?? '',
          data['ordererPhone'] ?? '',
          data['ticketTypeName'] ?? '',
          data['quantity'] ?? 0,
          currencyFormat.format(
              (data['totalAmount'] as num?)?.toDouble() ?? 0.0),
          data['status'] ?? '',
          dateFormat.format(createdAt),
        ]);
      }

      // Generate string CSV
      final csvString = const ListToCsvConverter().convert(rows);

      // Simpan ke direktori sementara
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/laporan_${widget.eventId}.csv');
      await file.writeAsString(csvString);

      // Bagikan file
      if (mounted) {
        await Share.shareXFiles(
          [XFile(file.path)],
          subject: 'Laporan Penjualan Tiket',
        );
      }
    } catch (e) {
      if (mounted) {
        _tampilkanError('Gagal mengekspor laporan. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Acara'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? _ErrorView(
                  pesan: _loadError!,
                  onRetry: _loadEvent,
                )
              : Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Informasi Dasar ──────────────────────────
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
                          validator: (v) => Validators.validateRequired(
                            v,
                            fieldName: 'Nama acara',
                          ),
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
                          validator: (v) => Validators.validateRequired(
                            v,
                            fieldName: 'Deskripsi',
                          ),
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
                            if (dt != null) {
                              setState(() => _tanggalMulai = dt);
                            }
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
                              initialDate:
                                  _tanggalSelesai ?? _tanggalMulai,
                            );
                            if (dt != null) {
                              setState(() => _tanggalSelesai = dt);
                            }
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
                          validator: (v) => Validators.validateRequired(
                            v,
                            fieldName: 'Lokasi',
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Kota
                        TextFormField(
                          controller: _kotaController,
                          decoration: const InputDecoration(
                            labelText: 'Kota',
                            hintText: 'Kota penyelenggaraan',
                            prefixIcon:
                                Icon(Icons.location_city_outlined),
                          ),
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => Validators.validateRequired(
                            v,
                            fieldName: 'Kota',
                          ),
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
                            if (v != null) {
                              setState(() => _kategori = v);
                            }
                          },
                        ),
                        const SizedBox(height: 24),

                        // ── Banner ───────────────────────────────────
                        _SectionHeader(title: 'Banner Acara'),
                        const SizedBox(height: 12),
                        _BannerPicker(
                          existingBannerUrl: _existingBannerUrl,
                          bannerFile: _bannerFile,
                          isUploading: _isUploadingBanner,
                          onPick: _pilihBanner,
                        ),
                        const SizedBox(height: 24),

                        // ── Jenis Tiket ──────────────────────────────
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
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

                        // ── Tombol Simpan ────────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isSubmitting ? null : _simpan,
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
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
                                    'Simpan Perubahan',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ── Tombol Ekspor CSV ────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: Semantics(
                            label: 'Ekspor laporan penjualan tiket ke CSV',
                            button: true,
                            child: OutlinedButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : _eksporLaporanCSV,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              icon: const Icon(Icons.download_outlined),
                              label: const Text(
                                'Ekspor Laporan CSV',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // ── Tombol Batalkan Acara ────────────────────
                        if (_originalEvent != null &&
                            _originalEvent!.status !=
                                EventStatus.dibatalkan)
                          SizedBox(
                            width: double.infinity,
                            child: Semantics(
                              label: 'Batalkan acara ini',
                              button: true,
                              child: OutlinedButton.icon(
                                onPressed: _isSubmitting
                                    ? null
                                    : _batalkanAcara,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  foregroundColor:
                                      Theme.of(context).colorScheme.error,
                                  side: BorderSide(
                                    color:
                                        Theme.of(context).colorScheme.error,
                                  ),
                                ),
                                icon: const Icon(Icons.cancel_outlined),
                                label: const Text(
                                  'Batalkan Acara',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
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
// Data form jenis tiket (dengan dukungan pre-populate dari TicketTypeModel)
// ---------------------------------------------------------------------------

class _TicketTypeFormData {
  final String id;
  final String? existingId;
  final int existingSold;
  final int existingReserved;

  final TextEditingController namaController;
  final TextEditingController hargaController;
  final TextEditingController kuotaController;
  final TextEditingController deskripsiController;

  _TicketTypeFormData()
      : id = const Uuid().v4(),
        existingId = null,
        existingSold = 0,
        existingReserved = 0,
        namaController = TextEditingController(),
        hargaController = TextEditingController(),
        kuotaController = TextEditingController(),
        deskripsiController = TextEditingController();

  /// Membuat form data yang sudah diisi dari [TicketTypeModel] yang ada.
  _TicketTypeFormData.fromTicketType(TicketTypeModel tt)
      : id = const Uuid().v4(),
        existingId = tt.id,
        existingSold = tt.sold,
        existingReserved = tt.reserved,
        namaController = TextEditingController(text: tt.name),
        hargaController = TextEditingController(
          text: tt.price == tt.price.truncateToDouble()
              ? tt.price.toInt().toString()
              : tt.price.toString(),
        ),
        kuotaController =
            TextEditingController(text: tt.quota.toString()),
        deskripsiController =
            TextEditingController(text: tt.description ?? '');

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
// Widget pemilih banner (mendukung URL yang sudah ada + file baru)
// ---------------------------------------------------------------------------

class _BannerPicker extends StatelessWidget {
  const _BannerPicker({
    required this.existingBannerUrl,
    required this.bannerFile,
    required this.isUploading,
    required this.onPick,
  });

  /// URL banner yang sudah ada di Firestore.
  final String? existingBannerUrl;

  /// File banner baru yang dipilih pengguna (menggantikan banner lama).
  final XFile? bannerFile;

  final bool isUploading;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBanner = bannerFile != null || existingBannerUrl != null;

    return Semantics(
      label: hasBanner ? 'Banner dipilih' : 'Pilih banner acara',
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
                  // Tampilkan file baru yang dipilih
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
                            child: _GantiLabel(),
                          ),
                        ],
                      ),
                    )
                  : existingBannerUrl != null
                      // Tampilkan banner yang sudah ada via CachedNetworkImage
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: existingBannerUrl!,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                                errorWidget: (context, url, error) =>
                                    const Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 48,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: _GantiLabel(),
                              ),
                            ],
                          ),
                        )
                      // Belum ada banner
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
// Label "Ganti" yang ditampilkan di atas banner
// ---------------------------------------------------------------------------

class _GantiLabel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.edit_outlined, color: Colors.white, size: 14),
          SizedBox(width: 4),
          Text(
            'Ganti',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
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

// ---------------------------------------------------------------------------
// Widget tampilan error dengan tombol coba lagi
// ---------------------------------------------------------------------------

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.pesan, required this.onRetry});

  final String pesan;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

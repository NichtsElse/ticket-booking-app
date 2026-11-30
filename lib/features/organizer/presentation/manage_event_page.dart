import 'dart:convert';
import 'dart:typed_data';


import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/booking_provider.dart';
import '../../events/domain/event_provider.dart';
import 'widgets/event_form_widgets.dart';

/// Halaman kelola acara oleh penyelenggara (edit detail, ekspor CSV lintas platform,
/// akses pemindai QR, dan pembatalan acara).
class ManageEventPage extends ConsumerStatefulWidget {
  final String eventId;

  const ManageEventPage({super.key, required this.eventId});

  @override
  ConsumerState<ManageEventPage> createState() => _ManageEventPageState();
}

class _ManageEventPageState extends ConsumerState<ManageEventPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();

  String _selectedCategory = 'musik';
  String _selectedCity = kEventCities.first;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _bannerUrl;
  bool _hasSeatMap = false;

  final List<TicketTypeFormData> _ticketTypes = [];
  bool _formPopulated = false;
  bool _isSaving = false;
  bool _isExportingCsv = false;
  bool _isCancelling = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _locationController.dispose();
    for (final t in _ticketTypes) {
      t.dispose();
    }
    super.dispose();
  }

  void _populateForm(EventModel event) {
    if (_formPopulated) return;
    _formPopulated = true;
    _nameController.text = event.name;
    _descController.text = event.description;
    _locationController.text = event.location;
    _selectedCategory = kEventCategories.contains(event.category)
        ? event.category
        : kEventCategories.first;
    _selectedCity = kEventCities.contains(event.city)
        ? event.city
        : kEventCities.first;
    _startDate = event.startDate;
    _endDate = event.endDate;
    _bannerUrl = event.bannerUrl;
    _hasSeatMap = event.hasSeatMap;

    for (final tt in _ticketTypes) {
      tt.dispose();
    }
    _ticketTypes.clear();
    if (event.ticketTypes.isEmpty) {
      _ticketTypes.add(TicketTypeFormData(id: 'tt-${event.id}-1'));
    } else {
      for (final tt in event.ticketTypes) {
        _ticketTypes.add(TicketTypeFormData.fromModel(tt));
      }
    }
  }

  void _addTicketType() {
    setState(() {
      _ticketTypes.add(
        TicketTypeFormData(
          id: 'tt-${widget.eventId}-${DateTime.now().millisecondsSinceEpoch}',
        ),
      );
    });
  }

  void _removeTicketType(int index) {
    if (_ticketTypes.length <= 1) return;
    setState(() {
      final removed = _ticketTypes.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _saveChanges(EventModel original) async {
    if (!_formKey.currentState!.validate()) return;
    if (_startDate == null || _endDate == null) return;
    if (!_endDate!.isAfter(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waktu selesai harus setelah waktu mulai.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = original.copyWith(
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        category: _selectedCategory,
        city: _selectedCity,
        location: _locationController.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        bannerUrl: _bannerUrl,
        clearBannerUrl: _bannerUrl == null,
        hasSeatMap: _hasSeatMap,
        ticketTypes: _ticketTypes.map((t) => t.toModel(original.id)).toList(),
        updatedAt: DateTime.now(),
      );

      await ref
          .read(eventRepositoryProvider)
          .updateEvent(original.id, updated);

      final user = ref.read(authStateProvider).valueOrNull;
      if (user != null) {
        ref.invalidate(organizerEventsProvider(user.id));
      }
      ref.invalidate(eventDetailProvider(original.id));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan acara berhasil disimpan.')),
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
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _exportCsv(EventModel event) async {
    setState(() => _isExportingCsv = true);
    try {
      final bookings =
          await ref.read(bookingRepositoryProvider).getEventBookings(event.id);

      final rows = <List<dynamic>>[
        [
          'ID Pemesanan',
          'Nama Pemesan',
          'Email',
          'Telepon',
          'Jenis Tiket',
          'Jumlah',
          'Nomor Kursi',
          'Total (Rp)',
          'Status',
          'Tanggal Pesan',
        ],
        ...bookings.map(
          (b) => [
            b.id,
            b.ordererName,
            b.ordererEmail,
            b.ordererPhone,
            b.ticketTypeName,
            b.quantity,
            b.seatNumbers?.join(';') ?? '-',
            b.totalAmount.toInt(),
            b.status.value,
            AppFormatters.formatDate(b.createdAt),
          ],
        ),
      ];

      final csvString = const ListToCsvConverter().convert(rows);
      final bytes = Uint8List.fromList(utf8.encode(csvString));
      final safeName = event.name
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');

      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'text/csv',
            name: 'laporan_${safeName.isEmpty ? event.id : safeName}.csv',
          ),
        ],
        subject: 'Laporan Penjualan Tiket - ${event.name}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor CSV: ${AppException.extractMessage(e)}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingCsv = false);
    }
  }

  Future<void> _confirmCancelEvent(EventModel event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Acara?'),
        content: const Text(
          'Acara yang dibatalkan tidak dapat dibuka kembali dan seluruh pemegang tiket akan menerima pemberitahuan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan Acara'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await ref.read(eventRepositoryProvider).cancelEvent(event.id);
      final user = ref.read(authStateProvider).valueOrNull;
      if (user != null) {
        ref.invalidate(organizerEventsProvider(user.id));
      }
      ref.invalidate(eventDetailProvider(event.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Acara telah dibatalkan.')),
        );
        context.go(AppRoutes.penyelenggara);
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
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventAsync = ref.watch(eventDetailProvider(widget.eventId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Acara'),
        actions: [
          IconButton(
            tooltip: 'Pindai QR Tiket',
            onPressed: () => context.push(AppRoutes.pemindaiQr),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: eventAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => AppErrorState(
          error: err,
          onRetry: () => ref.invalidate(eventDetailProvider(widget.eventId)),
        ),
        data: (event) {
          _populateForm(event);
          return _buildForm(context, event);
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, EventModel event) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final sold = event.ticketTypes.fold<int>(0, (s, t) => s + t.sold);
    final quota = event.ticketTypes.fold<int>(0, (s, t) => s + t.quota);
    final revenue =
        event.ticketTypes.fold<double>(0, (s, t) => s + (t.sold * t.price));
    final isCancelled = event.status == EventStatus.dibatalkan;

    return ResponsiveCenter(
      maxWidth: 740,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            // ── Ringkasan Performa Acara ──────────────────────────────────
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Statistik Acara', style: theme.textTheme.titleMedium),
                        StatusBadge.event(context, event.status),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tiket Terjual', style: theme.textTheme.bodySmall),
                              Text(
                                '$sold / $quota',
                                style: theme.textTheme.titleLarge,
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Total Pendapatan', style: theme.textTheme.bodySmall),
                              Text(
                                AppFormatters.formatCurrency(revenue),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isExportingCsv
                                ? null
                                : () => _exportCsv(event),
                            icon: _isExportingCsv
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.download_rounded, size: 18),
                            label: Text(
                              _isExportingCsv ? 'Mengekspor...' : 'Ekspor CSV',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(AppRoutes.pemindaiQr),
                            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                            label: const Text('Pindai QR'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            const SectionHeader(title: 'Banner Acara'),
            const SizedBox(height: 8),
            EventBannerPicker(
              bannerUrl: _bannerUrl,
              category: _selectedCategory,
              onChanged: (val) => setState(() => _bannerUrl = val),
            ),
            const SizedBox(height: 20),

            const SectionHeader(title: 'Detail Acara'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameController,
              enabled: !isCancelled,
              decoration: const InputDecoration(labelText: 'Nama Acara'),
              validator: (v) =>
                  Validators.validateRequired(v, fieldName: 'Nama acara'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descController,
              enabled: !isCancelled,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Deskripsi Acara',
                alignLabelWithHint: true,
              ),
              validator: (v) =>
                  Validators.validateRequired(v, fieldName: 'Deskripsi'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: kEventCategories
                  .map(
                    (cat) => DropdownMenuItem(
                      value: cat,
                      child: Text(CategoryBadge.labelFor(cat)),
                    ),
                  )
                  .toList(),
              onChanged: isCancelled
                  ? null
                  : (v) {
                      if (v != null) setState(() => _selectedCategory = v);
                    },
            ),
            const SizedBox(height: 14),
            DateTimeFormField(
              label: 'Waktu Mulai',
              value: _startDate,
              onChanged: (d) => setState(() => _startDate = d),
            ),
            const SizedBox(height: 14),
            DateTimeFormField(
              label: 'Waktu Selesai',
              value: _endDate,
              onChanged: (d) => setState(() => _endDate = d),
              validator: (v) {
                if (v == null) return 'Waktu selesai wajib diisi.';
                if (_startDate != null && !v.isAfter(_startDate!)) {
                  return 'Waktu selesai harus setelah waktu mulai.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationController,
              enabled: !isCancelled,
              decoration: const InputDecoration(labelText: 'Lokasi / Venue'),
              validator: (v) =>
                  Validators.validateRequired(v, fieldName: 'Lokasi'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedCity,
              decoration: const InputDecoration(labelText: 'Kota'),
              items: kEventCities
                  .map((city) => DropdownMenuItem(value: city, child: Text(city)))
                  .toList(),
              onChanged: isCancelled
                  ? null
                  : (v) {
                      if (v != null) setState(() => _selectedCity = v);
                    },
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aktifkan Peta Kursi Interaktif'),
              value: _hasSeatMap,
              onChanged: isCancelled
                  ? null
                  : (val) => setState(() => _hasSeatMap = val),
            ),
            const SizedBox(height: 18),

            SectionHeader(
              title: 'Jenis Tiket',
              actionLabel: isCancelled ? null : '+ Tambah Jenis',
              onAction: isCancelled ? null : _addTicketType,
            ),
            const SizedBox(height: 8),
            ..._ticketTypes.asMap().entries.map(
                  (entry) => TicketTypeFormCard(
                    index: entry.key,
                    data: entry.value,
                    canRemove: !isCancelled &&
                        _ticketTypes.length > 1 &&
                        entry.value.existingSold == 0 &&
                        entry.value.existingReserved == 0,
                    onRemove: () => _removeTicketType(entry.key),
                  ),
                ),

            if (!isCancelled) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : () => _saveChanges(event),
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    _isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Card(
                margin: EdgeInsets.zero,
                color: c.dangerContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Zona Berbahaya',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: c.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Membatalkan acara akan menonaktifkan penjualan tiket dan mengirim notifikasi pembatalan ke pemesan.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.danger,
                            side: BorderSide(color: c.danger),
                          ),
                          onPressed: _isCancelling
                              ? null
                              : () => _confirmCancelEvent(event),
                          icon: const Icon(Icons.cancel_outlined),
                          label: Text(
                            _isCancelling ? 'Membatalkan...' : 'Batalkan Acara',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

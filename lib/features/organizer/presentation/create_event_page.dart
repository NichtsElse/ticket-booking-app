import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/domain/auth_provider.dart';
import '../../events/domain/event_provider.dart';
import 'widgets/event_form_widgets.dart';

/// Halaman pembuatan acara baru oleh penyelenggara.
class CreateEventPage extends ConsumerStatefulWidget {
  const CreateEventPage({super.key});

  @override
  ConsumerState<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends ConsumerState<CreateEventPage> {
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
  bool _isSubmitting = false;

  late final List<TicketTypeFormData> _ticketTypes;

  @override
  void initState() {
    super.initState();
    _ticketTypes = [
      TicketTypeFormData(
        id: 'temp-tt-1',
        name: 'Reguler',
        price: '100000',
        quota: '100',
      ),
    ];
  }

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

  void _addTicketType() {
    setState(() {
      _ticketTypes.add(
        TicketTypeFormData(id: 'temp-tt-${_ticketTypes.length + 1}'),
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

  Future<bool> _confirmDiscard() async {
    if (_nameController.text.isEmpty &&
        _descController.text.isEmpty &&
        _locationController.text.isEmpty) {
      return true;
    }
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pembuatan Acara?'),
        content: const Text(
          'Perubahan yang belum disimpan akan hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Lanjut Mengisi'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tanggal mulai dan selesai wajib diisi.')),
      );
      return;
    }

    if (!_endDate!.isAfter(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tanggal selesai harus setelah tanggal mulai.'),
        ),
      );
      return;
    }

    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() => _isSubmitting = true);
    try {
      final now = DateTime.now();
      final event = EventModel(
        id: '',
        organizerId: user.id,
        organizerName: user.name.isNotEmpty ? user.name : 'Penyelenggara',
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        startDate: _startDate!,
        endDate: _endDate!,
        location: _locationController.text.trim(),
        city: _selectedCity,
        category: _selectedCategory,
        bannerUrl: _bannerUrl,
        status: EventStatus.akanDatang,
        hasSeatMap: _hasSeatMap,
        ticketTypes: _ticketTypes.map((t) => t.toModel('')).toList(),
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(eventRepositoryProvider).createEvent(event);
      ref.invalidate(organizerEventsProvider(user.id));
      ref.invalidate(featuredEventsProvider);
      ref.invalidate(upcomingEventsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Acara berhasil dibuat!')),
      );
      context.go(AppRoutes.penyelenggara);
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
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscard();
        if (shouldPop && context.mounted) {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.penyelenggara);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Buat Acara Baru')),
        body: ResponsiveCenter(
          maxWidth: 740,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                const SectionHeader(title: 'Banner Acara'),
                const SizedBox(height: 8),
                EventBannerPicker(
                  bannerUrl: _bannerUrl,
                  category: _selectedCategory,
                  onChanged: (val) => setState(() => _bannerUrl = val),
                ),
                const SizedBox(height: 20),

                const SectionHeader(title: 'Informasi Dasar'),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Acara',
                    hintText: 'Contoh: Konser Musik Nusantara 2026',
                  ),
                  validator: (v) =>
                      Validators.validateRequired(v, fieldName: 'Nama acara'),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi Acara',
                    hintText: 'Jelaskan agenda, bintang tamu, dan fasilitas...',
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
                        (c) => DropdownMenuItem(
                          value: c,
                          child: Text(CategoryBadge.labelFor(c)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedCategory = v);
                  },
                ),
                const SizedBox(height: 20),

                const SectionHeader(title: 'Jadwal & Lokasi'),
                const SizedBox(height: 10),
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
                  decoration: const InputDecoration(
                    labelText: 'Nama Venue / Lokasi',
                    hintText: 'Contoh: Istora Senayan',
                  ),
                  validator: (v) =>
                      Validators.validateRequired(v, fieldName: 'Lokasi'),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  decoration: const InputDecoration(labelText: 'Kota'),
                  items: kEventCities
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedCity = v);
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktifkan Peta Kursi Interaktif'),
                  subtitle: const Text(
                    'Pembeli dapat memilih nomor kursi spesifik saat memesan.',
                  ),
                  value: _hasSeatMap,
                  onChanged: (val) => setState(() => _hasSeatMap = val),
                ),
                const SizedBox(height: 18),

                SectionHeader(
                  title: 'Jenis Tiket',
                  actionLabel: '+ Tambah Jenis',
                  onAction: _addTicketType,
                ),
                const SizedBox(height: 8),
                ..._ticketTypes.asMap().entries.map(
                      (entry) => TicketTypeFormCard(
                        index: entry.key,
                        data: entry.value,
                        canRemove: _ticketTypes.length > 1,
                        onRemove: () => _removeTicketType(entry.key),
                      ),
                    ),
                const SizedBox(height: 22),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _submit,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.publish_rounded),
                    label: Text(
                      _isSubmitting ? 'Menyimpan...' : 'Publikasikan Acara',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

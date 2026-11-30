import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/image_data_uri_helper.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/models/ticket_type_model.dart';
import '../../../../shared/widgets/app_image.dart';
import '../../../../shared/widgets/status_badge.dart';

const List<String> kEventCategories = [
  'musik',
  'olahraga',
  'teater',
  'seminar',
  'pameran',
];

const List<String> kEventCities = [
  'Jakarta',
  'Bandung',
  'Surabaya',
  'Yogyakarta',
  'Bali',
  'Medan',
  'Semarang',
  'Makassar',
];

/// Data controller untuk satu baris jenis tiket pada form buat/kelola acara.
class TicketTypeFormData {
  final String id;
  final TextEditingController nameController;
  final TextEditingController priceController;
  final TextEditingController quotaController;
  final TextEditingController descriptionController;
  final int existingSold;
  final int existingReserved;

  TicketTypeFormData({
    required this.id,
    String name = '',
    String price = '',
    String quota = '',
    String description = '',
    this.existingSold = 0,
    this.existingReserved = 0,
  })  : nameController = TextEditingController(text: name),
        priceController = TextEditingController(text: price),
        quotaController = TextEditingController(text: quota),
        descriptionController = TextEditingController(text: description);

  factory TicketTypeFormData.fromModel(TicketTypeModel model) {
    return TicketTypeFormData(
      id: model.id,
      name: model.name,
      price: model.price.toInt().toString(),
      quota: model.quota.toString(),
      description: model.description ?? '',
      existingSold: model.sold,
      existingReserved: model.reserved,
    );
  }

  TicketTypeModel toModel(String eventId) {
    return TicketTypeModel(
      id: id,
      eventId: eventId,
      name: nameController.text.trim(),
      price: double.tryParse(priceController.text.trim()) ?? 0,
      quota: int.tryParse(quotaController.text.trim()) ?? 1,
      sold: existingSold,
      reserved: existingReserved,
      description: descriptionController.text.trim().isEmpty
          ? null
          : descriptionController.text.trim(),
    );
  }

  void dispose() {
    nameController.dispose();
    priceController.dispose();
    quotaController.dispose();
    descriptionController.dispose();
  }
}

/// Pemilih banner acara lintas platform (Upload gambar -> Data URI Base64 atau URL HTTPS).
class EventBannerPicker extends StatelessWidget {
  final String? bannerUrl;
  final String category;
  final ValueChanged<String?> onChanged;

  const EventBannerPicker({
    super.key,
    required this.bannerUrl,
    required this.category,
    required this.onChanged,
  });

  Future<void> _pickFromGallery(BuildContext context) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 70,
      );
      if (picked == null) return;
      final dataUri = await ImageDataUriHelper.xFileToDataUri(picked);
      onChanged(dataUri);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppException.extractMessage(e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _enterUrlDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: (bannerUrl != null && bannerUrl!.startsWith('http'))
          ? bannerUrl
          : '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Masukkan URL Gambar Banner'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'URL Gambar (HTTPS)',
            hintText: 'https://contoh.com/banner.jpg',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Gunakan URL'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 170,
            child: AppImage(
              imageUrl: bannerUrl,
              category: category,
              width: double.infinity,
              height: 170,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickFromGallery(context),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Pilih Gambar'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _enterUrlDialog(context),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('Pakai URL'),
                ),
                if (bannerUrl != null && bannerUrl!.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => onChanged(null),
                    icon: Icon(Icons.delete_outline, color: c.danger, size: 18),
                    label: Text(
                      'Hapus',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: c.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Field tanggal & waktu dengan validasi [FormField] inline.
class DateTimeFormField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final FormFieldValidator<DateTime>? validator;

  const DateTimeFormField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.validator,
  });

  Future<void> _pick(
    BuildContext context,
    FormFieldState<DateTime> state,
  ) async {
    final initial = value ?? DateTime.now().add(const Duration(days: 7));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (date == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;

    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    state.didChange(combined);
    onChanged(combined);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormField<DateTime>(
      initialValue: value,
      validator: validator ??
          (v) => v == null ? '$label wajib diisi.' : null,
      builder: (state) {
        final effective = value ?? state.value;
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pick(context, state),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              errorText: state.errorText,
            ),
            child: Text(
              effective != null
                  ? AppFormatters.formatDate(effective)
                  : 'Pilih tanggal dan waktu',
              style: effective != null
                  ? theme.textTheme.bodyMedium
                  : theme.textTheme.bodyMedium?.copyWith(
                      color: context.appColors.mutedText,
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Kartu input untuk satu jenis tiket dengan tombol hapus >= 48x48dp.
class TicketTypeFormCard extends StatelessWidget {
  final int index;
  final TicketTypeFormData data;
  final bool canRemove;
  final VoidCallback onRemove;

  const TicketTypeFormCard({
    super.key,
    required this.index,
    required this.data,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Jenis Tiket ${index + 1}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (data.existingSold > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: StatusBadge(
                      label: '${data.existingSold} terjual',
                      backgroundColor: c.infoContainer,
                      foregroundColor: c.onInfoContainer,
                    ),
                  ),
                if (canRemove)
                  IconButton(
                    tooltip: 'Hapus jenis tiket',
                    onPressed: onRemove,
                    icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: data.nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Tiket',
                hintText: 'Contoh: Reguler, VIP, Early Bird',
              ),
              validator: (v) =>
                  Validators.validateRequired(v, fieldName: 'Nama tiket'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: data.priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga (Rp)',
                      hintText: '0 untuk gratis',
                      prefixText: 'Rp ',
                    ),
                    validator: (v) {
                      final parsed = double.tryParse(v?.trim() ?? '');
                      return Validators.validateTicketPrice(parsed);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: data.quotaController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Kuota Total',
                      hintText: '100',
                    ),
                    validator: (v) {
                      final parsed = int.tryParse(v?.trim() ?? '');
                      final err = Validators.validateTicketQuota(parsed);
                      if (err != null) return err;
                      final minAllowed =
                          data.existingSold + data.existingReserved;
                      if (parsed! < minAllowed) {
                        return 'Min. $minAllowed (sudah terjual/dipesan)';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: data.descriptionController,
              decoration: const InputDecoration(
                labelText: 'Keterangan Tiket (Opsional)',
                hintText: 'Contoh: Termasuk akses backstage & merchandise',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

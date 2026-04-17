import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

import '../../../shared/widgets/event_card.dart';
import '../domain/event_provider.dart';
import '../domain/event_repository.dart';

/// Halaman pencarian dan filter acara.
///
/// Fitur:
/// - Kolom pencarian dengan debounce 500ms
/// - Panel filter (kategori, rentang tanggal, rentang harga, kota)
/// - Hasil pencarian real-time menggunakan [searchEventsProvider]
/// - Pesan kosong jika tidak ada hasil
/// - Loading indicator saat pencarian berjalan
/// - Tombol "Hapus Filter" untuk reset semua filter
///
/// Requirements: 3.2, 3.3, 3.4, 3.5
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Dipanggil setiap kali teks di kolom pencarian berubah.
  /// Menerapkan debounce 500ms sebelum memperbarui filter.
  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      ref
          .read(searchFilterProvider.notifier)
          .updateSearchQuery(value.trim().isEmpty ? null : value.trim());
    });
  }

  /// Membuka bottom sheet panel filter.
  void _openFilterPanel() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => const _FilterBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = ref.watch(searchFilterProvider);
    final hasActiveFilter = !filter.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cari Acara'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                // ── Kolom pencarian ──────────────────────────────────────
                Expanded(
                  child: Semantics(
                    label: 'Kolom pencarian acara',
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari nama acara, penyelenggara, lokasi...',
                        prefixIcon: const Icon(Icons.search_outlined),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? Semantics(
                                label: 'Hapus teks pencarian',
                                button: true,
                                child: IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                ),
                              )
                            : null,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 0),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // ── Tombol filter ────────────────────────────────────────
                Semantics(
                  label: 'Buka panel filter',
                  button: true,
                  child: Badge(
                    isLabelVisible: hasActiveFilter,
                    child: IconButton(
                      icon: Icon(
                        Icons.tune_outlined,
                        color: hasActiveFilter
                            ? theme.colorScheme.primary
                            : null,
                      ),
                      tooltip: 'Filter',
                      style: IconButton.styleFrom(
                        backgroundColor: hasActiveFilter
                            ? theme.colorScheme.primaryContainer
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _openFilterPanel,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // ── Chip filter aktif + tombol hapus filter ──────────────────
          if (hasActiveFilter) _ActiveFilterChips(filter: filter),

          // ── Hasil pencarian ──────────────────────────────────────────
          Expanded(
            child: _SearchResults(
              onEventTap: (id) => context.push('/acara/$id'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Active filter chips
// ---------------------------------------------------------------------------

/// Menampilkan chip untuk setiap filter aktif dan tombol "Hapus Filter".
class _ActiveFilterChips extends ConsumerWidget {
  const _ActiveFilterChips({required this.filter});

  final EventFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final chips = <Widget>[];

    if (filter.category != null) {
      chips.add(_FilterChip(
        label: _capitalizeFirst(filter.category!),
        onDeleted: () => ref
            .read(searchFilterProvider.notifier)
            .updateCategory(null),
      ));
    }

    if (filter.startDateFrom != null || filter.startDateTo != null) {
      final from = filter.startDateFrom != null
          ? DateFormat('dd/MM/yy').format(filter.startDateFrom!)
          : '...';
      final to = filter.startDateTo != null
          ? DateFormat('dd/MM/yy').format(filter.startDateTo!)
          : '...';
      chips.add(_FilterChip(
        label: '$from – $to',
        onDeleted: () => ref
            .read(searchFilterProvider.notifier)
            .updateDateRange(null, null),
      ));
    }

    if (filter.minPrice != null || filter.maxPrice != null) {
      final fmt = NumberFormat.currency(
          locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
      final min =
          filter.minPrice != null ? fmt.format(filter.minPrice) : 'Rp 0';
      final max = filter.maxPrice != null
          ? fmt.format(filter.maxPrice)
          : 'Maks';
      chips.add(_FilterChip(
        label: '$min – $max',
        onDeleted: () => ref
            .read(searchFilterProvider.notifier)
            .updatePriceRange(null, null),
      ));
    }

    if (filter.city != null) {
      chips.add(_FilterChip(
        label: filter.city!,
        onDeleted: () =>
            ref.read(searchFilterProvider.notifier).updateCity(null),
      ));
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: chips),
            ),
          ),
          Semantics(
            label: 'Hapus semua filter',
            button: true,
            child: TextButton.icon(
              onPressed: () =>
                  ref.read(searchFilterProvider.notifier).resetAll(),
              icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
              label: const Text('Hapus Filter'),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                textStyle: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

/// Chip individual untuk satu filter aktif.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onDeleted});

  final String label;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Chip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        backgroundColor: theme.colorScheme.primaryContainer,
        deleteIcon: Icon(
          Icons.close,
          size: 14,
          color: theme.colorScheme.onPrimaryContainer,
        ),
        onDeleted: onDeleted,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Search results
// ---------------------------------------------------------------------------

/// Menampilkan hasil pencarian berdasarkan [searchEventsProvider].
class _SearchResults extends ConsumerWidget {
  const _SearchResults({required this.onEventTap});

  final void Function(String id) onEventTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchAsync = ref.watch(searchEventsProvider);
    final theme = Theme.of(context);

    return searchAsync.when(
      loading: () => _SearchSkeleton(),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  color: theme.colorScheme.error, size: 48),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat hasil pencarian.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => ref.invalidate(searchEventsProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (events) {
        if (events.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_off_outlined,
                    size: 64,
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tidak ada acara yang ditemukan. Coba ubah filter pencarian Anda.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return EventCard(
              event: event,
              isHorizontal: false,
              onTap: () => onEventTap(event.id),
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Search skeleton loading
// ---------------------------------------------------------------------------

class _SearchSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: List.generate(5, (index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey.shade300,
            highlightColor: Colors.grey.shade100,
            child: Container(
              height: 110,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 110,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                              height: 14,
                              width: double.infinity,
                              color: Colors.white),
                          const SizedBox(height: 6),
                          Container(
                              height: 12, width: 120, color: Colors.white),
                          const SizedBox(height: 4),
                          Container(
                              height: 12, width: 100, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filter bottom sheet
// ---------------------------------------------------------------------------

/// Panel filter yang ditampilkan sebagai bottom sheet.
///
/// Berisi:
/// - Chips kategori
/// - Date range picker
/// - Slider rentang harga
/// - Dropdown kota
class _FilterBottomSheet extends ConsumerStatefulWidget {
  const _FilterBottomSheet();

  @override
  ConsumerState<_FilterBottomSheet> createState() =>
      _FilterBottomSheetState();
}

class _FilterBottomSheetState extends ConsumerState<_FilterBottomSheet> {
  // Daftar kategori yang tersedia
  static const List<_CategoryOption> _categories = [
    _CategoryOption(label: 'Musik', value: 'musik'),
    _CategoryOption(label: 'Olahraga', value: 'olahraga'),
    _CategoryOption(label: 'Teater', value: 'teater'),
    _CategoryOption(label: 'Seminar', value: 'seminar'),
    _CategoryOption(label: 'Pameran', value: 'pameran'),
  ];

  // Daftar kota yang tersedia
  static const List<String> _cities = [
    'Jakarta',
    'Surabaya',
    'Bandung',
    'Medan',
    'Semarang',
    'Makassar',
    'Yogyakarta',
    'Bali',
    'Palembang',
    'Tangerang',
  ];

  // Harga maksimum slider
  static const double _maxSliderPrice = 5000000;

  // State lokal panel filter (salinan dari provider, diterapkan saat "Terapkan")
  late String? _selectedCategory;
  late DateTime? _startDateFrom;
  late DateTime? _startDateTo;
  late RangeValues _priceRange;
  late String? _selectedCity;

  @override
  void initState() {
    super.initState();
    final filter = ref.read(searchFilterProvider);
    _selectedCategory = filter.category;
    _startDateFrom = filter.startDateFrom;
    _startDateTo = filter.startDateTo;
    _priceRange = RangeValues(
      filter.minPrice ?? 0,
      filter.maxPrice ?? _maxSliderPrice,
    );
    _selectedCity = filter.city;
  }

  /// Membuka date range picker.
  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 2)),
      initialDateRange: (_startDateFrom != null && _startDateTo != null)
          ? DateTimeRange(start: _startDateFrom!, end: _startDateTo!)
          : null,
      helpText: 'Pilih Rentang Tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      saveText: 'Simpan',
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) {
      setState(() {
        _startDateFrom = picked.start;
        _startDateTo = picked.end;
      });
    }
  }

  /// Menerapkan filter ke provider dan menutup bottom sheet.
  void _applyFilter() {
    final notifier = ref.read(searchFilterProvider.notifier);
    notifier.updateCategory(_selectedCategory);
    notifier.updateDateRange(_startDateFrom, _startDateTo);
    notifier.updatePriceRange(
      _priceRange.start > 0 ? _priceRange.start : null,
      _priceRange.end < _maxSliderPrice ? _priceRange.end : null,
    );
    notifier.updateCity(_selectedCity);
    Navigator.of(context).pop();
  }

  /// Mereset semua filter lokal.
  void _resetLocalFilter() {
    setState(() {
      _selectedCategory = null;
      _startDateFrom = null;
      _startDateTo = null;
      _priceRange = const RangeValues(0, _maxSliderPrice);
      _selectedCity = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = NumberFormat.currency(
        locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            // ── Handle ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // ── Header ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  Text(
                    'Filter Pencarian',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Semantics(
                    label: 'Reset semua filter',
                    button: true,
                    child: TextButton(
                      onPressed: _resetLocalFilter,
                      child: const Text('Reset'),
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // ── Konten filter ────────────────────────────────────────────
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  // ── Kategori ─────────────────────────────────────────
                  Text(
                    'Kategori',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategory == cat.value;
                      return Semantics(
                        label: 'Kategori ${cat.label}',
                        selected: isSelected,
                        button: true,
                        child: FilterChip(
                          label: Text(cat.label),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedCategory =
                                  selected ? cat.value : null;
                            });
                          },
                          selectedColor: theme.colorScheme.primaryContainer,
                          checkmarkColor:
                              theme.colorScheme.onPrimaryContainer,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? theme.colorScheme.onPrimaryContainer
                                : null,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),

                  // ── Rentang Tanggal ───────────────────────────────────
                  Text(
                    'Rentang Tanggal',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    label: 'Pilih rentang tanggal acara',
                    button: true,
                    child: InkWell(
                      onTap: _pickDateRange,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: (_startDateFrom != null ||
                                    _startDateTo != null)
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outline,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          color: (_startDateFrom != null ||
                                  _startDateTo != null)
                              ? theme.colorScheme.primaryContainer
                                  .withValues(alpha: 0.3)
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                              color: (_startDateFrom != null ||
                                      _startDateTo != null)
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _buildDateRangeLabel(),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: (_startDateFrom != null ||
                                          _startDateTo != null)
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (_startDateFrom != null ||
                                _startDateTo != null)
                              Semantics(
                                label: 'Hapus filter tanggal',
                                button: true,
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _startDateFrom = null;
                                      _startDateTo = null;
                                    });
                                  },
                                  child: Icon(
                                    Icons.close,
                                    size: 16,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Rentang Harga ─────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Rentang Harga',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${fmt.format(_priceRange.start)} – ${fmt.format(_priceRange.end)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    label:
                        'Slider rentang harga dari ${fmt.format(_priceRange.start)} hingga ${fmt.format(_priceRange.end)}',
                    child: RangeSlider(
                      values: _priceRange,
                      min: 0,
                      max: _maxSliderPrice,
                      divisions: 50,
                      labels: RangeLabels(
                        fmt.format(_priceRange.start),
                        _priceRange.end >= _maxSliderPrice
                            ? 'Maks'
                            : fmt.format(_priceRange.end),
                      ),
                      onChanged: (values) {
                        setState(() => _priceRange = values);
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        fmt.format(0),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        fmt.format(_maxSliderPrice),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ── Kota ─────────────────────────────────────────────
                  Text(
                    'Kota',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    label: 'Pilih kota',
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedCity,
                      hint: const Text('Semua kota'),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        prefixIcon:
                            const Icon(Icons.location_city_outlined),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          child: Text('Semua kota'),
                        ),
                        ..._cities.map(
                          (city) => DropdownMenuItem<String>(
                            value: city,
                            child: Text(city),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedCity = value);
                      },
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),

            // ── Tombol terapkan ──────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                12 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Semantics(
                  label: 'Terapkan filter pencarian',
                  button: true,
                  child: FilledButton(
                    onPressed: _applyFilter,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Terapkan Filter',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _buildDateRangeLabel() {
    if (_startDateFrom == null && _startDateTo == null) {
      return 'Pilih rentang tanggal';
    }
    final fmt = DateFormat('dd MMM yyyy', 'id_ID');
    final from =
        _startDateFrom != null ? fmt.format(_startDateFrom!) : '...';
    final to = _startDateTo != null ? fmt.format(_startDateTo!) : '...';
    return '$from – $to';
  }
}

// ---------------------------------------------------------------------------
// Data class untuk opsi kategori
// ---------------------------------------------------------------------------

class _CategoryOption {
  const _CategoryOption({required this.label, required this.value});

  final String label;
  final String value;
}

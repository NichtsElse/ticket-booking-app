import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/event_card.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/status_badge.dart';
import '../domain/event_provider.dart';
import '../domain/event_repository.dart';

/// Halaman pencarian dan penyaringan acara dengan infinite scroll & filter terpadu.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.text = ref.read(searchFilterProvider).searchQuery ?? '';
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(paginatedEventsProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final threshold = _scrollController.position.maxScrollExtent - 200;
    if (_scrollController.position.pixels >= threshold) {
      ref.read(paginatedEventsProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref
          .read(searchFilterProvider.notifier)
          .updateSearchQuery(value.trim().isEmpty ? null : value.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    ref.read(searchFilterProvider.notifier).updateSearchQuery(null);
  }

  Future<void> _openFilterSheet() async {
    final currentFilter = ref.read(searchFilterProvider);
    final result = await showModalBottomSheet<EventFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FilterBottomSheet(initialFilter: currentFilter),
    );
    if (result == null) return;

    final notifier = ref.read(searchFilterProvider.notifier);
    notifier.updateCategory(result.category);
    notifier.updateCity(result.city);
    notifier.updateDateRange(result.startDateFrom, result.startDateTo);
    notifier.updatePriceRange(result.minPrice, result.maxPrice);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<EventFilter>(searchFilterProvider, (prev, next) {
      if (prev != next) {
        ref.read(paginatedEventsProvider.notifier).refresh();
      }
    });

    final filter = ref.watch(searchFilterProvider);
    final paginatedState = ref.watch(paginatedEventsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Jelajahi Acara'),
        actions: [
          IconButton(
            tooltip: 'Filter acara',
            onPressed: _openFilterSheet,
            icon: Badge(
              isLabelVisible: !filter.isEmpty,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ResponsiveCenter(
        child: Column(
          children: [
            // ── Search Bar & Filter Button ────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari nama acara, venue, atau kota...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Hapus pencarian',
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: _clearSearch,
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _openFilterSheet,
                      icon: const Icon(Icons.filter_list_rounded, size: 20),
                      label: const Text('Filter'),
                    ),
                  ),
                ],
              ),
            ),

            // ── Active Filter Chips ───────────────────────────────────────
            if (!filter.isEmpty)
              _ActiveFilterBar(
                filter: filter,
                onClearCategory: () =>
                    ref.read(searchFilterProvider.notifier).updateCategory(null),
                onClearCity: () =>
                    ref.read(searchFilterProvider.notifier).updateCity(null),
                onClearDateRange: () => ref
                    .read(searchFilterProvider.notifier)
                    .updateDateRange(null, null),
                onClearPriceRange: () => ref
                    .read(searchFilterProvider.notifier)
                    .updatePriceRange(null, null),
                onResetAll: () {
                  _searchController.clear();
                  ref.read(searchFilterProvider.notifier).resetAll();
                },
              ),

            // ── Results List ──────────────────────────────────────────────
            Expanded(
              child: _buildResultsBody(paginatedState, cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsBody(PaginatedEventsState state, ColorScheme cs) {
    if (state.isLoading) {
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => const EventCardSkeleton(),
      );
    }

    if (state.errorMessage != null && state.events.isEmpty) {
      return AppErrorState(
        error: state.errorMessage!,
        onRetry: () => ref.read(paginatedEventsProvider.notifier).refresh(),
      );
    }

    if (state.events.isEmpty) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'Tidak ada acara yang cocok',
        subtitle: 'Coba ubah kata kunci pencarian atau atur ulang filter Anda.',
        actionLabel: 'Reset Filter',
        onAction: () {
          _searchController.clear();
          ref.read(searchFilterProvider.notifier).resetAll();
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(paginatedEventsProvider.notifier).refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;
          if (!isWide) {
            return ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount:
                  state.events.length + (state.isLoadingMore ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index >= state.events.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final event = state.events[index];
                return EventCard(
                  event: event,
                  onTap: () => context.push('/acara/${event.id}'),
                );
              },
            );
          }

          final cols = constraints.maxWidth >= 980 ? 3 : 2;
          return GridView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: state.events.length + (state.isLoadingMore ? 1 : 0),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 180,
            ),
            itemBuilder: (context, index) {
              if (index >= state.events.length) {
                return const Center(child: CircularProgressIndicator());
              }
              final event = state.events[index];
              return EventCard(
                event: event,
                onTap: () => context.push('/acara/${event.id}'),
              );
            },
          );
        },
      ),
    );
  }
}

class _ActiveFilterBar extends StatelessWidget {
  final EventFilter filter;
  final VoidCallback onClearCategory;
  final VoidCallback onClearCity;
  final VoidCallback onClearDateRange;
  final VoidCallback onClearPriceRange;
  final VoidCallback onResetAll;

  const _ActiveFilterBar({
    required this.filter,
    required this.onClearCategory,
    required this.onClearCity,
    required this.onClearDateRange,
    required this.onClearPriceRange,
    required this.onResetAll,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          if (filter.category != null) ...[
            InputChip(
              label: Text(CategoryBadge.labelFor(filter.category!)),
              onDeleted: onClearCategory,
            ),
            const SizedBox(width: 8),
          ],
          if (filter.city != null) ...[
            InputChip(
              label: Text(filter.city!),
              onDeleted: onClearCity,
            ),
            const SizedBox(width: 8),
          ],
          if (filter.startDateFrom != null || filter.startDateTo != null) ...[
            InputChip(
              label: Text(
                filter.startDateFrom != null && filter.startDateTo != null
                    ? '${AppFormatters.formatShortDate(filter.startDateFrom!)} - ${AppFormatters.formatShortDate(filter.startDateTo!)}'
                    : 'Rentang Tanggal',
              ),
              onDeleted: onClearDateRange,
            ),
            const SizedBox(width: 8),
          ],
          if (filter.minPrice != null || filter.maxPrice != null) ...[
            InputChip(
              label: Text(
                filter.maxPrice == 0
                    ? 'Gratis'
                    : '${filter.minPrice != null ? AppFormatters.formatCompactCurrency(filter.minPrice!) : 'Rp 0'} - ${filter.maxPrice != null ? AppFormatters.formatCompactCurrency(filter.maxPrice!) : '∞'}',
              ),
              onDeleted: onClearPriceRange,
            ),
            const SizedBox(width: 8),
          ],
          TextButton(
            onPressed: onResetAll,
            child: const Text('Reset Semua'),
          ),
        ],
      ),
    );
  }
}

class _FilterBottomSheet extends StatefulWidget {
  final EventFilter initialFilter;

  const _FilterBottomSheet({required this.initialFilter});

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  static const _categories = [
    'musik',
    'olahraga',
    'teater',
    'seminar',
    'pameran',
  ];

  static const _cities = [
    'Jakarta',
    'Bandung',
    'Surabaya',
    'Yogyakarta',
    'Bali',
    'Medan',
    'Semarang',
    'Makassar',
  ];

  String? _selectedCategory;
  String? _selectedCity;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  double? _minPrice;
  double? _maxPrice;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialFilter.category;
    _selectedCity = widget.initialFilter.city;
    _dateFrom = widget.initialFilter.startDateFrom;
    _dateTo = widget.initialFilter.startDateTo;
    _minPrice = widget.initialFilter.minPrice;
    _maxPrice = widget.initialFilter.maxPrice;
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365 * 2)),
      initialDateRange: _dateFrom != null && _dateTo != null
          ? DateTimeRange(start: _dateFrom!, end: _dateTo!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _dateFrom = picked.start;
        _dateTo = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
        );
      });
    }
  }

  void _reset() {
    setState(() {
      _selectedCategory = null;
      _selectedCity = null;
      _dateFrom = null;
      _dateTo = null;
      _minPrice = null;
      _maxPrice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.subtleBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Filter Acara', style: theme.textTheme.headlineSmall),
                TextButton(
                  onPressed: _reset,
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Text('Kategori', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                final selected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(CategoryBadge.labelFor(cat)),
                  selected: selected,
                  onSelected: (val) {
                    setState(() => _selectedCategory = val ? cat : null);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            Text('Kota', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              key: ValueKey(_selectedCity),
              initialValue: _selectedCity,
              decoration: const InputDecoration(
                hintText: 'Semua Kota',
                prefixIcon: Icon(Icons.location_city_rounded),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Semua Kota'),
                ),
                ..._cities.map(
                  (city) => DropdownMenuItem<String?>(
                    value: city,
                    child: Text(city),
                  ),
                ),
              ],
              onChanged: (val) => setState(() => _selectedCity = val),
            ),
            const SizedBox(height: 16),

            Text('Rentang Tanggal', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDateRange,
                    icon: const Icon(Icons.date_range_rounded, size: 18),
                    label: Text(
                      _dateFrom != null && _dateTo != null
                          ? '${AppFormatters.formatShortDate(_dateFrom!)} - ${AppFormatters.formatShortDate(_dateTo!)}'
                          : 'Pilih Rentang Tanggal',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (_dateFrom != null || _dateTo != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Hapus tanggal',
                    onPressed: () => setState(() {
                      _dateFrom = null;
                      _dateTo = null;
                    }),
                    icon: const Icon(Icons.clear_rounded),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            Text('Rentang Harga', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Gratis'),
                  selected: _maxPrice == 0,
                  onSelected: (v) => setState(() {
                    _minPrice = v ? 0 : null;
                    _maxPrice = v ? 0 : null;
                  }),
                ),
                ChoiceChip(
                  label: const Text('< Rp 200rb'),
                  selected: _minPrice == 0 && _maxPrice == 200000,
                  onSelected: (v) => setState(() {
                    _minPrice = v ? 0 : null;
                    _maxPrice = v ? 200000 : null;
                  }),
                ),
                ChoiceChip(
                  label: const Text('Rp 200rb - Rp 500rb'),
                  selected: _minPrice == 200000 && _maxPrice == 500000,
                  onSelected: (v) => setState(() {
                    _minPrice = v ? 200000 : null;
                    _maxPrice = v ? 500000 : null;
                  }),
                ),
                ChoiceChip(
                  label: const Text('> Rp 500rb'),
                  selected: _minPrice == 500000 && _maxPrice == null,
                  onSelected: (v) => setState(() {
                    _minPrice = v ? 500000 : null;
                    _maxPrice = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    widget.initialFilter.copyWith(
                      category: _selectedCategory,
                      clearCategory: _selectedCategory == null,
                      city: _selectedCity,
                      clearCity: _selectedCity == null,
                      startDateFrom: _dateFrom,
                      startDateTo: _dateTo,
                      clearDateRange: _dateFrom == null && _dateTo == null,
                      minPrice: _minPrice,
                      maxPrice: _maxPrice,
                      clearPriceRange: _minPrice == null && _maxPrice == null,
                    ),
                  );
                },
                child: const Text('Terapkan Filter'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

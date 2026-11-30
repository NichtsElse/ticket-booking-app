import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/event_model.dart';
import 'app_image.dart';
import 'status_badge.dart';

/// Kartu acara modern dengan efek sentuh (InkWell), badge kategori,
/// indikator stok menipis, dan dukungan penuh Light & Dark Mode.
class EventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;
  final bool isHorizontal;

  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.isHorizontal = false,
  });

  @override
  Widget build(BuildContext context) {
    return isHorizontal
        ? _HorizontalEventCard(event: event, onTap: onTap)
        : _VerticalEventCard(event: event, onTap: onTap);
  }
}

class _HorizontalEventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;

  const _HorizontalEventCard({
    required this.event,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final available = event.totalAvailableTickets;
    final isLowStock = available > 0 && available <= 20;

    return Semantics(
      label:
          'Acara ${event.name}, ${AppFormatters.formatShortDate(event.startDate)}, di ${event.city}',
      button: true,
      child: SizedBox(
        width: 268,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    AppImage(
                      imageUrl: event.bannerUrl,
                      category: event.category,
                      height: 132,
                      width: double.infinity,
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: CategoryBadge(
                        category: event.category,
                        overlay: true,
                      ),
                    ),
                    if (isLowStock)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Sisa $available',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: c.onAccent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${AppFormatters.formatShortDate(event.startDate)} • ${AppFormatters.formatTime(event.startDate)}',
                                style: theme.textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: c.mutedText,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                '${event.location}, ${event.city}',
                                style: theme.textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(child: _EventPriceText(event: event)),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: cs.primary,
                            ),
                          ],
                        ),
                      ],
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

class _VerticalEventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;

  const _VerticalEventCard({
    required this.event,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final available = event.totalAvailableTickets;

    return Semantics(
      label:
          'Acara ${event.name}, ${AppFormatters.formatShortDate(event.startDate)}, di ${event.city}',
      button: true,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppImage(
                  imageUrl: event.bannerUrl,
                  category: event.category,
                  width: 112,
                  height: 134,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CategoryBadge(category: event.category),
                          const SizedBox(width: 6),
                          if (available > 0 && available <= 20)
                            Flexible(
                              child: Text(
                                'Sisa $available',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: c.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        event.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${AppFormatters.formatShortDate(event.startDate)} • ${AppFormatters.formatTime(event.startDate)}',
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: c.mutedText,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${event.location}, ${event.city}',
                              style: theme.textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: _EventPriceText(event: event)),
                          if (!event.hasAvailableTickets)
                            Text(
                              'Habis',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: c.danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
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

class _EventPriceText extends StatelessWidget {
  final EventModel event;

  const _EventPriceText({required this.event});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lowestPrice = event.lowestPrice;

    if (lowestPrice == null) {
      return Text(
        'Gratis',
        style: theme.textTheme.titleSmall?.copyWith(
          color: context.appColors.success,
          fontWeight: FontWeight.w700,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (lowestPrice == 0) {
      return Text(
        'Mulai Gratis',
        style: theme.textTheme.titleSmall?.copyWith(
          color: context.appColors.success,
          fontWeight: FontWeight.w700,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Text(
      'Mulai ${AppFormatters.formatCurrency(lowestPrice)}',
      style: theme.textTheme.titleSmall?.copyWith(
        color: cs.primary,
        fontWeight: FontWeight.w700,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

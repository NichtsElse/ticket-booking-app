import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Pemilih jumlah tiket dengan target sentuh minimal 48x48dp (WCAG & Android HIG).
class QuantityStepper extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String? itemLabel;

  const QuantityStepper({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 5,
    required this.onChanged,
    this.itemLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final canDecrement = value > min;
    final canIncrement = value < max;

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.appColors.subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: itemLabel != null
                ? 'Kurangi jumlah $itemLabel'
                : 'Kurangi jumlah tiket',
            button: true,
            child: IconButton(
              onPressed: canDecrement ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove_rounded, size: 20),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: 'Kurangi',
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Semantics(
            label: itemLabel != null
                ? 'Tambah jumlah $itemLabel'
                : 'Tambah jumlah tiket',
            button: true,
            child: IconButton(
              onPressed: canIncrement ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add_rounded, size: 20),
              color: cs.primary,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: 'Tambah',
            ),
          ),
        ],
      ),
    );
  }
}

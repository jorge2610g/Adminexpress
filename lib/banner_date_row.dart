import 'package:flutter/material.dart';

/// Fecha «Desde» o «Hasta» de un banner; se puede quitar.
class AdminBannerDateRow extends StatelessWidget {
  final String label;
  final String empty;
  final DateTime? value;
  final bool endOfDay;
  final ValueChanged<DateTime?> onChanged;
  const AdminBannerDateRow({
    super.key,
    required this.label,
    required this.empty,
    required this.value,
    required this.onChanged,
    this.endOfDay = false,
  });

  @override
  Widget build(BuildContext context) {
    final date = value;
    String two(int n) => n.toString().padLeft(2, '0');
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? now,
          firstDate: DateTime(2025),
          lastDate: DateTime(now.year + 3),
        );
        if (picked == null) return;
        onChanged(
          endOfDay
              ? DateTime(picked.year, picked.month, picked.day, 23, 59, 59)
              : picked,
        );
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: date == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(date == null ? empty : '${two(date.day)}/${two(date.month)}/${date.year}'),
      ),
    );
  }
}

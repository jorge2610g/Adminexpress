part of 'admin_cities_page.dart';

const _blue = Color(0xFF2563EB);
const _muted = Color(0xFF64748B);

Color _partnerBrandColorValue(dynamic value) {
  final text = value?.toString() ?? '';
  final hex = text.startsWith('#') ? text.substring(1) : text;
  final parsed = int.tryParse(hex, radix: 16);
  return parsed == null ? const Color(0xFFEAF2FF) : Color(0xFF000000 | parsed);
}

class _MiniStatus extends StatelessWidget {
  final String text;
  final bool positive;

  final bool warning;

  const _MiniStatus({
    required this.text,
    required this.positive,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = warning
        ? const Color(0xFFFEF0C7)
        : positive
            ? const Color(0xFFE8F8EF)
            : const Color(0xFFF2F4F7);
    final fg = warning
        ? const Color(0xFFB54708)
        : positive
            ? const Color(0xFF14804A)
            : const Color(0xFF667085);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty({required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(text, style: const TextStyle(color: _muted)),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  final String title;
  const _Loading({required this.title});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 18),
        const LinearProgressIndicator(),
      ],
    );
  }
}

class _Error extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const _Error({
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 46),
              const SizedBox(height: 10),
              Text(friendlyError(error)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
}

num? _num(String value) {
  return num.tryParse(value.trim().replaceAll(',', '.'));
}

void _snack(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(friendlyError(error))),
  );
}

String _formatDate(Object? raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return '—';
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return day + '/' + month + '/' + date.year.toString() + ' · ' + hour + ':' + minute;
}

Color _securityTone(String? type) {
  switch (type) {
    case 'safe':
      return const Color(0xFF12B76A);
    case 'caution':
      return const Color(0xFFF79009);
    default:
      return const Color(0xFFD92D20);
  }
}

String _securityLabel(String? type) {
  switch (type) {
    case 'safe':
      return 'Zona segura';
    case 'caution':
      return 'Precaución';
    default:
      return 'Zona roja';
  }
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

/// Dos campos por fila en pantallas anchas.
List<Widget> _pairs(BuildContext context, List<Widget> fields) {
  final wide = !adminNarrow(context);
  return [
    for (var i = 0; i < fields.length; i += wide ? 2 : 1)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: fields[i]),
                const SizedBox(width: 10),
                Expanded(child: i + 1 < fields.length ? fields[i + 1] : const SizedBox()),
              ])
            : fields[i],
      ),
  ];
}

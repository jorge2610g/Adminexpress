import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'core/admin_controls.dart';

import 'admin_services_model.dart';
import 'core/admin_page_visibility.dart';

/// Sonido de alerta desbloqueado por un clic del usuario. Los navegadores solo
/// permiten audio después de una interacción; el estado dura lo que la página.
bool _alertSoundUnlocked = false;
bool _alertSoundMuted = false;

/// Emergencias abiertas que ve todo lo que está dentro del módulo.
class AdminAlertsFeed extends InheritedWidget {
  /// `null` mientras llega la primera consulta.
  final List<Map<String, dynamic>>? rows;
  final Object? error;
  final VoidCallback retry;
  const AdminAlertsFeed({super.key, required this.rows, this.error, required this.retry, required super.child});

  static AdminAlertsFeed of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AdminAlertsFeed>()!;

  @override
  bool updateShouldNotify(AdminAlertsFeed old) => old.rows != rows || old.error != error;
}

/// Marco del módulo Alertas. Mientras está abierto consulta las emergencias cada
/// 10 s con polling (no usa realtime). Si aparece una alerta abierta que no estaba
/// en la consulta anterior, suena el aviso y se muestra un banner rojo con «Ver
/// alerta». La primera consulta solo fija la base: las alertas que ya estaban
/// abiertas no suenan al abrir.
class AdminAlertsFrame extends StatefulWidget {
  final int revision;
  final Future<List<Map<String, dynamic>>> Function() loadAlerts;
  final void Function(Map<String, dynamic> row) onOpenAlert;
  final ValueChanged<int>? onCount;
  final Widget child;

  /// `false` si la cuenta no tiene Emergencias: no se consulta nada.
  final bool watch;

  const AdminAlertsFrame({
    super.key,
    required this.revision,
    required this.loadAlerts,
    required this.onOpenAlert,
    this.onCount,
    required this.child,
    this.watch = true,
  });

  @override
  State<AdminAlertsFrame> createState() => _AdminAlertsFrameState();
}

class _AdminAlertsFrameState extends State<AdminAlertsFrame> {
  static const Duration _pollEvery = Duration(seconds: 10);
  static const String _alertAsset = 'sounds/alerta_sos.wav';

  AudioPlayer? _audio;
  /// Tras `dispose` no se crea otro.
  AudioPlayer? get _player => mounted ? _audio ??= AudioPlayer() : null;
  Timer? _timer;
  bool _polling = false;
  bool _baselineReady = false;
  final Set<String> _openIds = <String>{};
  List<Map<String, dynamic>>? _rows;
  Object? _error;
  Map<String, dynamic>? _newAlert;
  int _newCount = 0;

  @override
  void initState() {
    super.initState();
    if (!widget.watch) return;
    unawaited(_poll());
    _timer = Timer.periodic(_pollEvery, (_) => unawaited(_poll()));
  }

  @override
  void didUpdateWidget(covariant AdminAlertsFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) unawaited(_poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audio?.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    if (!widget.watch) return;
    if (_polling || !mounted || !adminPageIsVisible()) return;
    _polling = true;
    try {
      final rows = await widget.loadAlerts();
      if (!mounted) return;
      final fresh = rows.where((row) => !_openIds.contains(row['id'].toString())).toList();
      final announce = _baselineReady && fresh.isNotEmpty;
      _openIds
        ..clear()
        ..addAll(rows.map((row) => row['id'].toString()));
      setState(() {
        _rows = rows;
        _error = null;
        _baselineReady = true;
        if (announce) {
          _newAlert = fresh.first;
          _newCount = fresh.length;
        }
      });
      widget.onCount?.call(rows.length);
      if (announce) unawaited(_playAlert());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      _polling = false;
    }
  }

  Future<void> _playAlert() async {
    if (!_alertSoundUnlocked || _alertSoundMuted) return;
    try {
      await _player?.stop();
      await _player?.play(AssetSource(_alertAsset));
    } catch (_) {
      // Si el navegador bloquea el audio, el banner visual sigue visible.
    }
  }

  Future<void> _toggleSound() async {
    if (_alertSoundUnlocked && !_alertSoundMuted) {
      setState(() => _alertSoundMuted = true);
      return;
    }
    try {
      await _player?.play(AssetSource(_alertAsset), volume: 1);
      _alertSoundUnlocked = true;
      _alertSoundMuted = false;
    } catch (_) {
      _alertSoundUnlocked = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('El navegador bloqueó el sonido. Vuelve a pulsar «Activar sonido».')));
      }
    }
    if (mounted) setState(() {});
  }

  void _dismissBanner() => setState(() {
        _newAlert = null;
        _newCount = 0;
      });

  Widget _header(double side) {
    final n = _rows?.length;
    final on = _alertSoundUnlocked && !_alertSoundMuted;
    const icon = Icon(Icons.volume_up_rounded, size: 18);
    return Padding(
      padding: EdgeInsets.fromLTRB(side, side < 22 ? 12 : 20, side, 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Row(children: [
          Expanded(
            child: Text(
                switch (n) { null => '', 0 => 'Sin emergencias', 1 => '1 emergencia abierta', _ => '$n emergencias abiertas' },
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          ),
          AdminSmallButtons(
            child: on
                ? TextButton.icon(onPressed: _toggleSound, icon: icon, label: const Text('Sonido activado'))
                : OutlinedButton.icon(onPressed: _toggleSound, icon: icon, label: const Text('Activar sonido')),
          ),
        ]),
      ),
    );
  }

  Widget _banner(double side) {
    final alert = _newAlert!;
    final name = svText(alert['user_name']);
    final who = name.isEmpty ? 'Usuario Express' : name;
    final text = _newCount > 1
        ? 'Hay $_newCount alertas SOS nuevas. La más reciente es de $who.'
        : 'Nueva alerta SOS de $who.';
    return Container(
      margin: EdgeInsets.fromLTRB(side, 8, side, 0),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(color: svRed, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        const Icon(Icons.sos_rounded, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        TextButton(
          onPressed: () {
            _dismissBanner();
            widget.onOpenAlert(alert);
          },
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          child: const Text('Ver alerta'),
        ),
        IconButton(
          tooltip: 'Cerrar aviso',
          onPressed: _dismissBanner,
          icon: const Icon(Icons.close_rounded, color: Colors.white),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < 700 ? 12.0 : 22.0;
    return AdminAlertsFeed(
      rows: _rows,
      error: _error,
      retry: () => unawaited(_poll()),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.watch) _header(side),
        if (_newAlert != null) _banner(side),
        if (_error != null && _rows != null)
          Padding(
            padding: EdgeInsets.fromLTRB(side, 8, side, 0),
            child: const Text('No se pudo actualizar la lista. Se reintentará en 10 segundos.',
                style: TextStyle(color: Color(0xFFB42318), fontWeight: FontWeight.w700)),
          ),
        Expanded(child: widget.child),
      ]),
    );
  }
}

/// Sabe si la ciudad tiene viajes (de eso depende «Sombrillas»). Mientras no se
/// sabe dice que no. Vuelve a preguntar al cambiar de ciudad o entorno y, si la
/// consulta falló, en el siguiente refresco.
class AdminZoneRides extends StatefulWidget {
  final String channel, zoneId;
  final int revision;
  final Future<Set<String>> Function(String channel, String zoneId) load;
  final Widget Function(BuildContext context, bool rides) builder;
  const AdminZoneRides({
    super.key,
    required this.channel,
    required this.zoneId,
    required this.revision,
    required this.load,
    required this.builder,
  });

  @override
  State<AdminZoneRides> createState() => _AdminZoneRidesState();
}

class _AdminZoneRidesState extends State<AdminZoneRides> {
  Set<String>? _services;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant AdminZoneRides old) {
    super.didUpdateWidget(old);
    if (old.channel != widget.channel || old.zoneId != widget.zoneId) {
      _services = null;
      unawaited(_load());
    } else if (old.revision != widget.revision) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final ask = ++_asked;
    try {
      final services = await widget.load(widget.channel, widget.zoneId);
      if (mounted && ask == _asked) setState(() => _services = services);
    } catch (_) {
      // Sin respuesta no se guarda nada: se reintenta en el siguiente refresco.
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _services?.contains('viaje') ?? false);
}

import 'package:flutter/material.dart';

import 'admin_benefits.dart' show PromoAction;
import 'admin_module_ui.dart';
import 'admin_money_common.dart' show MoneyRpc, moneyError, moneyMap, moneyRows, moneyRpc;
import 'admin_people_board.dart';
import 'admin_services_dialogs.dart';
import 'admin_services_model.dart';
import 'core/admin_friendly_error.dart';

// Todas: cupones, premios, retos, banners y campeonatos de la ciudad en una lista.

class Promo {
  /// coupon, gift, activation, loyalty, referral, referral_commission, driver_challenge, banner o championship.
  final String type, id, name, detail, usage, state;
  final bool drivers;
  const Promo(this.type, this.id, this.name, {this.detail = '', this.usage = '', this.state = 'active', this.drivers = false});

  bool get running => state == 'active' || state == 'scheduled';

  String get label => const {
        'coupon': 'Cupón',
        'gift': 'Cupón de regalo',
        'activation': 'Automática',
        'loyalty': 'Fidelidad',
        'referral': 'Referidos',
        'referral_commission': 'Referidos',
        'driver_challenge': 'Reto',
        'banner': 'Banner',
        'championship': 'Campeonato',
      }[type]!;
}

const _programTypes = ['coupon', 'activation', 'loyalty', 'referral', 'referral_commission', 'driver_challenge'];

Promo promoFromProgram(String type, Map<String, dynamic> row) {
  final config = moneyMap(row['config']);
  final usage = [
    for (final (key, word) in const [('uses', 'usos'), ('participants', 'participando'), ('activations', 'activaciones')])
      if (config[key] != null) '${config[key]} $word',
  ].join(' · ');
  return Promo(
    type,
    '${row['id']}',
    '${row['name'] ?? config['code'] ?? 'Sin nombre'}',
    detail: '${row['description'] ?? ''}',
    usage: usage,
    state: '${row['state'] ?? 'draft'}',
    drivers: const {'driver_challenge', 'referral', 'referral_commission'}.contains(type) || config['audience'] == 'drivers',
  );
}

/// Una fila por campaña de cupones de regalo, con lo que dice cada código.
List<Promo> promosFromGifts(List<Map<String, dynamic>> codes) {
  final byCampaign = <String, List<Map<String, dynamic>>>{};
  for (final c in codes) {
    byCampaign.putIfAbsent('${c['campaign'] ?? 'Cupones de regalo'}', () => []).add(c);
  }
  return [
    for (final MapEntry(key: name, value: rows) in byCampaign.entries)
      () {
        final value = num.tryParse('${rows.first['value'] ?? ''}');
        final amount = value == null
            ? ''
            : rows.first['discount_type'] == 'percent'
                ? '${value % 1 == 0 ? value.toInt() : value} % · '
                : '${value % 1 == 0 ? value.toInt() : value} de descuento · ';
        final used = rows.where((r) => r['status'] == 'used').length;
        return Promo('gift', name, name,
            detail: '$amount${rows.length} códigos para repartir',
            usage: '$used de ${rows.length} usados',
            state: rows.any((r) => const {'available', 'claimed', 'reserved'}.contains(r['status'])) ? 'active' : 'closed');
      }(),
  ];
}

class AdminPromosList extends StatefulWidget {
  const AdminPromosList({
    super.key,
    required this.zoneId,
    required this.programsChannel,
    required this.bannersChannel,
    required this.championshipChannel,
    required this.onAction,
    this.programs = true,
    this.banners = true,
    this.championship = true,
    this.gifts = false,
    this.canEditPrograms = true,
    this.canEditBanners = true,
    MoneyRpc? rpc,
  }) : rpc = rpc ?? moneyRpc;

  final String zoneId;
  final String programsChannel, bannersChannel, championshipChannel;

  /// Qué fuentes puede ver la cuenta.
  final bool programs, banners, championship;

  /// Los cupones de regalo solo los lee el super administrador.
  final bool gifts;
  final bool canEditPrograms, canEditBanners;
  final Future<void> Function(Promo promo, PromoAction action) onAction;
  final MoneyRpc rpc;

  @override
  State<AdminPromosList> createState() => _AdminPromosListState();
}

class _AdminPromosListState extends State<AdminPromosList> {
  List<Promo>? rows;
  List<String> errors = const [];
  int asked = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mine = ++asked;
    final failed = <String>[];
    Future<List<Promo>> read(String what, Future<List<Promo>> Function() run) async {
      try {
        return await run();
      } catch (e) {
        failed.add('$what: ${friendlyError(e)}');
        return const [];
      }
    }

    final found = await Future.wait([
      if (widget.programs)
        for (final type in _programTypes)
          read('Cupones y premios', () async => [
                for (final r in moneyRows(await widget.rpc('admin_benefit_program_list',
                    {'p_zone_id': widget.zoneId, 'p_channel': widget.programsChannel, 'p_type': type})))
                  promoFromProgram(type, r),
              ]),
      if (widget.programs && widget.gifts)
        read('Cupones de regalo', () async => promosFromGifts(moneyRows(await widget.rpc('admin_gift_coupons_list_v1',
            {'p_zone_id': widget.zoneId, 'p_channel': widget.programsChannel, 'p_campaign': null, 'p_limit': 500})))),
      if (widget.championship)
        read('Campeonato', () async => [
              for (final r in moneyRows(await widget.rpc(
                  'admin_driver_championship_list', {'p_zone_id': widget.zoneId, 'p_channel': widget.championshipChannel})))
                Promo('championship', '${r['id']}', '${r['title'] ?? 'Campeonato'}',
                    state: r['finalized_at'] != null ? 'closed' : '${r['state'] ?? 'draft'}', drivers: true),
            ]),
      if (widget.banners)
        read('Banners', () async => [
              for (final r in moneyRows(await widget.rpc(
                  'admin_landing_banners_list_v2', {'p_zone_id': widget.zoneId, 'p_channel': widget.bannersChannel})))
                Promo('banner', '${r['id']}', '${r['title'] ?? 'Banner'}',
                    detail: '${r['subtitle'] ?? ''}',
                    usage: '${r['impressions'] ?? 0} vistas · ${r['clicks'] ?? 0} clics',
                    state: r['active'] == true ? 'active' : 'draft'),
            ]),
    ]);
    if (!mounted || mine != asked) return;
    setState(() {
      rows = [for (final list in found) ...list];
      errors = failed.toSet().toList();
    });
  }

  Future<void> _act(Promo p, PromoAction action) async {
    await widget.onAction(p, action);
    if (mounted) await _load();
  }

  bool _canEdit(Promo p) => p.type == 'banner' ? widget.canEditBanners : widget.canEditPrograms;

  Widget _row(Promo p) {
    final edit = _canEdit(p);
    final championship = p.type == 'championship';
    if (p.type == 'gift') {
      return AdminRow(
        icon: Icons.card_giftcard_outlined,
        title: p.name,
        badge: SvChip(p.label, p.running ? svBlue : svGray),
        subtitle: '${p.detail} · ${p.usage}',
        onTap: () => _act(p, PromoAction.open),
        actions: [PeopleAction(Icons.history_rounded, 'Ver códigos y quién los usó', () => _act(p, PromoAction.open))],
      );
    }
    return AdminRow(
      icon: switch (p.type) {
        'banner' => Icons.view_carousel_outlined,
        'championship' => Icons.emoji_events_outlined,
        'coupon' => Icons.local_offer_outlined,
        'loyalty' => Icons.loyalty_outlined,
        'activation' => Icons.auto_awesome_rounded,
        'driver_challenge' => Icons.flag_outlined,
        'referral' || 'referral_commission' => Icons.group_add_outlined,
        _ => Icons.card_giftcard_rounded,
      },
      color: p.drivers ? svPurple : svBlue,
      title: p.name,
      badge: SvChip(p.state == 'scheduled' ? '${p.label} · programada' : p.label, p.running ? svBlue : svGray),
      subtitle: [p.detail, p.usage].where((e) => e.isNotEmpty).join(' · '),
      onTap: () => _act(p, edit ? PromoAction.edit : PromoAction.open),
      actions: [
        PeopleAction(edit ? Icons.edit_outlined : Icons.visibility_outlined, edit ? 'Editar' : 'Ver',
            () => _act(p, edit ? PromoAction.edit : PromoAction.open)),
        if (!championship)
          PeopleAction(
              p.type == 'banner' ? Icons.trending_up_rounded : Icons.people_outline,
              p.type == 'banner' ? 'Estadísticas' : p.type == 'coupon' ? 'Quién lo usó' : 'Quién participa',
              () => _act(p, PromoAction.people)),
        if (!championship && edit)
          p.running
              ? PeopleAction(Icons.pause_circle_outline, 'Apagar', () => _act(p, PromoAction.turnOff))
              : PeopleAction(Icons.replay_rounded, 'Repetir', () => _act(p, PromoAction.turnOn)),
        if (p.type == 'banner' && edit)
          PeopleAction(Icons.delete_outline, 'Eliminar', () => _act(p, PromoAction.delete)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AdminModulePage(
        onRefresh: _load,
        children: [
          if (errors.isNotEmpty) moneyError(errors.join('\n'), _load),
          AdminBoard<Promo>(
            rows: rows,
            searchHint: 'Buscar promoción',
            searchText: (p) => '${p.name} ${p.label} ${p.detail}',
            empty: errors.isEmpty ? 'No hay promociones.' : 'Sin resultados en lo que sí cargó.',
            emptyIcon: Icons.card_giftcard_rounded,
            tabs: [
              AdminBoardTab('on', 'Activas', (p) => p.running),
              AdminBoardTab('passengers', 'Pasajeros', (p) => p.running && !p.drivers),
              AdminBoardTab('drivers', 'Conductores', (p) => p.running && p.drivers),
              AdminBoardTab('off', 'Terminadas', (p) => !p.running),
            ],
            row: (_, p) => _row(p),
          ),
        ],
      );
}

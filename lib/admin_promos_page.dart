import 'package:flutter/material.dart';

import 'admin_benefits.dart';
import 'admin_driver_championship.dart';
import 'admin_driver_levels.dart';
import 'admin_driver_priority.dart';
import 'admin_free_trip_background.dart';
import 'admin_home_sections.dart';
import 'admin_landing_banners.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart' show MoneyRpc;
import 'admin_promo_access.dart';
import 'admin_promos_list.dart';
import 'admin_rules.dart';

/// Promociones: todas, niveles, campeonato y reglas en una sola fila de pestañas.
class AdminPromosPage extends StatefulWidget {
  const AdminPromosPage({
    super.key,
    required this.zoneId,
    required this.countryCode,
    this.programsChannel = 'production',
    this.bannersChannel = 'production',
    this.championshipChannel = 'production',
    this.levelsChannel = 'production',
    this.programs = true,
    this.banners = true,
    this.championship = true,
    this.levels = true,
    this.access = const AdminPromoAccess(),
    this.canNotify = false,
    this.canEditLevels = false,
    this.canEditRules = false,
    this.centralAdmin = false,
    this.allowPreview = true,
    this.superAdmin = false,
    this.couponRules = const [],
    this.initialTab = 'todas',
    this.rpc,
  });

  final String zoneId;
  final String? countryCode;
  final String programsChannel, bannersChannel, championshipChannel, levelsChannel;

  /// Qué módulos abre la cuenta.
  final bool programs, banners, championship, levels;
  /// Con permiso para enviar avisos al teléfono.
  final bool canNotify;
  final bool canEditLevels, canEditRules, centralAdmin, allowPreview;
  final AdminPromoAccess access;

  /// Cupones de regalo: el servidor solo responde al super administrador.
  final bool superAdmin;

  /// Interruptores de cupones, por ciudad y entorno.
  final List<AdminRuleGroup> couponRules;

  /// todas, niveles, campeonato o reglas.
  final String initialTab;
  final MoneyRpc? rpc;

  @override
  State<AdminPromosPage> createState() => _AdminPromosPageState();
}

class _AdminPromosPageState extends State<AdminPromosPage> {
  late String tab = widget.initialTab;
  int revision = 0;

  /// Abre la ventana de una promoción sobre esta misma pantalla. La página que sabe
  /// hacerlo queda montada sin dibujarse y avisa cuando se cerró todo.
  Future<void> _window(Widget Function(VoidCallback done) page) {
    var closed = false;
    return showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      barrierDismissible: false,
      builder: (host) => page(() {
        if (closed || !host.mounted) return;
        closed = true;
        final route = ModalRoute.of(host);
        if (route != null) Navigator.of(host).removeRoute(route);
      }),
    );
  }

  Future<void> _program(String type, PromoAction action, [String? id]) => _window((done) => AdminBenefitsPage(
        channel: widget.programsChannel,
        zoneId: widget.zoneId,
        countryCode: widget.countryCode,
        startType: type,
        startId: id,
        startAction: action,
        canEdit: widget.access.programs,
        ownZoneOnly: widget.access.operator,
        onDone: done,
      ));

  Future<void> _banner(PromoAction action, [String? id]) => _window((done) => AdminLandingBannersPage(
        channel: widget.bannersChannel,
        zoneId: widget.zoneId,
        canEdit: widget.access.banners,
        canEditBackground: widget.access.background,
        canEditMoney: widget.access.adMoney,
        startAction: action,
        startId: id,
        onDone: done,
      ));

  Future<void> _championship({String? id}) => _window((done) => AdminDriverChampionshipPage(
        channel: widget.championshipChannel,
        countryCode: widget.countryCode,
        zoneId: widget.zoneId,
        canEdit: widget.access.championship,
        canMoney: widget.access.money,
        canNotify: widget.canNotify,
        startId: id,
        create: id == null,
        onDone: done,
      ));

  Future<void> _act(Promo p, PromoAction action) async {
    switch (p.type) {
      case 'banner':
        await _banner(action, p.id);
      case 'championship':
        // Un campeonato terminado no se edita: se ve en su pestaña.
        if (action == PromoAction.edit && p.running) {
          await _championship(id: p.id);
        } else {
          setState(() => tab = 'campeonato');
        }
      case 'gift':
        await _program('gifts', PromoAction.open);
      default:
        await _program(p.type, action, p.id);
    }
  }

  Future<void> _create(String what) async {
    if (what == 'banner') {
      await _banner(PromoAction.create);
    } else if (what == 'championship') {
      await _championship();
    } else {
      await _program(what, what == 'referral' || what == 'gifts' ? PromoAction.open : PromoAction.create);
    }
    if (mounted) setState(() => revision++);
  }

  Widget _createMenu() {
    final items = [
      if (widget.programs && widget.access.programs) ...[
        ('coupon', 'Cupón', Icons.local_offer_outlined),
        if (widget.superAdmin || widget.access.operator) ('gifts', 'Cupones de regalo', Icons.card_giftcard_outlined),
        ('loyalty', 'Fidelidad', Icons.loyalty_outlined),
        ('activation', 'Regla automática', Icons.auto_awesome_rounded),
        ('referral', 'Referidos', Icons.group_add_outlined),
        ('driver_challenge', 'Reto', Icons.flag_outlined),
      ],
      if (widget.championship && widget.access.championship) ('championship', 'Campeonato', Icons.emoji_events_outlined),
      if (widget.banners && widget.access.banners) ('banner', 'Banner', Icons.view_carousel_outlined),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Crear',
      onSelected: _create,
      itemBuilder: (_) => [
        for (final (key, label, icon) in items)
          PopupMenuItem(value: key, child: Row(children: [Icon(icon, size: 18), const SizedBox(width: 10), Text(label)])),
      ],
      child: const IgnorePointer(
        child: FilledButton(onPressed: _nothing, child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add_rounded, size: 18), SizedBox(width: 6), Text('Crear')])),
      ),
    );
  }

  static void _nothing() {}

  List<(String, AdminModuleTab)> _tabs() => [
        if (widget.programs || widget.banners || widget.championship)
          (
            'todas',
            AdminModuleTab('Todas', Icons.card_giftcard_rounded, (_) => AdminPromosList(
                  key: ValueKey('promos-$revision'),
                  zoneId: widget.zoneId,
                  programsChannel: widget.programsChannel,
                  bannersChannel: widget.bannersChannel,
                  championshipChannel: widget.championshipChannel,
                  programs: widget.programs,
                  banners: widget.banners,
                  championship: widget.championship,
                  gifts: widget.superAdmin || widget.access.operator,
                  canEditPrograms: widget.access.programs,
                  canEditBanners: widget.access.banners,
                  canEditChampionship: widget.access.championship,
                  canMoney: widget.access.money,
                  ownZoneOnly: widget.access.operator,
                  onAction: _act,
                  rpc: widget.rpc,
                )),
          ),
        if (widget.levels)
          (
            'niveles',
            AdminModuleTab('Niveles', Icons.military_tech_outlined, (_) => AdminDriverLevelsPage(
                  channel: widget.levelsChannel,
                  zoneId: widget.zoneId,
                  canEditSettings: widget.canEditLevels,
                  showSettings: widget.access.operator,
                  // Sus ajustes son de toda la app: el operador solo mira su ciudad.
                  onOpenPriority: widget.access.priority ? _priority : null,
                )),
          ),
        if (widget.championship)
          (
            'campeonato',
            AdminModuleTab('Campeonato', Icons.emoji_events_outlined, (_) => AdminDriverChampionshipPage(
                  key: ValueKey('championship-$revision'),
                  channel: widget.championshipChannel,
                  countryCode: widget.countryCode,
                  zoneId: widget.zoneId,
                  canEdit: widget.access.championship,
                  canMoney: widget.access.money,
                  canNotify: widget.canNotify,
                )),
          ),
        if (widget.banners && widget.access.home)
          (
            'inicio',
            AdminModuleTab('Inicio', Icons.home_outlined, (_) => AdminModulePage(children: [
                  AdminHomeSections(
                    channel: widget.bannersChannel,
                    zoneId: widget.zoneId,
                    merchants: const [],
                    readOnly: !widget.access.editHome,
                  ),
                ])),
          ),
        if (widget.programs && (widget.centralAdmin || widget.access.background))
          ('reglas', AdminModuleTab('Reglas', Icons.tune_rounded, (_) => _rules())),
      ];

  Future<void> _priority() => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: SizedBox(
            width: 900,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 10, 4),
                child: Row(children: [
                  const Expanded(child: Text('Prioridad por reputación', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  IconButton(tooltip: 'Cerrar', onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close_rounded)),
                ]),
              ),
              Expanded(
                child: AdminDriverPriorityPage(
                  channel: widget.levelsChannel,
                  configChannel: 'production',
                  countryCode: widget.countryCode,
                  zoneId: widget.zoneId,
                  canEdit: !widget.access.operator && widget.access.programs,
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _rules() => AdminModulePage(children: [
        if (widget.centralAdmin)
          AdminRulesPage(
            embedded: true,
            icon: Icons.tune_rounded,
            title: '',
            subtitle: '',
            channel: widget.programsChannel,
            zoneId: widget.zoneId,
            canEdit: widget.canEditRules,
            allowPreview: widget.allowPreview,
            groups: widget.couponRules,
          ),
        if (widget.access.background)
          AdminCard(children: [
            AdminRow(
              icon: Icons.card_giftcard_rounded,
              title: 'Fondo de «Tu próximo viaje es gratis»',
              subtitle: 'La imagen que ve el pasajero',
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final saved = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => AdminFreeTripBackgroundDialog(channel: widget.bannersChannel, zoneId: widget.zoneId),
                );
                if (saved == true) messenger.showSnackBar(const SnackBar(content: Text('Fondo guardado.')));
              },
              last: true,
            ),
          ]),
      ]);

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs();
    final selected = tabs.indexWhere((t) => t.$1 == tab);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminHeaderLine(summary: 'Cupones, premios, retos, campeonato y banners', actions: [_createMenu()]),
      Expanded(
        child: AdminModuleTabs(
          tabs: [for (final t in tabs) t.$2],
          selected: selected < 0 ? 0 : selected,
          onSelected: (i) => setState(() => tab = tabs[i].$1),
        ),
      ),
    ]);
  }
}

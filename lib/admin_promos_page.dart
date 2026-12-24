import 'package:flutter/material.dart';

import 'admin_benefits.dart';
import 'admin_driver_championship.dart';
import 'admin_driver_levels.dart';
import 'admin_driver_priority.dart';
import 'admin_free_trip_background.dart';
import 'admin_landing_banners.dart';
import 'admin_module_ui.dart';
import 'admin_money_common.dart' show MoneyRpc;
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
    this.canEdit = true,
    this.canNotify = false,
      this.canEditBanners = true,
    this.canEditLevels = false,
    this.canEditRules = false,
    this.centralAdmin = false,
    this.allowPreview = true,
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
  final bool canEdit, canEditBanners, canEditLevels, canEditRules, centralAdmin, allowPreview;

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

  Future<void> _open(String title, Widget child) async {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog.fullscreen(child: Scaffold(appBar: AppBar(title: Text(title)), body: child)),
    );
  }

  Future<void> _program(String type, PromoAction action, [String? id]) => _open(
        'Cupones y premios',
        AdminBenefitsPage(
          channel: widget.programsChannel,
          zoneId: widget.zoneId,
          countryCode: widget.countryCode,
          startType: type,
          startId: id,
          startAction: action,
          canEdit: widget.canEdit,
        ),
      );

  Future<void> _banner(PromoAction action, [String? id]) => _open(
        'Banners',
        AdminLandingBannersPage(
          channel: widget.bannersChannel,
          zoneId: widget.zoneId,
          canEdit: widget.canEditBanners,
          startAction: action,
          startId: id,
        ),
      );

  Widget _championshipPage() => AdminDriverChampionshipPage(
        channel: widget.championshipChannel,
        countryCode: widget.countryCode,
        zoneId: widget.zoneId,
        canEdit: widget.canEdit,
        canNotify: widget.canNotify,
      );

  Future<void> _act(Promo p, PromoAction action) => switch (p.type) {
        'banner' => _banner(action, p.id),
        'championship' => _open('Campeonato', _championshipPage()),
        _ => _program(p.type, action, p.id),
      };

  Future<void> _create(String what) async {
    if (what == 'banner') {
      await _banner(PromoAction.create);
    } else if (what == 'championship') {
      setState(() => tab = 'campeonato');
      return;
    } else {
      await _program(what, what == 'referral' || what == 'gifts' ? PromoAction.open : PromoAction.create);
    }
    if (mounted) setState(() => revision++);
  }

  Widget _createMenu() {
    final items = [
      if (widget.programs && widget.canEdit) ...[
        ('coupon', 'Cupón'),
        ('gifts', 'Cupones de regalo'),
        ('loyalty', 'Fidelidad'),
        ('activation', 'Regla automática'),
        ('referral', 'Referidos'),
        ('driver_challenge', 'Reto'),
      ],
      if (widget.championship && widget.canEdit) ('championship', 'Campeonato'),
      if (widget.banners && widget.canEditBanners) ('banner', 'Banner'),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Crear',
      onSelected: _create,
      itemBuilder: (_) => [for (final (key, label) in items) PopupMenuItem(value: key, child: Text(label))],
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
                  canEditPrograms: widget.canEdit,
                  canEditBanners: widget.canEditBanners,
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
                  onOpenPriority: () => _open(
                        'Prioridad por reputación',
                        AdminDriverPriorityPage(
                          channel: widget.levelsChannel,
                          configChannel: 'production',
                          countryCode: widget.countryCode,
                          zoneId: widget.zoneId,
                          canEdit: widget.canEdit,
                        ),
                      ),
                )),
          ),
        if (widget.championship) ('campeonato', AdminModuleTab('Campeonato', Icons.emoji_events_outlined, (_) => _championshipPage())),
        if (widget.programs) ('reglas', AdminModuleTab('Reglas', Icons.tune_rounded, (_) => _rules())),
      ];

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
        if (widget.canEditBanners)
          AdminCard(children: [
            AdminRow(
              icon: Icons.image_outlined,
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
    final side = MediaQuery.sizeOf(context).width < 700 ? 12.0 : 22.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(side, 12, side, 0),
        child: Row(children: [
          const Expanded(
            child: Text('Cupones, premios, retos, campeonato y banners',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
          ),
          const SizedBox(width: 10),
          _createMenu(),
        ]),
      ),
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

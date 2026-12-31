/// Qué puede hacer la cuenta en «Promociones». El principal (y el monitor, como hasta
/// ahora) usan [central]; el operador de zona, solo lo que le marcaron. El servidor vuelve
/// a comprobar todo.
class AdminPromoAccess {
  const AdminPromoAccess({
    this.operator = false,
    this.programs = true,
    this.championship = true,
    this.money = true,
    this.banners = true,
    this.background = true,
    this.home = false,
    this.editHome = false,
    this.adMoney = true,
    this.priority = true,
  });

  const AdminPromoAccess.central({required bool canEdit, required bool banners})
      : this(programs: canEdit, championship: canEdit, money: canEdit, banners: banners, background: banners, adMoney: banners);

  factory AdminPromoAccess.forOperator(bool Function(String permission) can) => AdminPromoAccess(
        operator: true,
        // Cupones, premios y regalos mueven dinero.
        programs: can('benefits.money'),
        championship: can('benefits.edit'),
        money: can('benefits.money'),
        banners: can('passenger_ads.edit') || can('marketplace.edit'),
        background: can('passenger_ads.edit'),
        // Con «Restaurantes y Súper», el inicio de la app ya se cambia allí.
        home: can('passenger_ads.view') && !can('marketplace.view'),
        editHome: can('passenger_ads.edit'),
        adMoney: can('passenger_ads.money'),
        // La lista trae nombres: pide además «Conductores».
        priority: can('driver_priority.view') && can('drivers.view'),
      );

  /// Operador de zona: solo su ciudad; lo de toda la app no sale.
  final bool operator;

  /// Crear y cambiar cupones y premios; campeonatos; premios y cierre; banners; fondo.
  final bool programs, championship, money, banners, background;

  /// Pestaña «Inicio» (las secciones del inicio de la app) y si se puede cambiar.
  final bool home, editHome;

  /// Monto y estado de pago de los anuncios.
  final bool adMoney;

  /// Ver la prioridad por reputación (el operador no cambia sus ajustes).
  final bool priority;
}

/// Módulo del que cuelgan «Niveles» (25) y «Campeonato» (29). El operador los abre con
/// «benefits»; las demás cuentas, con el de siempre.
String promoSectionModule(int section, Object? role, String module) => role == 'operator'
    ? module
    : switch (section) { 25 => 'driver_priority', 29 => 'fares', _ => module };

/// Qué puede hacer la cuenta en «Servicios y precios». El principal (y el monitor, como hasta
/// ahora) usan [full]; el operador de zona, solo lo que le marcaron. El servidor vuelve a
/// comprobar todo.
class AdminPricingAccess {
  const AdminPricingAccess({
    this.operator = false,
    this.editServices = true,
    this.editFares = true,
    this.editPay = true,
    this.seeDrivers = true,
  });

  factory AdminPricingAccess.forOperator(bool Function(String permission) can) => AdminPricingAccess(
        operator: true,
        editServices: can('services.edit'),
        editFares: can('fares.edit'),
        editPay: can('fares.edit') && can('fares.money'),
        seeDrivers: can('drivers.view'),
      );

  static const full = AdminPricingAccess();

  /// Operador de zona: solo su ciudad; el catálogo, lo general y los interruptores no salen.
  final bool operator;
  final bool editServices, editFares;

  /// Comisión, límite de deuda y pagos extra por barrio.
  final bool editPay;

  /// Las listas con nombres de conductores piden además «Conductores».
  final bool seeDrivers;
}

/// Lo mismo para «Ciudades».
class AdminCityAccess {
  const AdminCityAccess({
    this.operator = false,
    this.editCity = true,
    this.viewPartners = true,
    this.editPartners = true,
    this.partnerMoney = true,
  });

  factory AdminCityAccess.forOperator(bool Function(String permission) can) => AdminCityAccess(
        operator: true,
        editCity: can('zones.edit'),
        viewPartners: can('partners.view'),
        editPartners: can('partners.edit'),
        partnerMoney: can('partners.money'),
      );

  static const full = AdminCityAccess();

  /// Operador de zona: no crea ciudades ni países, ni cambia cobertura, pagos o accesos.
  final bool operator;

  /// Servicios de la portada y orden de la barra de su ciudad.
  final bool editCity;
  final bool viewPartners, editPartners;

  /// Comisión del aliado y sus cortes.
  final bool partnerMoney;
}

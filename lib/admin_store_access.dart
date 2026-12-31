/// Qué puede hacer la cuenta en «Restaurantes y Súper». El principal (y el monitor, como
/// hasta ahora) usan [full]; el operador de zona, solo lo que le marcaron. El servidor
/// vuelve a comprobar todo.
class AdminStoreAccess {
  const AdminStoreAccess({
    this.operator = false,
    this.edit = true,
    this.approve = true,
    this.orders = true,
    this.money = true,
    this.ads = true,
  });

  factory AdminStoreAccess.forOperator(bool Function(String permission) can) => AdminStoreAccess(
        operator: true,
        edit: can('marketplace.edit'),
        approve: can('marketplace.approve'),
        orders: can('marketplace.orders'),
        money: can('marketplace.money'),
        ads: can('passenger_ads.edit'),
      );

  static const full = AdminStoreAccess();

  /// Operador de zona: lo que es solo del principal no sale.
  final bool operator;
  final bool edit, approve, orders, money;

  /// «Banners e inicio de la app»: cambia todas las secciones del inicio de su ciudad.
  final bool ads;
}

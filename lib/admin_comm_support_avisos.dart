/// Nombres de las RPC de Soporte y Avisos, y sus textos comunes.
///
/// Las RPC viven en `20261124150000_support_tickets_and_announcements.sql`.
class AdminCommRpc {
  static const tickets = 'admin_support_tickets_v1';
  static const ticketMessages = 'admin_support_ticket_messages_v1';
  static const ticketReply = 'admin_support_ticket_reply_v1';
  static const ticketClose = 'admin_support_ticket_close_v1';
  static const ticketReopen = 'admin_support_ticket_reopen_v1';
  static const announcementSave = 'admin_announcement_save_v1';
  static const announcementList = 'admin_announcement_list_v1';
  static const announcementSetStatus = 'admin_announcement_set_status_v1';
  static const announcementDelete = 'admin_announcement_delete_v1';
  static const sendPush = 'admin_send_push_v1';

  static const announcementCategories = <String, String>{
    'aviso': 'Aviso',
    'evento': 'Evento',
    'importante': 'Importante',
    'novedad': 'Novedad',
  };

  static const audienceLabels = <String, String>{
    'drivers': 'Conductores',
    'passengers': 'Pasajeros',
    'all': 'Todos',
  };

  /// Texto corto de la push a partir del cuerpo del aviso.
  static String pushBodyFrom(String body) {
    final flat = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 140 ? flat : '${flat.substring(0, 137)}...';
  }

  static String pushTitleFrom(String title) =>
      title.length <= 90 ? title : title.substring(0, 90);
}

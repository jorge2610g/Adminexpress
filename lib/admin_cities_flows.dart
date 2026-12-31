part of 'admin_cities_page.dart';

/// Ventanas de «Ciudades»: editor, aliados y sectores de riesgo.
class _CityFlows {
  _CityFlows(this.context,
      {this.channel = 'production',
      this.servicesChannel = 'production',
      this.countryCode,
      this.current,
      this.access = AdminCityAccess.full});

  final AdminCityAccess access;

  final BuildContext context;
  final String channel;
  // Entorno elegido arriba en «Mostrar datos»: el editor configura los
  // servicios y la portada de pasajeros de ese entorno.
  final String servicesChannel;
  final String? countryCode;
  bool saved = false;

  /// Sigue siendo la misma ciudad y el mismo entorno con los que se abrió.
  final bool Function()? current;

  bool get mounted => context.mounted && (current?.call() ?? true);

  AdminEnvironmentStore get _environment => AdminEnvironmentStore(channel);

  /// Países que se pueden elegir. Al editar una ciudad manda el país de esa
  /// ciudad: con otra elegida arriba, guardar le cambiaba el país.
  Future<List<Map<String, dynamic>>> _loadCountries([Object? cityCountry]) async {
    final own = cityCountry?.toString().trim() ?? '';
    final countryCode = own.isEmpty ? this.countryCode : own;
    if (countryCode == null || countryCode.isEmpty) return const [];
    if (_environment.isPreview) {
      return (await _environment.previewList('service_countries'))
          .where(
            (row) => row['country_code']?.toString().trim().toUpperCase() == countryCode.trim().toUpperCase(),
          )
          .toList();
    }
    // This form needs the full country name and its real currency.
    // admin_country_list_scoped returns only country_code/country and led
    // to misleading labels like "País · BO" and missing currency defaults.
    // Still filter to the currently authorized country scope.
    return _list(await supabase.rpc('admin_country_list'))
        .where(
          (row) => row['country_code']?.toString().trim().toUpperCase() == countryCode.trim().toUpperCase(),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> _loadPartners(String zoneId) async {
    if (_environment.isPreview) {
      return (await _environment.previewList('partners')).where((row) => row['zone_id']?.toString() == zoneId).toList();
    }
    final value = await supabase.rpc(
      'admin_partner_list',
      params: {'p_zone_id': zoneId},
    );
    return _list(value);
  }

  Future<bool> _editPartner(
    Map<String, dynamic> zone, [
    Map<String, dynamic>? row,
  ]) async {
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final code = TextEditingController(text: row?['partner_code']?.toString() ?? '');
    final commission = TextEditingController(
      text: row?['commission_percent']?.toString() ?? '0',
    );
    final contactName = TextEditingController(text: row?['contact_name']?.toString() ?? '');
    final contactPhone = TextEditingController(text: row?['contact_phone']?.toString() ?? '');
    final contactEmail = TextEditingController(text: row?['contact_email']?.toString() ?? '');
    final notes = TextEditingController(text: row?['notes']?.toString() ?? '');
    final logoUrl = TextEditingController(text: row?['logo_url']?.toString() ?? '');
    final brandColor = TextEditingController(text: row?['brand_color']?.toString() ?? '#ED6B1F');
    XFile? pickedLogo;
    var type = row?['organization_type']?.toString() ?? 'syndicate';
    var status = row?['status']?.toString() ?? 'active';

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(
            row == null ? 'Nuevo sindicato · ${zone['name'] ?? 'Zona'}' : 'Editar aliado · ${zone['name'] ?? 'Zona'}',
          )),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((_environment.isPreview && row != null))
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'El nombre y la descripción del servicio son los mismos en Prueba y Producción.',
                        style: TextStyle(fontSize: 11, color: _muted),
                      ),
                    ),
                  TextField(
                    controller: name,
                    enabled: !(_environment.isPreview && row != null),
                    decoration: const InputDecoration(
                      labelText: 'Nombre del sindicato o aliado',
                    ),
                  ),
                  if (type == 'syndicate') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: brandColor,
                      decoration: const InputDecoration(
                        labelText: 'Color del sindicato',
                        hintText: '#ED6B1F',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: logoUrl,
                      decoration: const InputDecoration(
                        labelText: 'URL del logo',
                        helperText: 'Puedes pegar un enlace o elegir una imagen al guardar.',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final image = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 85,
                          );
                          if (image != null) setLocal(() => pickedLogo = image);
                        },
                        icon: const Icon(Icons.upload_rounded),
                        label: Text(pickedLogo?.name ?? 'Elegir logo'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: code,
                    decoration: const InputDecoration(
                      labelText: 'Código interno',
                      hintText: 'Se genera automáticamente si queda vacío',
                    ),
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Tipo de organización'),
                    items: const [
                      DropdownMenuItem(
                        value: 'syndicate',
                        child: Text('Sindicato'),
                      ),
                      DropdownMenuItem(
                        value: 'allied_company',
                        child: Text('Empresa aliada'),
                      ),
                      DropdownMenuItem(
                        value: 'cooperative',
                        child: Text('Cooperativa'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setLocal(() => type = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Estado'),
                    items: const [
                      DropdownMenuItem(value: 'active', child: Text('Activo')),
                      DropdownMenuItem(
                        value: 'suspended',
                        child: Text('Suspendido'),
                      ),
                      DropdownMenuItem(
                        value: 'inactive',
                        child: Text('Inactivo'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setLocal(() => status = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commission,
                    enabled: access.partnerMoney,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Comisión para el aliado (%)',
                      helperText: 'Se calcula solo sobre pagos de sus conductores.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactName,
                    decoration: const InputDecoration(labelText: 'Responsable / presidente'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactPhone,
                    decoration: const InputDecoration(labelText: 'Teléfono'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contactEmail,
                    decoration: const InputDecoration(labelText: 'Correo'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notas'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    var saved = false;
    if (save == true && mounted) {
      try {
        if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(brandColor.text.trim())) {
          throw const FormatException('El color debe tener formato #RRGGBB.');
        }
        if (_environment.isPreview) {
          final key = row == null ? _environment.createRecordKey('partner') : AdminEnvironmentStore.recordKey(row);
          await _environment.previewUpsert(
            'partners',
            key,
            <String, dynamic>{
              ...?row,
              'id': row?['id'] ?? key,
              'zone_id': zone['id'],
              'partner_code': code.text.trim().isEmpty ? key : code.text.trim(),
              'name': name.text.trim(),
              'organization_type': type,
              'status': status,
              'commission_percent': double.tryParse(commission.text.trim()) ?? 0,
              'contact_name': contactName.text.trim(),
              'contact_phone': contactPhone.text.trim(),
              'contact_email': contactEmail.text.trim(),
              'notes': notes.text.trim(),
              'logo_url': logoUrl.text.trim(),
              'brand_color': brandColor.text.trim().toUpperCase(),
            },
          );
        } else {
          final colorValue = brandColor.text.trim();
          if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(colorValue)) {
            throw const FormatException('El color debe tener formato #RRGGBB.');
          }
          final savedId = await supabase.rpc(
            'admin_upsert_partner',
            params: {
              'p_id': row?['id'],
              'p_zone_id': zone['id'],
              'p_partner_code': code.text.trim(),
              'p_name': name.text.trim(),
              'p_organization_type': type,
              'p_status': status,
              'p_commission_percent': double.tryParse(commission.text.trim()) ?? 0,
              'p_contact_name': contactName.text.trim(),
              'p_contact_phone': contactPhone.text.trim(),
              'p_contact_email': contactEmail.text.trim(),
              'p_notes': notes.text.trim(),
            },
          );
          final partnerId = row?['id'] ?? savedId;
          var resolvedLogoUrl = logoUrl.text.trim();
          if (pickedLogo != null) {
            final path = '$partnerId/logo-${DateTime.now().millisecondsSinceEpoch}.jpg';
            await supabase.storage.from('partner-logos').uploadBinary(
                  path,
                  await pickedLogo!.readAsBytes(),
                );
            resolvedLogoUrl = supabase.storage.from('partner-logos').getPublicUrl(path);
          }
          await supabase.rpc('partner_save_branding', params: {
            'p_partner_id': partnerId,
            'p_name': name.text.trim(),
            'p_logo_url': resolvedLogoUrl,
            'p_brand_color': colorValue.toUpperCase(),
          });
        }
        saved = true;
      } catch (e) {
        if (context.mounted) _snack(context, e);
      }
    }

    name.dispose();
    code.dispose();
    commission.dispose();
    contactName.dispose();
    contactPhone.dispose();
    contactEmail.dispose();
    notes.dispose();
    logoUrl.dispose();
    brandColor.dispose();
    return saved;
  }

  Future<List<Map<String, dynamic>>> _loadPartnerMembers(
    String partnerId,
  ) async {
    if (_environment.isPreview) {
      return (await _environment.previewList('partner_members'))
          .where((row) => row['partner_id']?.toString() == partnerId)
          .toList();
    }
    final value = await supabase.rpc(
      'admin_partner_member_list',
      params: {'p_partner_id': partnerId},
    );
    return _list(value);
  }

  Future<void> _managePartnerAccess(
    Map<String, dynamic> partner,
  ) async {
    var localRevision = 0;

    Future<void> addAccess(
      BuildContext dialogContext,
      void Function(VoidCallback) setLocal,
    ) async {
      final email = TextEditingController();
      var role = 'manager';
      final save = await showDialog<bool>(
        context: dialogContext,
        builder: (accessContext) => StatefulBuilder(
          builder: (context, setAccess) => AlertDialog(
            titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Asignar acceso al panel')),
            content: SizedBox(
              width: 500,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'La persona debe tener una cuenta Express registrada. '
                    'Usará el mismo correo y contraseña, pero verá solo el '
                    'panel de esta organización.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo de la cuenta Express',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AdminDropdownField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Rol'),
                    items: const [
                      DropdownMenuItem(
                        value: 'owner',
                        child: Text('Propietario / presidente'),
                      ),
                      DropdownMenuItem(
                        value: 'manager',
                        child: Text('Administrador'),
                      ),
                      DropdownMenuItem(
                        value: 'operator',
                        child: Text('Operador'),
                      ),
                      DropdownMenuItem(
                        value: 'treasurer',
                        child: Text('Tesorería'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setAccess(() => role = value);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(accessContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(accessContext, true),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Asignar'),
              ),
            ],
          ),
        ),
      );

      if (save == true && mounted && email.text.trim().isNotEmpty) {
        try {
          if (_environment.isPreview) {
            final key = _environment.createRecordKey('partner-member');
            await _environment.previewUpsert(
              'partner_members',
              key,
              <String, dynamic>{
                'id': key,
                'partner_id': partner['id'],
                'email': email.text.trim(),
                'full_name': email.text.trim(),
                'role': role,
                'active': true,
              },
            );
          } else {
            await supabase.rpc(
              'admin_assign_partner_member_by_email',
              params: {
                'p_partner_id': partner['id'],
                'p_email': email.text.trim(),
                'p_role': role,
                'p_active': true,
              },
            );
          }
          setLocal(() => localRevision++);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Acceso asignado. Ya puede iniciar sesión en Adminexpress.',
                ),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) _snack(context, e);
        }
      }
      email.dispose();
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Row(
            children: [
              const Icon(Icons.admin_panel_settings_outlined, color: _blue),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Accesos · ' + (partner['name'] ?? 'Organización').toString(),
                ),
              ),
              FilledButton.icon(
                onPressed: () => addAccess(dialogContext, setLocal),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Asignar acceso'),
              ),
            ],
          )),
          content: SizedBox(
            width: 760,
            height: 430,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              key: ValueKey(localRevision),
              future: _loadPartnerMembers(partner['id'].toString()),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const _Loading(title: 'Cargando accesos');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final rows = snapshot.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) {
                  return const _Empty(
                    text: 'Esta organización todavía no tiene usuarios con acceso al panel.',
                  );
                }

                return ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final active = row['active'] == true;
                    final roleLabel = switch (row['role']?.toString()) {
                      'owner' => 'Propietario / presidente',
                      'manager' => 'Administrador',
                      'operator' => 'Operador',
                      'treasurer' => 'Tesorería',
                      _ => row['role']?.toString() ?? 'Usuario',
                    };
                    return Card(
                      elevation: 0,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFEAF2FF),
                          child: Icon(
                            active ? Icons.verified_user_outlined : Icons.person_off_outlined,
                            color: _blue,
                          ),
                        ),
                        title: Text(
                          (row['full_name']?.toString().trim().isNotEmpty == true ? row['full_name'] : row['email'])
                              .toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          (row['email'] ?? '—').toString() + ' · ' + roleLabel,
                        ),
                        trailing: AdminSwitch(
                          value: active,
                          onChanged: (value) async {
                            try {
                              if (_environment.isPreview) {
                                await _environment.previewUpsert(
                                  'partner_members',
                                  AdminEnvironmentStore.recordKey(row),
                                  <String, dynamic>{
                                    ...row,
                                    'active': value,
                                  },
                                );
                              } else {
                                await supabase.rpc(
                                  'admin_set_partner_member_active',
                                  params: {
                                    'p_partner_id': partner['id'],
                                    'p_user_id': row['user_id'],
                                    'p_active': value,
                                  },
                                );
                              }
                              setLocal(() => localRevision++);
                            } catch (e) {
                              if (context.mounted) _snack(context, e);
                            }
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPartnerDashboard(Map<String, dynamic> partner) async {
    var localRevision = 0;
    final now = DateTime.now();
    var range = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day),
    );

    Future<Map<String, dynamic>> load() async {
      final endExclusive = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
      ).add(const Duration(days: 1));
      if (_environment.isPreview) {
        final partnerId = partner['id']?.toString();
        final payments = (await _environment.previewList('partner_payments'))
            .where((row) => row['partner_id']?.toString() == partnerId && row['status']?.toString() == 'approved')
            .toList();
        final settlements = (await _environment.previewList('partner_settlements'))
            .where((row) => row['partner_id']?.toString() == partnerId)
            .toList();
        num sum(String key, Iterable<Map<String, dynamic>> rows) => rows.fold<num>(
              0,
              (total, row) => total + ((row[key] as num?) ?? 0),
            );
        final paid = settlements.where((row) => row['status'] == 'paid');
        final pending = settlements.where((row) => row['status'] != 'paid');
        return <String, dynamic>{
          'partner': partner,
          'metrics': <String, dynamic>{
            'drivers_total': 0,
            'drivers_online': 0,
            'payments_count': payments.length,
            'gross_amount': sum('amount', payments),
            'commission_generated': sum('partner_commission_amount', payments),
            'commission_pending': sum('commission_amount', pending),
            'commission_paid': sum('commission_amount', paid),
          },
          'payments': payments,
          'settlements': settlements,
        };
      }
      final value = await supabase.rpc(
        'admin_partner_dashboard',
        params: {
          'p_partner_id': partner['id'],
          'p_from': range.start.toUtc().toIso8601String(),
          'p_to': endExclusive.toUtc().toIso8601String(),
        },
      );
      return _map(value);
    }

    Future<void> createSettlement(StateSetter setLocal) async {
      try {
        final endExclusive = DateTime(
          range.end.year,
          range.end.month,
          range.end.day,
          23,
          59,
          59,
        );
        if (_environment.isPreview) {
          final key = _environment.createRecordKey('settlement');
          await _environment.previewUpsert(
            'partner_settlements',
            key,
            <String, dynamic>{
              'id': key,
              'partner_id': partner['id'],
              'period_start': range.start.toUtc().toIso8601String(),
              'period_end': endExclusive.toUtc().toIso8601String(),
              'gross_amount': 0,
              'commission_amount': 0,
              'status': 'pending',
              'notes': 'Liquidación creada desde Adminexpress (Prueba)',
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
          );
        } else {
          await supabase.rpc(
            'admin_create_partner_settlement',
            params: {
              'p_partner_id': partner['id'],
              'p_period_start': range.start.toUtc().toIso8601String(),
              'p_period_end': endExclusive.toUtc().toIso8601String(),
              'p_notes': 'Liquidación creada desde Adminexpress',
            },
          );
        }
        setLocal(() => localRevision++);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Liquidación creada.')),
          );
        }
      } catch (e) {
        if (context.mounted) _snack(context, e);
      }
    }

    Future<void> markPaid(
      Map<String, dynamic> settlement,
      StateSetter setLocal,
    ) async {
      final reference = TextEditingController();
      final notes = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: const AdminDialogHeader(child: Text('Marcar liquidación como pagada')),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reference,
                  decoration: const InputDecoration(
                    labelText: 'Referencia / comprobante',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nota opcional',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirmar pago'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) {
        reference.dispose();
        notes.dispose();
        return;
      }
      try {
        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'partner_settlements',
            AdminEnvironmentStore.recordKey(settlement),
            <String, dynamic>{
              ...settlement,
              'status': 'paid',
              'reference': reference.text.trim(),
              'notes': notes.text.trim(),
              'paid_at': DateTime.now().toUtc().toIso8601String(),
            },
          );
        } else {
          await supabase.rpc(
            'admin_mark_partner_settlement_paid',
            params: {
              'p_settlement_id': settlement['id'],
              'p_reference': reference.text.trim(),
              'p_notes': notes.text.trim(),
            },
          );
        }
        setLocal(() => localRevision++);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Liquidación marcada como pagada.')),
          );
        }
      } catch (e) {
        if (context.mounted) _snack(context, e);
      } finally {
        reference.dispose();
        notes.dispose();
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Row(
            children: [
              const Icon(Icons.dashboard_customize_outlined, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Dashboard · ' + (partner['name'] ?? 'Aliado').toString(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(now.year - 3),
                    lastDate: DateTime(now.year + 1, 12, 31),
                    initialDateRange: range,
                  );
                  if (picked != null) {
                    setLocal(() {
                      range = picked;
                      localRevision++;
                    });
                  }
                },
                icon: const Icon(Icons.date_range_outlined, size: 17),
                label: const Text('Período'),
              ),
              const SizedBox(width: 8),
              if (access.partnerMoney) FilledButton.icon(
                onPressed: () => createSettlement(setLocal),
                icon: const Icon(Icons.receipt_long_outlined, size: 17),
                label: const Text('Crear liquidación'),
              ),
            ],
          )),
          content: SizedBox(
            width: 1020,
            height: 650,
            child: FutureBuilder<Map<String, dynamic>>(
              key: ValueKey(localRevision),
              future: load(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const _Loading(title: 'Cargando dashboard del aliado');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final info = _map(data['partner']);
                final metrics = _map(data['metrics']);
                final payments = _list(data['payments']);
                final settlements = _list(data['settlements']);
                final currency = (info['currency_code'] ?? '').toString();

                Widget metric(String label, Object? value) {
                  return Container(
                    width: 180,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      border: Border.all(color: const Color(0xFFE7ECF3)),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value?.toString() ?? '0',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          label,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView(
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        metric('Conductores', metrics['drivers_total']),
                        metric('Conductores online', metrics['drivers_online']),
                        metric('Pagos aprobados', metrics['payments_count']),
                        metric(
                          'Facturación ' + currency,
                          metrics['gross_amount'],
                        ),
                        metric(
                          'Comisión generada ' + currency,
                          metrics['commission_generated'],
                        ),
                        metric(
                          'Comisión pendiente ' + currency,
                          metrics['commission_pending'],
                        ),
                        metric(
                          'Comisión liquidada ' + currency,
                          metrics['commission_paid'],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Liquidaciones',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (settlements.isEmpty)
                      const _Empty(text: 'Todavía no hay liquidaciones.')
                    else
                      for (final settlement in settlements)
                        Card(
                          elevation: 0,
                          child: ListTile(
                            leading: const Icon(
                              Icons.account_balance_outlined,
                              color: _blue,
                            ),
                            title: Text(
                              currency + ' ' + (settlement['commission_amount'] ?? 0).toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              'Bruto: ' +
                                  currency +
                                  ' ' +
                                  (settlement['gross_amount'] ?? 0).toString() +
                                  ' · ' +
                                  _formatDate(settlement['created_at']),
                            ),
                            trailing: settlement['status'] == 'paid'
                                ? _MiniStatus(
                                    text: 'Pagada',
                                    positive: true,
                                  )
                                : !access.partnerMoney
                                    ? _MiniStatus(text: 'Pendiente', positive: false)
                                    : FilledButton(
                                    onPressed: () => markPaid(settlement, setLocal),
                                    child: const Text('Marcar pagada'),
                                  ),
                          ),
                        ),
                    const SizedBox(height: 18),
                    const Text(
                      'Pagos de conductores',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (payments.isEmpty)
                      const _Empty(text: 'No hay pagos en este período.')
                    else
                      for (final payment in payments.take(30))
                        ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.receipt_long_rounded,
                            color: _blue,
                          ),
                          title: Text(
                            (payment['driver_name'] ?? 'Conductor').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            (payment['provider'] ?? '—').toString() +
                                ' · ' +
                                _formatDate(
                                  payment['paid_at'] ?? payment['created_at'],
                                ),
                          ),
                          trailing: Text(
                            (payment['currency_code'] ?? currency).toString() +
                                ' ' +
                                (payment['amount'] ?? 0).toString() +
                                '\nComisión ' +
                                (payment['partner_commission_amount'] ?? 0).toString(),
                            textAlign: TextAlign.right,
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> showPartners(Map<String, dynamic> zone) async {
    var localRevision = 0;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Row(
            children: [
              const Icon(Icons.groups_2_outlined, color: _blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Aliados y sindicatos · ${zone['name'] ?? 'Zona'}',
                ),
              ),
              if (access.editPartners) FilledButton.icon(
                onPressed: () async {
                  final saved = await _editPartner(zone);
                  if (saved) setLocal(() => localRevision++);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo'),
              ),
            ],
          )),
          content: SizedBox(
            width: 920,
            height: 560,
            child: FutureBuilder<List<Map<String, dynamic>>>(
              key: ValueKey(localRevision),
              future: _loadPartners(zone['id'].toString()),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const _Loading(title: 'Cargando aliados');
                }
                if (snapshot.hasError) {
                  return _Error(
                    error: snapshot.error,
                    onRetry: () => setLocal(() => localRevision++),
                  );
                }
                final rows = snapshot.data ?? const <Map<String, dynamic>>[];
                if (rows.isEmpty) {
                  return const _Empty(
                    text: 'Esta zona todavía no tiene sindicatos o empresas aliadas.',
                  );
                }
                return ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    final active = row['status']?.toString() == 'active';
                    final generated = row['commission_generated']?.toString() ?? '0';
                    final paid = row['commission_paid']?.toString() ?? '0';
                    final payments = row['payments_approved']?.toString() ?? '0';
                    return Card(
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: _partnerBrandColorValue(row['brand_color']),
                              backgroundImage: (row['logo_url']?.toString().isNotEmpty ?? false)
                                  ? NetworkImage(row['logo_url'].toString())
                                  : null,
                              child: (row['logo_url']?.toString().isNotEmpty ?? false)
                                  ? null
                                  : Icon(
                                      row['organization_type'] == 'syndicate'
                                          ? Icons.groups_2_rounded
                                          : Icons.business_outlined,
                                      color: _blue,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    row['name']?.toString() ?? 'Aliado',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Comisión: ${row['commission_percent'] ?? 0}% · '
                                    'Conductores activos: ${row['drivers_active'] ?? 0}',
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Pagos de conductores: $payments · '
                                    'Comisión generada: $generated · '
                                    'Liquidada: $paid',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _MiniStatus(
                              text: active ? 'Activo' : 'No activo',
                              positive: active,
                            ),
                            const SizedBox(width: 4),
                            // El panel del aliado y sus usuarios son accesos: solo el principal.
                            if (!access.operator) IconButton(
                              tooltip: _environment.isPreview
                                  ? 'El panel real está separado de Preview'
                                  : 'Abrir panel del sindicato',
                              onPressed: _environment.isPreview
                                  ? null
                                  : () => showDialog<void>(
                                        context: context,
                                        builder: (panelContext) => Dialog.fullscreen(
                                          child: PartnerExpressPanel(
                                            initialPartnerId: row['id']?.toString(),
                                            onExit: () => Navigator.pop(panelContext),
                                          ),
                                        ),
                                      ),
                              icon: const Icon(Icons.open_in_full_rounded, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Panel financiero',
                              onPressed: () => _showPartnerDashboard(row),
                              icon: const Icon(
                                Icons.dashboard_customize_outlined,
                                size: 19,
                              ),
                            ),
                            if (!access.operator) IconButton(
                              tooltip: 'Usuarios del panel',
                              onPressed: () => _managePartnerAccess(row),
                              icon: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 19,
                              ),
                            ),
                            if (access.editPartners) IconButton(
                              tooltip: 'Editar aliado',
                              onPressed: () async {
                                final saved = await _editPartner(zone, row);
                                if (saved) {
                                  setLocal(() => localRevision++);
                                }
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> edit([Map<String, dynamic>? row]) async {
    var countries = await _loadCountries(row?['country_code']);
    if (!mounted) return;
    if (countries.isEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdminCountryCoveragePage(channel: channel),
        ),
      );
      if (!mounted) return;
      countries = await _loadCountries(row?['country_code']);
      if (!mounted) return;
      if (countries.isEmpty) {
        _snack(context, 'Primero crea un país antes de crear una ciudad.');
        return;
      }
    }

    // Read the actual persisted mode and polygon before editing other fields.
    var coverageMode = row?['coverage_mode'] == 'polygon' ? 'polygon' : 'radius';
    var polygonPoints = <LatLng>[];
    if (_environment.isPreview && row?['polygon'] is List) {
      final rawPoints = row!['polygon'] as List;
      polygonPoints = rawPoints
          .whereType<Map>()
          .map((point) {
            final y = double.tryParse(point['lat']?.toString() ?? '');
            final x = double.tryParse(point['lng']?.toString() ?? '');
            return y == null || x == null ? null : LatLng(y, x);
          })
          .whereType<LatLng>()
          .toList();
    }
    if (row?['id'] != null && !_environment.isPreview) {
      try {
        final raw = await supabase.rpc('admin_zone_coverage_get', params: {
          'p_zone_id': row!['id'],
          'p_channel': channel,
        });
        if (!mounted) return;
        if (raw is Map) {
          final data = Map<String, dynamic>.from(raw);
          coverageMode = data['coverage_mode'] == 'polygon' ? 'polygon' : 'radius';
          final rawPoints = data['polygon'];
          if (rawPoints is List) {
            polygonPoints = rawPoints
                .whereType<Map>()
                .map((point) {
                  final y = double.tryParse(point['lat']?.toString() ?? '');
                  final x = double.tryParse(point['lng']?.toString() ?? '');
                  return y == null || x == null ? null : LatLng(y, x);
                })
                .whereType<LatLng>()
                .toList();
          }
        }
      } catch (error) {
        if (mounted) _snack(context, 'No se pudo cargar la cobertura: ${friendlyError(error)}');
        return;
      }
    }

    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final city = TextEditingController(text: row?['city']?.toString() ?? '');
    final regionDepartment = TextEditingController(
      text: row?['region_department']?.toString() ?? '',
    );
    final zoneKey = TextEditingController(text: row?['zone_key']?.toString() ?? '');
    final currency = TextEditingController(
      text: row?['currency_code']?.toString() ?? '',
    );
    final lat = TextEditingController(
      text: row?['center_latitude']?.toString() ?? '',
    );
    final lng = TextEditingController(
      text: row?['center_longitude']?.toString() ?? '',
    );
    final radius = TextEditingController(
      text: row?['radius_km']?.toString() ?? '25',
    );
    final landingTitle = TextEditingController(
      text: row?['passenger_landing_title']?.toString() ?? '¿Qué necesitas hoy?',
    );
    final landingSubtitle = TextEditingController(
      text: row?['passenger_landing_subtitle']?.toString() ?? 'Elige un servicio de Express',
    );
    // One source of truth: the checked modules and their actual passenger
    // availability. The old landing mode/order/default controls are retired.
    // La portada de pasajeros se guarda por entorno: Prueba tiene su propia lista.
    List<String> landingOrderFor(String channel) {
      final raw = channel == 'preview'
          ? (row?['passenger_landing_order_preview'] ?? row?['passenger_landing_order'])
          : row?['passenger_landing_order'];
      return raw is List ? raw.map((item) => item.toString()).toList() : <String>['ride', 'delivery', 'market'];
    }

    final currentZoneId = row?['id']?.toString() ?? '';
    var zoneServiceRows = <Map<String, dynamic>>[];
    var marketSettings = <String, dynamic>{};
    var marketHasVisibleMerchants = false;
    // Canal del entorno y, con la RPC por zona, también el de la zona.
    var marketChannelEnabled = false;
    var zoneMarketRpc = false;
    // Estado de Restaurante y Supermercado en esta zona, del entorno elegido.
    var marketModulesAvailable = false;
    var marketModuleStates = <String, String>{
      'restaurants': 'active',
      'markets': 'active',
    };
    // Lo que hay en la base y lo que se mostró al abrir.
    var marketModuleStored = <String, String>{...marketModuleStates};
    var marketModuleShown = <String, String>{...marketModuleStates};
    // Orden de los botones de servicio de la barra inferior del pasajero.
    var barOrderAvailable = false;
    var barOrder = <String>[...serviceBarDefaultOrder];
    var barOrderSaving = false;
    // Los servicios de la zona se configuran por entorno (Prueba / Producción):
    // la misma zona, con filas independientes en cada uno.
    var servicesChannel = this.servicesChannel == 'preview' ? 'preview' : 'production';
    try {
      final productionAllowed = await supabase.rpc(
        'admin_environment_allowed',
        params: {'p_channel': 'production'},
      );
      if (productionAllowed != true) servicesChannel = 'preview';
    } catch (_) {}

    Future<void> loadServices(String channel) async {
      if (currentZoneId.isEmpty) return;
      // Se carga todo en variables locales y se asigna al final: si algo falla
      // a medias, el editor conserva intactos los datos del entorno anterior.
      final nextRows = _list(await supabase.rpc(
        'admin_zone_service_list_env_v1',
        params: {'p_zone_id': currentZoneId, 'p_channel': channel},
      ));
      // El operador sin «Restaurantes y Súper» no puede leer esto: basta con la apertura por zona.
      dynamic marketData;
      try {
        marketData = await supabase.rpc(
          'admin_marketplace_state_scoped',
          params: {
            'p_country_code': row?['country_code']?.toString() ?? '',
            'p_zone_id': currentZoneId,
          },
        );
      } catch (_) {
        if (!access.operator) rethrow;
      }
      var nextSettings = <String, dynamic>{};
      if (marketData is Map && marketData['settings'] is Map) {
        nextSettings = Map<String, dynamic>.from(marketData['settings'] as Map);
      }
      // Cada entorno tiene su canal y su propia visibilidad del comercio.
      // El canal global no basta: la zona también tiene que estar encendida.
      ({bool channelEnabled, bool hasVisibleMerchants})? zoneReadiness;
      try {
        zoneReadiness = zoneMarketOpenReadiness(await supabase.rpc(
          'admin_zone_market_open_v1',
          params: {'p_zone_id': currentZoneId, 'p_channel': channel},
        ));
      } catch (_) {
        // La función aún no existe en la base: se mira solo el canal.
      }
      final readiness = zoneReadiness ?? zoneMarketReadiness(marketData, channel);
      final nextChannelEnabled = readiness?.channelEnabled ?? false;
      final nextHasMerchants = readiness?.hasVisibleMerchants ?? false;
      try {
        final raw = await supabase
            .rpc('admin_zone_market_modules_v1', params: {'p_zone_id': currentZoneId, 'p_channel': channel});
        final next = <String, String>{
          'restaurants': 'active',
          'markets': 'active',
        };
        if (raw is List) {
          for (final item in raw.whereType<Map>()) {
            final key = item['module_key']?.toString();
            final state = item['state']?.toString();
            if (key != null &&
                next.containsKey(key) &&
                (state == 'active' || state == 'coming_soon' || state == 'hidden')) {
              next[key] = state!;
            }
          }
        }
        marketModuleStored = next;
        marketModulesAvailable = true;
      } catch (_) {
        // La función aún no existe en la base: el bloque queda deshabilitado.
        marketModulesAvailable = false;
      }
      try {
        final rawOrder = await supabase
            .rpc('admin_zone_service_bar_order_v1', params: {'p_zone_id': currentZoneId, 'p_channel': channel});
        barOrder = normalizeServiceBarOrder(rawOrder);
        barOrderAvailable = true;
      } catch (_) {
        barOrderAvailable = false;
      }
      zoneServiceRows = nextRows;
      marketSettings = nextSettings;
      marketHasVisibleMerchants = nextHasMerchants;
      marketChannelEnabled = nextChannelEnabled;
      zoneMarketRpc = zoneReadiness != null;
      marketModuleStates = zoneMarketShownStates(
        stored: marketModuleStored,
        orderHasMarket: landingOrderFor(channel).contains('market'),
        channelEnabled: nextChannelEnabled,
      );
      marketModuleShown = <String, String>{...marketModuleStates};
    }

    if (currentZoneId.isNotEmpty) {
      try {
        await loadServices(servicesChannel);
      } catch (error) {
        if (mounted) {
          _snack(context, 'No fue posible consultar los servicios: ${friendlyError(error)}');
        }
        return;
      }
    }
    // Estado de cada servicio de la barra en esta zona; null si no se conoce.
    String? barServiceState(String key) {
      if (key == 'restaurants' || key == 'markets') {
        if (!marketModulesAvailable) return null;
        switch (marketModuleStates[key]) {
          case 'active':
            return 'Activo';
          case 'coming_soon':
            return 'Muy pronto';
          default:
            return 'Oculto';
        }
      }
      final keys = key == 'ride' ? zonePassengerRideServiceKeys : zonePassengerParcelServiceKeys;
      final on = landingOrderFor(servicesChannel).contains(key) &&
          zoneServiceRows.any(
              (service) => keys.contains(service['service_key']?.toString()) && zonePassengerServiceActive(service));
      return on ? 'Activo' : 'Apagado';
    }

    List<String> barVisibleKeys() => serviceBarVisibleKeys(barOrder, {
          for (final key in serviceBarDefaultOrder)
            // Sin locales visibles la app no muestra Restaurante ni Súper.
            if (barServiceState(key) == 'Activo' &&
                (marketHasVisibleMerchants || (key != 'restaurants' && key != 'markets')))
              key,
        });
    var showRides = row == null;
    var showParcels = false;
    var savedMarket = false;
    // Sin la función de selectores en la base, Market se conserva como está.
    // El operador no cambia Restaurante ni Súper: su lugar en la portada queda como está.
    bool showMarket() => access.operator
        ? row != null && landingOrderFor(servicesChannel).contains('market')
        : marketModulesAvailable
            ? zoneMarketOpen(marketModuleStates)
            : savedMarket;
    List<String> startHintModules() => [
          if (showRides) 'ride',
          if (showParcels) 'delivery',
          if (!marketModulesAvailable && savedMarket) 'market',
          if (marketModulesAvailable)
            for (final e in marketModuleStates.entries)
              if (e.value == 'active') e.key,
        ];
    void recomputeShowFlags() {
      final landingOrder = landingOrderFor(servicesChannel);
      final effectiveRides = zoneServiceRows.any((service) =>
          zonePassengerRideServiceKeys.contains(
            service['service_key']?.toString(),
          ) &&
          zonePassengerServiceActive(service));
      final effectiveParcel =
          zoneServiceRows.any((service) => service['service_key'] == 'parcel' && zonePassengerServiceActive(service));
      final effectiveDelivery =
          zoneServiceRows.any((service) => service['service_key'] == 'delivery' && zonePassengerServiceActive(service));
      // Lo guardado en la zona es una lista de visibilidad, no prueba de que el
      // servicio opere: nunca mostrar una casilla marcada por herencia.
      showRides = row == null || (landingOrder.contains('ride') && effectiveRides);
      showParcels = row != null && landingOrder.contains('delivery') && (effectiveParcel || effectiveDelivery);
      savedMarket = row != null && landingOrder.contains('market') && marketChannelEnabled && marketHasVisibleMerchants;
    }

    recomputeShowFlags();
    var active = row?['active'] != false;
    var driverRegistrationEnabled = row?['driver_registration_enabled'] != false;
    var selectedCountryCode = row?['country_code']?.toString().toUpperCase();
    if (selectedCountryCode == null ||
        !countries.any(
          (countryRow) => countryRow['country_code']?.toString().toUpperCase() == selectedCountryCode,
        )) {
      final activeCountries = countries.where((countryRow) => countryRow['active'] == true);
      final selected = activeCountries.isNotEmpty ? activeCountries.first : countries.first;
      selectedCountryCode = selected['country_code']?.toString().toUpperCase();
    }

    Map<String, dynamic>? selectedCountry() {
      for (final countryRow in countries) {
        if (countryRow['country_code']?.toString().toUpperCase() == selectedCountryCode) {
          return countryRow;
        }
      }
      return null;
    }

    if (currency.text.trim().isEmpty) {
      currency.text = selectedCountry()?['currency_code']?.toString().toUpperCase() ?? '';
    }

    if (!mounted) return;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          // Márgenes de la maqueta: 760 de ventana y casi todo el ancho en el teléfono.
          insetPadding: const EdgeInsets.all(14),
          titlePadding: adminTitlePadding(context).copyWith(left: adminNarrow(context) ? 15 : 20),
          contentPadding: EdgeInsets.fromLTRB(adminNarrow(context) ? 15 : 20, 10, adminNarrow(context) ? 15 : 20, 0),
          title: AdminDialogHeader(child: Text(row == null ? 'Nueva zona' : 'Editar zona · ${row['name'] ?? ''}')),
          content: SizedBox(
            width: 720,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!access.operator) const Text(
                    'Cada zona puede tener servicios, tarifas, suscripciones y varios métodos de pago propios. Las credenciales sensibles se administran de forma segura por integración.',
                    style: TextStyle(fontSize: 12, color: _muted, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  if (!access.operator) AdminFields([
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                    ),
                    TextField(
                      controller: zoneKey,
                      enabled: row == null,
                      decoration: const InputDecoration(
                        labelText: 'Clave de zona',
                        hintText: 'Ej. trinidad, iquique, santa_cruz',
                        helperMaxLines: 4,
                        helperText: 'Se genera desde la ciudad si la dejas vacía. No cambia después de crearla.',
                      ),
                    ),
                    TextField(
                      controller: city,
                      decoration: const InputDecoration(labelText: 'Ciudad'),
                    ),
                    AdminDropdownField<String>(
                      initialValue: selectedCountryCode,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'País'),
                      items: countries
                          .map(
                            (countryRow) => DropdownMenuItem<String>(
                              value: countryRow['country_code']?.toString().toUpperCase(),
                              child: Text(
                                (countryRow['name'] ?? 'País').toString() +
                                    ' · ' +
                                    (countryRow['country_code'] ?? '').toString(),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setLocal(() {
                          selectedCountryCode = value;
                          final selected = selectedCountry();
                          final suggestedCurrency = selected?['currency_code']?.toString();
                          if (suggestedCurrency != null && suggestedCurrency.isNotEmpty) {
                            currency.text = suggestedCurrency.toUpperCase();
                          }
                        });
                      },
                    ),
                    TextField(
                      controller: regionDepartment,
                      decoration: const InputDecoration(
                        labelText: 'Región / departamento',
                        hintText: 'Ej. Tarapacá / Beni',
                      ),
                    ),
                    TextField(
                      controller: currency,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Moneda',
                        hintText: 'BOB / CLP',
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  const SizedBox(height: 6),
                  if (!access.operator) Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AdminCountryCoveragePage(
                              channel: channel,
                            ),
                          ),
                        );
                        final refreshed = await _loadCountries(row?['country_code']);
                        if (!context.mounted || refreshed.isEmpty) return;
                        setLocal(() {
                          countries = refreshed;
                          final stillExists = countries.any(
                            (countryRow) => countryRow['country_code']?.toString().toUpperCase() == selectedCountryCode,
                          );
                          if (!stillExists) {
                            selectedCountryCode = countries.first['country_code']?.toString().toUpperCase();
                            currency.text = countries.first['currency_code']?.toString().toUpperCase() ?? currency.text;
                          }
                        });
                      },
                      icon: const Icon(Icons.settings_outlined, size: 17),
                      label: const Text('Administrar países'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AdminDialogSection(
                    icon: Icons.dashboard_customize_outlined,
                    title: 'Servicios para pasajeros',
                    children: [
                        const Text(
                          'Elige qué servicios ofreces en esta zona. '
                          'Se sincronizan con su disponibilidad real al guardar.',
                          style: TextStyle(color: _muted, fontSize: 12.5, height: 1.4),
                        ),
                        const SizedBox(height: 8),
                        SvNote(
                          servicesChannel == 'preview'
                              ? 'Estás configurando los servicios de Prueba. Producción no cambia. '
                                  'Cámbialo arriba en «Mostrar datos».'
                              : 'Estás configurando los servicios de Producción. Prueba no cambia. '
                                  'Cámbialo arriba en «Mostrar datos».',
                          svBlue,
                          Icons.info_outline_rounded,
                        ),
                        const SizedBox(height: 4),
                        Material(
                            type: MaterialType.transparency,
                            child: CheckboxListTile(
 controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              visualDensity: const VisualDensity(vertical: -4),
                              value: showRides,
                              title: const Text('Viajes · Taxi / mototaxi'),
                              subtitle: const Text('Traslados de pasajeros'),
                              onChanged: (value) => setLocal(() => showRides = value == true),
                            )),
                        Material(
                            type: MaterialType.transparency,
                            child: CheckboxListTile(
 controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              visualDensity: const VisualDensity(vertical: -4),
                              value: showParcels,
                              title: const Text('Envíos · Paquetería'),
                              subtitle: const Text('Paquetes y documentos'),
                              onChanged: (value) => setLocal(() => showParcels = value == true),
                            )),
                        // Restaurante y Súper los cambia solo el principal.
                        if (!access.operator) ...[
                        const SizedBox(height: 10),
                        Text(
                          marketModulesAvailable
                              ? 'Restaurante y Supermercado (${servicesChannel == 'preview' ? 'Prueba' : 'Producción'})'
                              : currentZoneId.isEmpty
                                  ? 'Restaurante y Supermercado: guarda la zona primero y ábrela para elegirlos.'
                                  : 'Estado de Restaurante y Supermercado no disponible todavía: la base de datos aún no tiene esta función.',
                          style: marketModulesAvailable
                              ? const TextStyle(color: adminUiInk, fontSize: 13, fontWeight: FontWeight.w800, height: 1.4)
                              : const TextStyle(color: _muted, fontSize: 11, height: 1.4),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Activo: recibe pedidos. Muy pronto: se ve en la app, pero no se abre. Oculto: no se ve.',
                          style: TextStyle(color: _muted, fontSize: 12.5, height: 1.4),
                        ),
                        const SizedBox(height: 10),
                        AdminFields([
                          for (final module in const <(String, String)>[
                            ('restaurants', 'Restaurante'),
                            ('markets', 'Supermercado'),
                          ])
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: marketModuleStates[module.$1],
                              decoration: InputDecoration(labelText: module.$2),
                              items: const [
                                DropdownMenuItem(value: 'active', child: Text('Activo')),
                                DropdownMenuItem(value: 'coming_soon', child: Text('Muy pronto')),
                                DropdownMenuItem(value: 'hidden', child: Text('Oculto')),
                              ],
                              onChanged: marketModulesAvailable
                                  ? (value) => setLocal(() {
                                        if (value != null) {
                                          marketModuleStates[module.$1] = value;
                                        }
                                      })
                                  : null,
                            ),
                        ]),
                        if (marketModulesAvailable &&
                            !marketHasVisibleMerchants &&
                            zoneMarketOpen(marketModuleStates))
                          const SvNote(
                            'Todavía no hay locales visibles en esta ciudad: no se verá en la app hasta que agregues uno.',
                            svAmber,
                            Icons.info_outline_rounded,
                          ),
                        ],
                    ],
                  ),
                  // Barra de la app: orden de los botones de servicio.
                  AdminDialogSection(
                    icon: Icons.view_carousel_outlined,
                    title: 'Barra de la app',
                    children: [
                        if (!barOrderAvailable || currentZoneId.isEmpty)
                          const Text(
                            'El orden de la barra no está disponible todavía: la base de datos aún no tiene esta función.',
                            style: TextStyle(color: _muted, fontSize: 12.5, height: 1.4),
                          )
                        else ...[
                          const Text(
                            'En la app se ven los servicios activos, en este orden. '
                            'Restaurante y Súper en «Muy pronto» también se ven en el Inicio, sin poder abrirse. '
                            'Si la zona tiene un solo servicio activo, la app muestra Inicio, Historial, Billetera y Perfil.',
                            style: TextStyle(color: _muted, fontSize: 12.5, height: 1.4),
                          ),
                          const SizedBox(height: 4),
                          for (var i = 0; i < barOrder.length; i++)
                            Builder(builder: (_) {
                              final key = barOrder[i];
                              final label = serviceBarLabels[key] ?? key;
                              final state = barServiceState(key);
                              return Container(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEDF1F6)))),
                                  child: Row(children: [
                                CircleAvatar(
                                    radius: 19,
                                    backgroundColor: const Color(0xFFEAF2FF),
                                    child: Text('${i + 1}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _blue))),
                                const SizedBox(width: 12),
                                Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
                                if (state != null)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Text(state,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: state == 'Activo' ? _blue : _muted,
                                        )),
                                  ),
                                IconButton(
                                  tooltip: 'Subir $label',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: const Icon(Icons.arrow_upward_rounded),
                                  onPressed: i == 0 || barOrderSaving
                                      ? null
                                      : () => setLocal(() => barOrder = moveServiceBarItem(barOrder, i, -1)),
                                ),
                                IconButton(
                                  tooltip: 'Bajar $label',
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  icon: const Icon(Icons.arrow_downward_rounded),
                                  onPressed: i == barOrder.length - 1 || barOrderSaving
                                      ? null
                                      : () => setLocal(() => barOrder = moveServiceBarItem(barOrder, i, 1)),
                                ),
                              ]));
                            }),
                          const SizedBox(height: 4),
                          Text(
                            'Vista previa: ${serviceBarPreviewText([
                                  for (final key in barVisibleKeys()) serviceBarLabels[key] ?? key,
                                ])}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          AdminSmallButtons(child: Wrap(spacing: 8, runSpacing: 4, children: [
                            FilledButton(
                              onPressed: barOrderSaving
                                  ? null
                                  : () async {
                                      setLocal(() => barOrderSaving = true);
                                      try {
                                        final res = await supabase.rpc(
                                          'admin_set_zone_service_bar_order_v1',
                                          params: {
                                            'p_zone_id': currentZoneId,
                                            'p_channel': servicesChannel,
                                            'p_order': barOrder,
                                          },
                                        );
                                        if (res is Map && res['order'] != null) {
                                          barOrder = normalizeServiceBarOrder(res['order']);
                                        }
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Orden de la barra guardado.')),
                                          );
                                        }
                                      } catch (e) {
                                        if (context.mounted) _snack(context, e);
                                      } finally {
                                        setLocal(() => barOrderSaving = false);
                                      }
                                    },
                              child: const Text('Guardar orden'),
                            ),
                            TextButton(
                              onPressed:
                                  barOrderSaving ? null : () => setLocal(() => barOrder = [...serviceBarDefaultOrder]),
                              child: const Text('Volver al orden normal'),
                            ),
                          ])),
                        ],
                        const Divider(height: 22),
                        Row(children: [
                          const Icon(Icons.auto_awesome_rounded, color: _blue, size: 20),
                          const SizedBox(width: 9),
                          Expanded(
                              child: Text(
                            zonePassengerStartHint(startHintModules()),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          )),
                        ]),
                    ],
                  ),
                  // La cobertura y los datos de la ciudad son los mismos en Prueba y Producción: solo el principal.
                  if (!access.operator) ...[
                  AdminZoneCoverageEditor(
                    mode: coverageMode,
                    latitude: lat,
                    longitude: lng,
                    radiusKm: radius,
                    polygonPoints: polygonPoints,
                    onModeChanged: (mode) => setLocal(() => coverageMode = mode),
                    onPositionChanged: () => setLocal(() {}),
                    onPolygonChanged: (points) => setLocal(() {
                      polygonPoints = points;
                    }),
                  ),
                  const SizedBox(height: 8),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Zona activa'),
                    subtitle: const Text(
                      'La app puede detectarla automáticamente por GPS.',
                    ),
                  ),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: driverRegistrationEnabled,
                    onChanged: active
                        ? (value) => setLocal(
                              () => driverRegistrationEnabled = value,
                            )
                        : null,
                    title: const Text('Registro de conductores en esta zona'),
                    subtitle: const Text(
                      'Si está apagado, aquí nadie ve «Conducir con Express»: a los conductores los registras tú desde el panel. Los que ya son conductores siguen igual.',
                    ),
                  ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(access.operator ? 'Guardar servicios' : 'Guardar zona y cobertura'),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (save == true) {
      if (!showRides && !showParcels && !showMarket()) {
        if (mounted) _snack(context, 'Selecciona al menos un servicio.');
        return;
      }
      if (!access.operator && coverageMode == 'polygon' && polygonPoints.length < 3) {
        _snack(context, 'Dibuja tres o más puntos para el polígono.');
        return;
      }
      if (!access.operator &&
          coverageMode == 'radius' &&
          (_num(lat.text) == null || _num(lng.text) == null || (_num(radius.text) ?? 0) <= 0)) {
        _snack(context, 'Selecciona un centro y un radio válido.');
        return;
      }
      try {
        // Se abre Market antes de escribir nada: si faltan las tarifas, no queda
        // nada a medias. Los selectores solo existen en zonas ya guardadas.
        if (!access.operator && zoneMarketRpc && showMarket() && !marketChannelEnabled) {
          await supabase.rpc('admin_open_zone_market_v1', params: {
            'p_zone_id': currentZoneId,
            'p_channel': servicesChannel,
          });
        }
        Object? savedZoneId;
        final zoneRecordKey = row == null ? _environment.createRecordKey('zone') : AdminEnvironmentStore.recordKey(row);
        if (access.operator) {
          savedZoneId = row?['id'];
        } else if (_environment.isPreview) {
          savedZoneId = row?['id'] ?? zoneRecordKey;
        } else {
          savedZoneId = await supabase.rpc(
            'admin_zone_coverage_save',
            params: {
              'p_channel': channel,
              'p_coverage_mode': coverageMode,
              'p_polygon': coverageMode == 'polygon'
                  ? polygonPoints
                      .map((point) => <String, double>{
                            'lat': point.latitude,
                            'lng': point.longitude,
                          })
                      .toList()
                  : null,
              'p_id': row?['id'],
              'p_name': name.text.trim(),
              'p_city': city.text.trim(),
              'p_region_department': regionDepartment.text.trim(),
              'p_country_code': selectedCountryCode,
              'p_active': active,
              'p_driver_registration_enabled': driverRegistrationEnabled,
              'p_center_latitude': _num(lat.text),
              'p_center_longitude': _num(lng.text),
              'p_radius_km': _num(radius.text) ?? 25,
              'p_zone_key': row?['zone_key']?.toString() ?? zoneKey.text.trim(),
              'p_currency_code': currency.text.trim().toUpperCase(),
            },
          );
        }
        final landingModules = <String>[
          if (showRides) 'ride',
          if (showParcels) 'delivery',
          if (showMarket()) 'market',
        ];
        final landingDefault = landingModules.first;
        const landingMode = 'auto';

        // The same Save synchronizes the actual zone service flags. This
        // eliminates the need to edit module checkboxes elsewhere.
        final moduleUpdates = zonePassengerServiceChanges(
          services: zoneServiceRows,
          rides: showRides,
          parcels: showParcels,
          countryCode: selectedCountryCode ?? '',
        );
        for (final serviceRow in moduleUpdates) {
          final key = serviceRow['service_key']!.toString();
          final desiredEnabled = serviceRow['enabled'] == true;
          final desiredVisible = serviceRow['passenger_visible'] == true;
          await supabase.rpc('admin_set_zone_service_env_v1', params: {
            'p_channel': servicesChannel,
            'p_zone_id': savedZoneId,
            'p_service_key': key,
            'p_enabled': desiredEnabled,
            'p_passenger_visible': desiredVisible,
            'p_driver_visible': serviceRow['driver_visible'] == true,
            'p_allow_bidding': serviceRow['allow_bidding'] != false,
            'p_allow_fixed_price': serviceRow['allow_fixed_price'] != false,
            'p_scheduled_enabled': serviceRow['scheduled_enabled'] != false,
            'p_sort_order': (serviceRow['sort_order'] as num?)?.toInt() ?? 100,
          });
        }

        if (!access.operator && marketModulesAvailable) {
          final writes = zoneMarketModuleWrites(
            stored: marketModuleStored,
            shown: marketModuleShown,
            selected: marketModuleStates,
          );
          for (final entry in writes.entries) {
            await supabase.rpc('admin_set_zone_market_module_v1', params: {
              'p_zone_id': savedZoneId,
              'p_channel': servicesChannel,
              'p_module_key': entry.key,
              'p_state': entry.value,
            });
          }
        }

        // Base sin la apertura por zona: se enciende solo el canal del entorno;
        // never turn off another zone's business availability.
        if (!access.operator && !zoneMarketRpc && showMarket() && !marketChannelEnabled) {
          await supabase.rpc('admin_marketplace_update_settings', params: {
            'p_preview_enabled': servicesChannel == 'preview' || marketSettings['preview_enabled'] == true,
            'p_production_enabled': servicesChannel == 'production' || marketSettings['production_enabled'] == true,
            'p_module_name': marketSettings['module_name']?.toString() ?? 'Express Delivery',
            'p_search_placeholder':
                marketSettings['search_placeholder']?.toString() ?? 'Busca restaurantes, tiendas o productos',
            'p_hero_title': marketSettings['hero_title']?.toString() ?? 'Pide lo que quieras con Express Delivery',
            'p_hero_subtitle': marketSettings['hero_subtitle']?.toString() ?? 'Restaurantes, supermercados y más.',
          });
        }

        if (_environment.isPreview) {
          await _environment.previewUpsert(
            'service_zones',
            zoneRecordKey,
            <String, dynamic>{
              ...?row,
              'id': savedZoneId?.toString(),
              'name': name.text.trim(),
              'city': city.text.trim(),
              'region_department': regionDepartment.text.trim(),
              'country': selectedCountry()?['name']?.toString() ?? '',
              'country_code': selectedCountryCode,
              'active': active,
              'driver_registration_enabled': driverRegistrationEnabled,
              'center_latitude': _num(lat.text),
              'center_longitude': _num(lng.text),
              'radius_km': _num(radius.text) ?? 25,
              'coverage_mode': coverageMode,
              'polygon': coverageMode == 'polygon'
                  ? polygonPoints
                      .map((point) => <String, double>{
                            'lat': point.latitude,
                            'lng': point.longitude,
                          })
                      .toList()
                  : null,
              'zone_key': row?['zone_key']?.toString() ?? zoneKey.text.trim(),
              'currency_code': currency.text.trim().toUpperCase(),
              'passenger_landing_mode': landingMode,
              'passenger_default_module': landingDefault,
              'passenger_landing_title': landingTitle.text.trim(),
              'passenger_landing_subtitle': landingSubtitle.text.trim(),
              'passenger_landing_order': landingModules,
            },
          );
        } else if (access.operator || servicesChannel == 'preview') {
          // Prueba tiene su propia lista de servicios en la portada. El operador cambia solo la lista.
          await supabase.rpc(
            'admin_update_zone_landing_order_env_v1',
            params: {
              'p_zone_id': savedZoneId,
              'p_channel': servicesChannel,
              'p_order': landingModules,
            },
          );
        } else {
          // Producción: portada completa de la zona (título, texto y servicios).
          await supabase.rpc(
            'admin_update_zone_landing',
            params: {
              'p_zone_id': savedZoneId,
              'p_mode': landingMode,
              'p_default_module': landingDefault,
              'p_title': landingTitle.text.trim(),
              'p_subtitle': landingSubtitle.text.trim(),
              'p_order': landingModules,
            },
          );
        }

        // Ya se guardó: se avisa aunque entretanto se haya cambiado de ciudad.
        saved = true;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
              'Zona guardada. ${zonePassengerStartHint(startHintModules())}.',
            )),
          );
        }
      } catch (e) {
        if (context.mounted) _snack(context, e);
      }
    }

    name.dispose();
    city.dispose();
    regionDepartment.dispose();
    zoneKey.dispose();
    currency.dispose();
    lat.dispose();
    lng.dispose();
    radius.dispose();
    landingTitle.dispose();
    landingSubtitle.dispose();
  }

  List<LatLng> _points(Object? raw) {
    if (raw is! List) return <LatLng>[];
    return raw
        .whereType<Map>()
        .map((row) {
          final lat = _double(row['lat']);
          final lng = _double(row['lng']);
          if (lat == null || lng == null) return null;
          return LatLng(lat, lng);
        })
        .whereType<LatLng>()
        .toList();
  }

  List<Map<String, double>> _jsonPoints(List<LatLng> points) =>
      points.map((point) => {'lat': point.latitude, 'lng': point.longitude}).toList();

  Future<void> editSafety([Map<String, dynamic>? row]) async {
    var type = row?['zone_type']?.toString() ?? 'red';
    var applies = row?['applies_to']?.toString() ?? 'both';
    var severity = ((row?['severity'] as num?)?.toInt() ?? 3).clamp(1, 5);
    var active = row?['active'] != false;
    var points = _points(row?['polygon']);
    final name = TextEditingController(text: row?['name']?.toString() ?? '');
    final message = TextEditingController(text: row?['message']?.toString() ?? '');
    final city = TextEditingController(text: row?['city']?.toString() ?? 'Trinidad');
    final country = TextEditingController(text: row?['country']?.toString() ?? 'Bolivia');

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          titlePadding: adminTitlePadding(context), title: AdminDialogHeader(child: Text(row == null ? 'Crear zona de seguridad' : 'Editar zona de seguridad')),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  AdminFields([
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Zona roja nocturna'),
                    ),
                    AdminDropdownField<String>(
                      initialValue: type,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Tipo'),
                      items: const [
                        DropdownMenuItem(value: 'red', child: Text('Zona roja')),
                        DropdownMenuItem(value: 'caution', child: Text('Precaución')),
                        DropdownMenuItem(value: 'safe', child: Text('Zona segura')),
                      ],
                      onChanged: (value) {
                        if (value != null) setLocal(() => type = value);
                      },
                    ),
                    AdminDropdownField<String>(
                      initialValue: applies,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Aplica a'),
                      items: const [
                        DropdownMenuItem(value: 'both', child: Text('Pasajero y conductor', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'driver', child: Text('Solo conductor')),
                        DropdownMenuItem(value: 'passenger', child: Text('Solo pasajero')),
                      ],
                      onChanged: (value) {
                        if (value != null) setLocal(() => applies = value);
                      },
                    ),
                    TextField(controller: city, decoration: const InputDecoration(labelText: 'Ciudad')),
                    TextField(controller: country, decoration: const InputDecoration(labelText: 'País')),
                  ]),
                  const SizedBox(height: 10),
                  TextField(
                    controller: message,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Mensaje preventivo',
                      hintText: 'Este sector requiere mayor precaución.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text('Nivel de riesgo', style: TextStyle(fontWeight: FontWeight.w800)),
                      Expanded(
                        child: Slider(
                          value: severity.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          label: severity.toString(),
                          onChanged: (value) => setLocal(() => severity = value.round()),
                        ),
                      ),
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: _securityTone(type).withOpacity(.12),
                        child: Text(
                          severity.toString(),
                          style: TextStyle(
                            color: _securityTone(type),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AdminPolygonEditor(
                    points: points,
                    tone: _securityTone(type),
                    title: 'Dibuja el perímetro de seguridad',
                    onAdd: (point) => setLocal(() => points = [...points, point]),
                    onUndo: () {
                      if (points.isNotEmpty) {
                        setLocal(() => points = points.sublist(0, points.length - 1));
                      }
                    },
                    onClear: () => setLocal(() => points = <LatLng>[]),
                  ),
                  AdminSwitchTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    onChanged: (value) => setLocal(() => active = value),
                    title: const Text('Zona activa'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: points.length < 3 ? null : () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.shield_outlined),
              label: const Text('Guardar zona'),
            ),
          ],
        ),
      ),
    );

    if (save == true && mounted) {
      try {
        await _saveSafety(row, <String, dynamic>{
          'name': name.text.trim(),
          'zone_type': type,
          'applies_to': applies,
          'severity': severity,
          'polygon': _jsonPoints(points),
          'message': message.text.trim(),
          'active': active,
          'city': city.text.trim(),
          'country': country.text.trim(),
        });
        saved = true;
      } catch (e) {
        if (context.mounted) _snack(context, e);
      }
    }

    name.dispose();
    message.dispose();
    city.dispose();
    country.dispose();
  }

  Future<void> _saveSafety(Map<String, dynamic>? row, Map<String, dynamic> value) async {
    if (_environment.isPreview) {
      final key = row == null ? _environment.createRecordKey('safety') : AdminEnvironmentStore.recordKey(row);
      await _environment.previewUpsert('security_zones', key, <String, dynamic>{...?row, ...value});
    } else {
      await supabase.rpc('admin_upsert_security_zone',
          params: {'p_id': row?['id'], for (final e in value.entries) 'p_${e.key}': e.value});
    }
  }

  Future<void> setSafetyActive(Map<String, dynamic> row, bool active) async {
    try {
      await _saveSafety(row, <String, dynamic>{
        for (final k in ['name', 'zone_type', 'applies_to', 'severity', 'polygon', 'message', 'city', 'country'])
          k: row[k],
        'active': active,
      });
      saved = true;
    } catch (e) {
      if (context.mounted) _snack(context, e);
    }
  }
}

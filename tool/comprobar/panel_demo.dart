import 'package:adminexpress/admin_panel.dart';
import 'package:adminexpress/core/admin_theme.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Solo para mirar el panel con datos inventados: el navegador responde todas las consultas.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: 'http://localhost:1', publishableKey: 'x');
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: adminTheme(),
    home: ExpressAdminPanel(onExit: () {}),
  ));
}

import 'package:flutter/widgets.dart';

/// En la web el panel del restaurante se abre en otra pestaña, como siempre.
const restaurantPanelInsideApp = false;

Widget restaurantPanelScreen({required String url, required String name}) =>
    throw UnsupportedError('Solo en la app.');

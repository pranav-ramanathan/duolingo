import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Use the actual surface behind the system bars, including fixed dark scenes.
SystemUiOverlayStyle systemBarsFor(Brightness surface) {
  // Both Flutter 3.35 presets use light Android navigation buttons.
  final icons = surface == Brightness.dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarBrightness: surface,
    statusBarIconBrightness: icons,
    statusBarColor: Colors.transparent,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );
}

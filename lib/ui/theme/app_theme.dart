import 'package:flutter/material.dart';

import 'tokens.dart';

/// ThemeData Growell. Semua widget Material (AppBar, tombol, kolom isian,
/// chip, dialog, snackbar) otomatis mengikuti token tanpa perlu gaya lokal.
ThemeData buildGrowellTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: GwColors.brand,
    primary: GwColors.brand,
    onPrimary: GwColors.onBrand,
    primaryContainer: GwColors.brandSoft,
    onPrimaryContainer: GwColors.brandStrong,
    secondary: GwColors.leafDeep,
    surface: GwColors.surface,
    onSurface: GwColors.textPrimary,
    onSurfaceVariant: GwColors.textMuted,
    outline: GwColors.borderStrong,
    outlineVariant: GwColors.border,
    error: GwColors.danger,
  );

  const text = TextTheme(
    displaySmall: GwText.display,
    headlineSmall: GwText.titleL,
    titleLarge: GwText.titleL,
    titleMedium: GwText.titleM,
    titleSmall: GwText.titleS,
    bodyLarge: GwText.bodyL,
    bodyMedium: GwText.bodyM,
    bodySmall: GwText.caption,
    labelLarge: GwText.label,
    labelMedium: GwText.caption,
    labelSmall: GwText.caption,
  );

  const buttonShape = RoundedRectangleBorder(borderRadius: GwRadius.rLg);
  const buttonPadding = EdgeInsets.symmetric(horizontal: GwSpace.s5, vertical: GwSpace.s3);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: GwText.family,
    textTheme: text.apply(bodyColor: GwColors.textPrimary, displayColor: GwColors.textPrimary),
    scaffoldBackgroundColor: GwColors.page,
    dividerTheme: const DividerThemeData(color: GwColors.border, thickness: 1, space: 1),
    // App bar terang: judul gelap di atas latar halaman, bukan blok warna.
    appBarTheme: AppBarTheme(
      backgroundColor: GwColors.page,
      foregroundColor: GwColors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      titleTextStyle: GwText.titleM.copyWith(color: GwColors.textPrimary),
      iconTheme: const IconThemeData(color: GwColors.textPrimary, size: 24),
    ),
    cardTheme: const CardThemeData(
      elevation: 0,
      color: GwColors.surface,
      margin: EdgeInsets.symmetric(vertical: GwSpace.s2),
      shape: RoundedRectangleBorder(borderRadius: GwRadius.leaf, side: BorderSide(color: GwColors.border)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: GwColors.brand,
        foregroundColor: GwColors.onBrand,
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: buttonShape,
        textStyle: GwText.label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GwColors.brand,
        minimumSize: const Size(64, 48),
        padding: buttonPadding,
        shape: buttonShape,
        side: const BorderSide(color: GwColors.borderStrong),
        textStyle: GwText.label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: GwColors.brand, minimumSize: const Size(48, 44), textStyle: GwText.label),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: GwColors.brand,
      foregroundColor: GwColors.onBrand,
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(side: BorderSide(color: GwColors.border)),
      backgroundColor: GwColors.surface,
      selectedColor: GwColors.textPrimary,
      labelStyle: GwText.label.copyWith(color: GwColors.textSecondary),
      secondaryLabelStyle: GwText.label.copyWith(color: GwColors.onBrand),
      checkmarkColor: GwColors.onBrand,
      padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2, vertical: GwSpace.s1),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: GwColors.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3),
      labelStyle: GwText.bodyM.copyWith(color: GwColors.textMuted),
      hintStyle: GwText.bodyM.copyWith(color: GwColors.textMuted),
      border: const OutlineInputBorder(borderRadius: GwRadius.rMd, borderSide: BorderSide(color: GwColors.borderStrong)),
      enabledBorder: const OutlineInputBorder(borderRadius: GwRadius.rMd, borderSide: BorderSide(color: GwColors.borderStrong)),
      focusedBorder: const OutlineInputBorder(borderRadius: GwRadius.rMd, borderSide: BorderSide(color: GwColors.brand, width: 2)),
      errorBorder: const OutlineInputBorder(borderRadius: GwRadius.rMd, borderSide: BorderSide(color: GwColors.danger)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: GwColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: GwRadius.sheetTop),
      showDragHandle: true,
      dragHandleColor: GwColors.borderStrong,
      dragHandleSize: Size(40, 4),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: GwColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: GwRadius.rXl),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: GwColors.textPrimary,
      contentTextStyle: GwText.bodyM.copyWith(color: GwColors.onBrand),
      actionTextColor: GwColors.brandTint,
      shape: const RoundedRectangleBorder(borderRadius: GwRadius.rMd),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: GwColors.brand,
      unselectedLabelColor: GwColors.textMuted,
      indicatorColor: GwColors.brand,
      labelStyle: GwText.label,
      unselectedLabelStyle: GwText.label,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: GwColors.brand, linearTrackColor: GwColors.border),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? GwColors.onBrand : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? GwColors.brand : null),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static const double _radius = 12;

  static ThemeData get light => _build(
        brightness: Brightness.light,
        background: AppColors.offWhite,
        surface: AppColors.white,
        text: AppColors.charcoal,
        secondaryText: AppColors.gray,
        outline: AppColors.gray,
        divider: AppColors.lightDivider,
        chip: AppColors.lightChip,
        error: AppColors.error,
        onError: AppColors.white,
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        background: AppColors.darkBackground,
        surface: AppColors.charcoal,
        text: AppColors.offWhite,
        secondaryText: AppColors.darkSecondaryText,
        outline: AppColors.gray,
        divider: AppColors.darkDivider,
        chip: AppColors.darkChip,
        error: AppColors.darkError,
        onError: AppColors.charcoal,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color text,
    required Color secondaryText,
    required Color outline,
    required Color divider,
    required Color chip,
    required Color error,
    required Color onError,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.primary,
      onPrimary: AppColors.charcoal, // charcoal text on amber (readable)
      secondary: text,
      onSecondary: surface,
      error: error,
      onError: onError,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: secondaryText,
      outline: outline,
      outlineVariant: divider,
    );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(_radius),
      borderSide: BorderSide(color: outline),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radius),
    );
    const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.charcoal,
        foregroundColor: AppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        shape: Border(bottom: BorderSide(color: AppColors.primary, width: 3)),
        titleTextStyle: TextStyle(
          color: AppColors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: divider),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.charcoal,
          elevation: 0,
          minimumSize: const Size(64, 50),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(64, 50),
          side: BorderSide(color: text, width: 1.5),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: text,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: secondaryText),
        labelStyle: TextStyle(color: secondaryText),
        floatingLabelStyle: TextStyle(color: text),
        prefixIconColor: secondaryText,
        suffixIconColor: secondaryText,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: error, width: 2),
        ),
      ),
            chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: AppColors.primary,
               labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: text,
        ),
        secondaryLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.charcoal,
        ),
                side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected ? AppColors.primary : outline,
            width: 1.2,
          );
        }),
        shape: const StadiumBorder(),
        showCheckmark: false,
      ),
      listTileTheme: ListTileThemeData(iconColor: text, textColor: text),
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.charcoal,
        contentTextStyle: TextStyle(color: AppColors.white),
        actionTextColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: text),
    );
  }
}
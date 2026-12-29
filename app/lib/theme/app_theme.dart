import 'package:material_ui/material_ui.dart';

class AppColors {
  static const bg = Color(0xFF0A0C0F);
  static const surface = Color(0xFF111418);
  static const ink = Color(0xFFF2F0EA);
  static const muted = Color(0xFF9AA0A8);
  static const faint = Color(0xFF6B7179);
  static const accent = Color(0xFFFF4D3D);
  static const accentSoft = Color(0xFFFFB1A8);
  static const ok = Color(0xFF5BE49B);
  static const warn = Color(0xFFFFC857);
  static const info = Color(0xFF7DB7FF);
  static const glass = Color(0x12FFFFFF);
  static const glassStrong = Color(0x1FFFFFFF);
  static const glassBorder = Color(0x2EFFFFFF);
}

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Inter',
      fontFamilyFallback: const [
        'Microsoft YaHei',
        'PingFang SC',
        'Noto Sans CJK SC',
        'Noto Sans CJK JP',
        'Noto Sans CJK KR',
        'Noto Sans',
        'sans-serif',
      ],
      scaffoldBackgroundColor: AppColors.bg,
      splashFactory: NoSplash.splashFactory,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.ink,
        onPrimary: AppColors.bg,
        secondary: AppColors.accent,
        onSecondary: Colors.white,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.accent,
        onError: Colors.white,
      ),
    );

    final text = base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
      fontFamily: 'Inter',
    );

    return base.copyWith(
      textTheme: text.copyWith(
        displayLarge: text.displayLarge?.copyWith(fontSize: 64, fontWeight: FontWeight.w700, height: 0.98, letterSpacing: -2.4),
        displayMedium: text.displayMedium?.copyWith(fontSize: 46, fontWeight: FontWeight.w700, height: 1.0, letterSpacing: -1.6),
        headlineLarge: text.headlineLarge?.copyWith(fontSize: 36, fontWeight: FontWeight.w700, height: 1.04, letterSpacing: -1.0),
        headlineMedium: text.headlineMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -0.6),
        titleLarge: text.titleLarge?.copyWith(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.2),
        titleMedium: text.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.25),
        bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, height: 1.55),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, height: 1.4, color: AppColors.muted),
        labelLarge: text.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.5),
        labelMedium: text.labelMedium?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.5),
      ),
      iconTheme: const IconThemeData(color: AppColors.ink, size: 20),
      dividerTheme: const DividerThemeData(color: Color(0x1FFFFFFF), thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF1A1E24),
        contentTextStyle: const TextStyle(color: AppColors.ink, fontFamily: 'Inter', fontSize: 14),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF11151A),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        elevation: 0,
        titleTextStyle: const TextStyle(color: AppColors.ink, fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700),
        contentTextStyle: const TextStyle(color: AppColors.ink, fontFamily: 'Inter', fontSize: 14, height: 1.5),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x0DFFFFFF),
        labelStyle: const TextStyle(color: AppColors.muted),
        hintStyle: const TextStyle(color: AppColors.faint),
        border: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.glassBorder)),
        enabledBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.glassBorder)),
        focusedBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.accent, width: 1.4)),
        errorBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.accent)),
        focusedErrorBorder: const OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: AppColors.accent, width: 1.4)),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: Color(0xFF11151A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        dayShape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.zero)),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: Color(0xFF151A20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: const Color(0xFF1A1E24), border: Border.all(color: AppColors.glassBorder)),
        textStyle: const TextStyle(color: AppColors.ink, fontFamily: 'Inter', fontSize: 12),
      ),
      scrollbarTheme: const ScrollbarThemeData(radius: Radius.zero, thickness: WidgetStatePropertyAll(4)),
    );
  }
}

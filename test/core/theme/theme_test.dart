import 'dart:math' as math;

import 'package:bmp_app/core/theme/app_colors.dart';
import 'package:bmp_app/core/theme/app_text.dart';
import 'package:bmp_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

/// The app's "CSS": colours, typography and the Material theme, checked
/// against the website's globals.css / tailwind.config.js values.

/// CSS `hsl(h s% l%)` → Color.
Color hsl(double h, double s, double l) => HSLColor.fromAHSL(1, h, s / 100, l / 100).toColor();

int _ch(double v) => (v * 255).round();

/// Colours equal within [tolerance] per 0–255 channel (CSS rounding).
Matcher closeToColor(Color expected, {int tolerance = 2}) => predicate<Color>(
      (c) =>
          (_ch(c.r) - _ch(expected.r)).abs() <= tolerance &&
          (_ch(c.g) - _ch(expected.g)).abs() <= tolerance &&
          (_ch(c.b) - _ch(expected.b)).abs() <= tolerance &&
          (_ch(c.a) - _ch(expected.a)).abs() <= tolerance,
      'close to $expected',
    );

double _lum(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

/// WCAG contrast ratio.
double contrast(Color a, Color b) {
  final (x, y) = (_lum(a), _lum(b));
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  setUpAll(setUpHarness);

  group('AppColors match the website CSS variables', () {
    final cssVars = <String, (Color, Color)>{
      'primary hsl(355 78% 32%)': (AppColors.primary, hsl(355, 78, 32)),
      'secondary hsl(40 25% 95%)': (AppColors.secondary, hsl(40, 25, 95)),
      'muted hsl(40 20% 96%)': (AppColors.muted, hsl(40, 20, 96)),
      'muted-foreground hsl(0 0% 35%)': (AppColors.mutedForeground, hsl(0, 0, 35)),
      'border hsl(30 15% 88%)': (AppColors.border, hsl(30, 15, 88)),
      'whatsapp hsl(142 70% 40%)': (AppColors.whatsapp, hsl(142, 70, 40)),
      'hero-from hsl(40 40% 96%)': (AppColors.heroFrom, hsl(40, 40, 96)),
      'hero-to hsl(355 30% 96%)': (AppColors.heroTo, hsl(355, 30, 96)),
    };
    cssVars.forEach((name, pair) {
      test(name, () => expect(pair.$1, closeToColor(pair.$2)));
    });

    test('aliases point at the primary', () {
      expect(AppColors.accent, AppColors.primary);
      expect(AppColors.gold, AppColors.primary);
    });

    test('literal hex colours', () {
      expect(AppColors.background, const Color(0xFFFFFFFF));
      expect(AppColors.foreground, const Color(0xFF212121));
      expect(AppColors.bluntRed, const Color(0xFF8A1C23));
      expect(AppColors.footerBg, const Color(0xFF1A1A2E));
      expect(AppColors.black40, const Color(0x66000000));
      expect(AppColors.whatsappBrand, const Color(0xFF25D366));
    });

    test('Tailwind palette entries are the stock values', () {
      final tw = <Color, int>{
        AppColors.gray50: 0xF9FAFB, AppColors.gray100: 0xF3F4F6, AppColors.gray200: 0xE5E7EB,
        AppColors.gray300: 0xD1D5DB, AppColors.gray400: 0x9CA3AF, AppColors.gray500: 0x6B7280,
        AppColors.gray600: 0x4B5563, AppColors.gray700: 0x374151, AppColors.gray800: 0x1F2937,
        AppColors.gray900: 0x111827, AppColors.slate50: 0xF8FAFC, AppColors.slate100: 0xF1F5F9,
        AppColors.slate200: 0xE2E8F0, AppColors.slate400: 0x94A3B8, AppColors.slate500: 0x64748B,
        AppColors.slate600: 0x475569, AppColors.slate700: 0x334155, AppColors.slate800: 0x1E293B,
        AppColors.slate900: 0x0F172A, AppColors.green50: 0xF0FDF4, AppColors.green100: 0xDCFCE7,
        AppColors.green500: 0x22C55E, AppColors.green600: 0x16A34A, AppColors.green700: 0x15803D,
        AppColors.red50: 0xFEF2F2, AppColors.red100: 0xFEE2E2, AppColors.red500: 0xEF4444,
        AppColors.red600: 0xDC2626, AppColors.red700: 0xB91C1C, AppColors.blue50: 0xEFF6FF,
        AppColors.blue100: 0xDBEAFE, AppColors.blue500: 0x3B82F6, AppColors.blue600: 0x2563EB,
        AppColors.blue700: 0x1D4ED8, AppColors.amber50: 0xFFFBEB, AppColors.amber100: 0xFEF3C7,
        AppColors.amber400: 0xFBBF24, AppColors.amber500: 0xF59E0B, AppColors.amber600: 0xD97706,
        AppColors.amber700: 0xB45309, AppColors.amber800: 0x92400E, AppColors.yellow400: 0xFACC15,
        AppColors.yellow500: 0xEAB308, AppColors.orange50: 0xFFF7ED, AppColors.orange500: 0xF97316,
        AppColors.orange600: 0xEA580C, AppColors.emerald50: 0xECFDF5, AppColors.emerald500: 0x10B981,
        AppColors.emerald600: 0x059669, AppColors.emerald700: 0x047857,
      };
      tw.forEach((c, hex) => expect(c, Color(0xFF000000 | hex)));
    });

    test('status backgrounds are translucent tints', () {
      for (final c in [AppColors.pendingBg, AppColors.acceptedBg, AppColors.cancelledBg, AppColors.completedBg]) {
        expect(c.a, lessThan(1));
        expect(c.a, greaterThan(0));
      }
    });

    test('ColorAlpha.o is Tailwind\'s /NN opacity', () {
      final c = AppColors.primary.o(.1);
      expect(c.a, closeTo(.1, .01));
      expect((c.r, c.g, c.b), (AppColors.primary.r, AppColors.primary.g, AppColors.primary.b));
      expect(AppColors.primary.o(1), AppColors.primary);
      expect(AppColors.primary.o(0).a, 0);
    });
  });

  group('accessibility contrast (WCAG AA)', () {
    test('body text on page and cards', () {
      expect(contrast(AppColors.foreground, AppColors.background), greaterThanOrEqualTo(4.5));
      expect(contrast(AppColors.foreground, AppColors.secondary), greaterThanOrEqualTo(4.5));
      expect(contrast(AppColors.mutedForeground, AppColors.background), greaterThanOrEqualTo(4.5));
      expect(contrast(AppColors.mutedForeground, AppColors.muted), greaterThanOrEqualTo(4.5));
    });
    test('buttons', () {
      expect(contrast(AppColors.primaryForeground, AppColors.primary), greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, AppColors.bluntRed), greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, AppColors.footerBg), greaterThanOrEqualTo(4.5));
      expect(contrast(AppColors.primary, AppColors.background), greaterThanOrEqualTo(4.5), reason: 'link / ghost buttons');
    });
  });

  group('AppText', () {
    test('body is DM Sans with Tailwind defaults', () {
      final s = AppText.body();
      expect(s.fontFamily, contains('DM Sans'.replaceAll(' ', '')));
      expect(s.fontSize, 16);
      expect(s.fontWeight, FontWeight.w400);
      expect(s.color, AppColors.foreground);
      expect(s.decorationColor, AppColors.foreground);
    });

    test('body forwards every option', () {
      final s = AppText.body(
        size: 12,
        weight: FontWeight.w700,
        color: Colors.red,
        height: 1.5,
        letterSpacing: 2,
        style: FontStyle.italic,
        decoration: TextDecoration.underline,
      );
      expect((s.fontSize, s.fontWeight, s.color, s.height, s.letterSpacing, s.fontStyle, s.decoration),
          (12, FontWeight.w700, Colors.red, 1.5, 2, FontStyle.italic, TextDecoration.underline));
      expect(s.decorationColor, Colors.red);
    });

    test('sans is Roboto (system-ui)', () {
      final s = AppText.sans(size: 14, weight: FontWeight.w600, decoration: TextDecoration.lineThrough, style: FontStyle.italic, height: 1, letterSpacing: 1);
      expect(s.fontFamily, contains('Roboto'));
      expect((s.fontSize, s.fontWeight, s.decoration), (14, FontWeight.w600, TextDecoration.lineThrough));
    });

    test('heading is bold Playfair Display at 30 / 1.25', () {
      final s = AppText.heading();
      expect(s.fontFamily, contains('PlayfairDisplay'));
      expect((s.fontSize, s.fontWeight, s.height), (30, FontWeight.w700, 1.25));
      final i = AppText.heading(size: 20, style: FontStyle.italic, letterSpacing: 1, height: null);
      expect((i.fontSize, i.fontStyle, i.letterSpacing, i.height), (20, FontStyle.italic, 1, null));
    });

    test('poppins for legacy pages', () {
      final s = AppText.poppins(size: 12, color: Colors.blue, height: 2, letterSpacing: .3, weight: FontWeight.w500);
      expect(s.fontFamily, contains('Poppins'));
      expect((s.fontSize, s.color, s.height, s.letterSpacing, s.fontWeight), (12, Colors.blue, 2, .3, FontWeight.w500));
    });

    test('label is small, bold and tracked', () {
      final s = AppText.label();
      expect((s.fontSize, s.fontWeight, s.letterSpacing, s.color), (10, FontWeight.w700, 1.0, AppColors.mutedForeground));
    });
  });

  group('AppTheme.light', () {
    final t = AppTheme.light();

    test('radius scale', () {
      expect([AppTheme.radiusSm, AppTheme.radiusMd, AppTheme.radiusLg, AppTheme.radiusXl, AppTheme.radius2xl, AppTheme.radius3xl],
          [8, 10, 12, 12, 16, 24]);
      expect(AppTheme.containerPadding, 32);
    });

    test('Material 3 with the brand colour scheme', () {
      expect(t.useMaterial3, isTrue);
      final cs = t.colorScheme;
      expect(cs.primary, AppColors.primary);
      expect(cs.onPrimary, AppColors.primaryForeground);
      expect(cs.secondary, AppColors.secondary);
      expect(cs.onSecondary, AppColors.foreground);
      expect(cs.surface, AppColors.background);
      expect(cs.onSurface, AppColors.foreground);
      expect(cs.error, AppColors.destructive);
      expect(t.scaffoldBackgroundColor, AppColors.background);
    });

    test('text theme is DM Sans in the foreground colour', () {
      expect(t.textTheme.bodyMedium?.fontFamily, contains('DMSans'));
      expect(t.textTheme.bodyMedium?.color, AppColors.foreground);
      expect(t.textTheme.headlineLarge?.color, AppColors.foreground);
    });

    test('dividers', () {
      expect(t.dividerColor, AppColors.border);
      expect((t.dividerTheme.color, t.dividerTheme.thickness, t.dividerTheme.space), (AppColors.border, 1, 1));
    });

    test('inputs: rounded-md, border colour, 2px primary focus ring', () {
      final i = t.inputDecorationTheme;
      expect((i.isDense, i.filled, i.fillColor), (true, true, AppColors.background));
      expect(i.contentPadding, const EdgeInsets.symmetric(horizontal: 12, vertical: 12));
      final enabled = i.enabledBorder! as OutlineInputBorder;
      final focused = i.focusedBorder! as OutlineInputBorder;
      final error = i.errorBorder! as OutlineInputBorder;
      expect(enabled.borderRadius, BorderRadius.circular(AppTheme.radiusMd));
      expect(enabled.borderSide.color, AppColors.border);
      expect((focused.borderSide.color, focused.borderSide.width), (AppColors.primary, 2));
      expect(error.borderSide.color, AppColors.destructive);
      expect((i.border! as OutlineInputBorder).borderSide.color, AppColors.border);
      expect(i.hintStyle?.color, AppColors.mutedForeground);
      expect(i.hintStyle?.fontSize, 14);
    });

    test('cursor, progress, checkbox and radio use the primary', () {
      expect(t.textSelectionTheme.cursorColor, AppColors.primary);
      expect(t.progressIndicatorTheme.color, AppColors.primary);
      expect(t.checkboxTheme.fillColor!.resolve({WidgetState.selected}), AppColors.primary);
      expect(t.checkboxTheme.fillColor!.resolve({}), Colors.transparent);
      expect(t.checkboxTheme.side?.color, AppColors.primary);
      expect(t.radioTheme.fillColor!.resolve({}), AppColors.primary);
      expect(t.splashFactory, InkRipple.splashFactory);
    });
  });
}

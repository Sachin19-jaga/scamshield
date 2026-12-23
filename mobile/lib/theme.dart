import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// "Kanchipuram silk" look: maroon and zari gold on warm ivory,
/// serif headings in English and Tamil, and a temple-border motif.
abstract final class Silk {
  static const maroon = Color(0xFF6E1423);
  static const maroonDeep = Color(0xFF3F0A13);
  static const gold = Color(0xFFC9A44C);
  static const goldLight = Color(0xFFEBD9A6);
  static const ivory = Color(0xFFFAF4E8);
  static const cream = Color(0xFFFFFCF6);
  static const ink = Color(0xFF2E1D17);
  static const inkSoft = Color(0xFF6B5A50);

  // Verdict colours, chosen to sit well beside maroon and gold.
  static const scam = Color(0xFFA3161F);
  static const suspicious = Color(0xFFB36A00);
  static const safe = Color(0xFF1F6E55);

  static const headingFont = 'SerifDisplay';
  static const headingFallback = ['SerifTamil'];

  static TextStyle heading(double size, {Color color = ink, FontWeight weight = FontWeight.w600}) =>
      TextStyle(
        fontFamily: headingFont,
        fontFamilyFallback: headingFallback,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
      );

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: maroon,
      primary: maroon,
      onPrimary: cream,
      secondary: gold,
      onSecondary: maroonDeep,
      surface: ivory,
      onSurface: ink,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    TextStyle? serif(TextStyle? s) => s?.copyWith(
          fontFamily: headingFont,
          fontFamilyFallback: headingFallback,
          fontWeight: FontWeight.w600,
          color: ink,
        );
    final text = base.textTheme;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return base.copyWith(
      scaffoldBackgroundColor: ivory,
      textTheme: text.copyWith(
        headlineSmall: serif(text.headlineSmall),
        titleLarge: serif(text.titleLarge),
        titleMedium: serif(text.titleMedium),
        titleSmall: serif(text.titleSmall),
        bodyMedium: text.bodyMedium?.copyWith(color: ink, height: 1.4),
        bodySmall: text.bodySmall?.copyWith(color: inkSoft, height: 1.35),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: maroon,
          foregroundColor: cream,
          minimumSize: const Size(48, 52),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: maroon,
          minimumSize: const Size(48, 52),
          side: const BorderSide(color: gold, width: 1.4),
          shape: shape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: maroon)),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: cream,
        hintStyle: const TextStyle(color: inkSoft),
        contentPadding: const EdgeInsets.all(16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: gold.withValues(alpha: 0.7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: maroon, width: 1.6),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: maroon,
          selectedForegroundColor: cream,
          foregroundColor: maroon,
          side: const BorderSide(color: gold),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: maroon, linearTrackColor: goldLight),
      dialogTheme: DialogThemeData(
        backgroundColor: cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: gold),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(backgroundColor: maroonDeep, contentTextStyle: TextStyle(color: cream)),
    );
  }

  static Color verdictColor(String verdict) => switch (verdict) {
        'scam' => scam,
        'suspicious' => suspicious,
        _ => safe,
      };
}

/// Maroon silk header with a gold shield emblem and a temple border along the bottom.
class SilkAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SilkAppBar({super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  static const _border = 14.0;

  @override
  Size get preferredSize => Size.fromHeight((subtitle == null ? 60 : 76) + _border);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF85192B), Silk.maroon, Silk.maroonDeep],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: preferredSize.height - _border,
            child: Row(children: [
              if (canPop)
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back, color: Silk.goldLight),
                )
              else
                const Padding(padding: EdgeInsets.only(left: 14, right: 10), child: ShieldEmblem(size: 44)),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title,
                        maxLines: 1,
                        style: Silk.heading(subtitle == null ? 21 : 24, color: Silk.cream, weight: FontWeight.w700)),
                  ),
                  if (subtitle != null)
                    Text(subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Silk.goldLight, fontSize: 12, letterSpacing: 0.3)),
                ]),
              ),
              ...actions,
              const SizedBox(width: 6),
            ]),
          ),
        ),
      ),
      const SizedBox(height: _border, width: double.infinity, child: CustomPaint(painter: TempleBorderPainter())),
    ]);
  }
}

/// A gold shield inside a double gold ring.
class ShieldEmblem extends StatelessWidget {
  const ShieldEmblem({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [Silk.goldLight, Silk.gold, Color(0xFF9C7A2E)]),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Silk.maroonDeep,
          border: Border.all(color: Silk.goldLight.withValues(alpha: 0.6), width: 1),
        ),
        child: Icon(Icons.shield, color: Silk.gold, size: size * 0.52),
      ),
    );
  }
}

/// Saree-border ("pettu") motif: a maroon band, a gold zari line and a row of
/// small gold temple triangles with dots between them.
class TempleBorderPainter extends CustomPainter {
  const TempleBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final band = Paint()..color = Silk.maroonDeep;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 4), band);
    final gold = Paint()..color = Silk.gold;
    canvas.drawRect(Rect.fromLTWH(0, 4, size.width, 1.6), gold);
    const w = 14.0, h = 7.0, top = 5.6;
    final n = (size.width / w).ceil();
    final tri = Paint()..color = Silk.gold;
    final dot = Paint()..color = Silk.maroon;
    for (var i = 0; i < n; i++) {
      final x = i * w;
      final path = Path()
        ..moveTo(x + 1, top)
        ..lineTo(x + w - 1, top)
        ..lineTo(x + w / 2, top + h)
        ..close();
      canvas.drawPath(path, tri);
      canvas.drawCircle(Offset(x + w / 2, top + 2.2), 1.1, dot);
      canvas.drawCircle(Offset(x + w, top + h - 0.6), 1.0, gold);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cream card with a fine gold edge and a soft maroon-tinted shadow.
class OrnateCard extends StatelessWidget {
  const OrnateCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.margin});
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Silk.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Silk.gold.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(color: Silk.maroon.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: child,
    );
  }
}

/// ◆ Section title ───────
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(children: [
        Transform.rotate(angle: math.pi / 4, child: Container(width: 7, height: 7, color: Silk.gold)),
        const SizedBox(width: 10),
        Text(text, style: Silk.heading(16, color: Silk.maroon)),
        const SizedBox(width: 10),
        Expanded(child: Container(height: 1, color: Silk.gold.withValues(alpha: 0.5))),
      ]),
    );
  }
}

/// Round maroon medallion with a gold ring, used for the main actions.
class Medallion extends StatelessWidget {
  const Medallion({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(children: [
            Container(
              width: 62,
              height: 62,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [Silk.goldLight, Silk.gold, Color(0xFF9C7A2E)]),
                boxShadow: [BoxShadow(color: Silk.maroon.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF85192B), Silk.maroonDeep],
                  ),
                ),
                child: Icon(icon, color: Silk.goldLight, size: 28),
              ),
            ),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(color: Silk.maroon, fontWeight: FontWeight.w600, fontSize: 13, height: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// Verdict banner: rich gradient in the verdict colour, gold hairline, and an
/// optional circular risk gauge.
class VerdictBanner extends StatelessWidget {
  const VerdictBanner({super.key, required this.color, required this.icon, required this.message, this.risk});
  final Color color;
  final IconData icon;
  final String message;
  final double? risk;

  @override
  Widget build(BuildContext context) {
    final dark = Color.lerp(color, Colors.black, 0.35)!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, dark]),
        border: Border.all(color: Silk.gold, width: 1.2),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Silk.cream.withValues(alpha: 0.15),
            border: Border.all(color: Silk.goldLight.withValues(alpha: 0.8)),
          ),
          child: Icon(icon, color: Silk.cream, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(message, style: Silk.heading(17, color: Silk.cream))),
        if (risk != null) ...[
          const SizedBox(width: 12),
          RiskGauge(risk: risk!),
        ],
      ]),
    );
  }
}

class RiskGauge extends StatelessWidget {
  const RiskGauge({super.key, required this.risk, this.size = 72});
  final double risk;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GaugePainter(risk.clamp(0, 1).toDouble()),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${(risk * 100).round()}%', style: Silk.heading(18, color: Silk.cream, weight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(5);
    const start = math.pi * 0.75, sweep = math.pi * 1.5;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = Silk.cream.withValues(alpha: 0.22);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(colors: [Silk.goldLight, Silk.gold, Silk.goldLight]).createShader(rect);
    canvas.drawArc(r, start, sweep, false, track);
    canvas.drawArc(r, start, sweep * value, false, arc);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value;
}

/// A reason line with a diamond bullet in the verdict colour.
class ReasonLine extends StatelessWidget {
  const ReasonLine({super.key, required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 3, right: 12),
          child: icon != null
              ? Icon(icon, size: 18, color: color)
              : Transform.rotate(
                  angle: math.pi / 4,
                  child: Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: color, border: Border.all(color: Silk.gold)),
                  ),
                ),
        ),
        Expanded(child: Text(text)),
      ]),
    );
  }
}

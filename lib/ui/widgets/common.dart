import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';

/// Scales its child down slightly while pressed and gives a light haptic
/// tick on tap: the tactile feel of modern native apps.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.97, this.haptic = true});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Black (or light grey, when [secondary]) pill button with a loading state.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.secondary = false,
    this.leading,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool secondary;

  /// Widget shown before the label (e.g. the Google logo).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final bg = secondary ? AppColors.surface : AppColors.ink;
    final fg = secondary ? AppColors.ink : Colors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 60,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: enabled || loading ? bg : (secondary ? AppColors.surface : AppColors.inkSoft),
            borderRadius: BorderRadius.circular(99),
            boxShadow: secondary || !enabled ? null : AppShadows.lifted,
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: a, child: c)),
            child: loading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
                  )
                : Row(
                    key: const ValueKey('label'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (leading != null) ...[leading!, const SizedBox(width: 12)],
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            color: fg,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 20, color: fg)],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Primary action pinned to the bottom of the screen, above the keyboard,
/// with a hairline separator.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child, this.footnote});
  final Widget child;
  final String? footnote;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.canvas,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                child,
                if (footnote != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    footnote!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

/// White card with layered soft shadow instead of a border.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.canvas,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        boxShadow: color == null ? AppShadows.soft : null,
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(onTap: onTap, scale: 0.98, child: card);
  }
}

/// Segmented progress + "Step 2 / 3" pill, big headline and subtitle.
class StepHeader extends StatelessWidget {
  const StepHeader({
    super.key,
    required this.step,
    required this.total,
    required this.title,
    required this.subtitle,
  });

  final int step;
  final int total;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(99)),
              child: Text(
                'Step $step / $total',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            for (var i = 1; i <= total; i++) ...[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: i < step ? 1 : 0, end: i <= step ? 1 : 0),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 5),
                  ),
                ),
              ),
              if (i < total) const SizedBox(width: 5),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Text(title, style: theme.textTheme.headlineMedium)
            .animate()
            .fadeIn(duration: 350.ms)
            .slideY(begin: 0.25, curve: Curves.easeOutCubic),
        const SizedBox(height: 8),
        Text(subtitle, style: theme.textTheme.bodyLarge)
            .animate()
            .fadeIn(delay: 80.ms, duration: 350.ms)
            .slideY(begin: 0.25, curve: Curves.easeOutCubic),
      ],
    );
  }
}

/// A text field whose controller follows a BLoC value. Typing dispatches via
/// [onChanged]; external changes (e.g. a form reset) are pushed back into
/// the controller while the field is not focused.
class SyncedTextField extends StatefulWidget {
  const SyncedTextField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.errorText,
    this.icon,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.onSubmitted,
    this.suffix,
    this.fillColor,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? label;
  final String? hint;
  final String? errorText;
  final IconData? icon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  /// Overrides the theme fill, e.g. white when the field sits on a grey page.
  final Color? fillColor;

  @override
  State<SyncedTextField> createState() => _SyncedTextFieldState();
}

class _SyncedTextFieldState extends State<SyncedTextField> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(covariant SyncedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Never fight the user's typing: only adopt external values (e.g. a form
    // reset) while the field is not being edited.
    if (!_focus.hasFocus && widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final field = TextField(
      controller: _controller,
      focusNode: _focus,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      maxLength: widget.maxLength,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      cursorColor: AppColors.ink,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        errorText: widget.errorText,
        counterText: '',
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
        suffixIcon: widget.suffix,
        fillColor: widget.fillColor,
        alignLabelWithHint: true,
      ),
    );
    if (widget.label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label!, style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        field,
      ],
    );
  }
}

/// Circular avatar from a network photo with a solid initials fallback.
class OwnerAvatar extends StatelessWidget {
  const OwnerAvatar({super.key, required this.name, this.photoUrl, this.radius = 18, this.tile});

  final String name;
  final String? photoUrl;
  final double radius;
  final Tile? tile;

  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    return words.isEmpty ? '?' : words.map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final t = tile ?? AppColors.lavender;
    return CircleAvatar(
      radius: radius,
      backgroundColor: t.bg,
      foregroundImage: photoUrl == null ? null : NetworkImage(photoUrl!),
      child: Text(
        initials(name),
        style: TextStyle(color: t.fg, fontWeight: FontWeight.w800, fontSize: radius * 0.7),
      ),
    );
  }
}

/// Small solid pill: severity, category, status.
class TagPill extends StatelessWidget {
  const TagPill({super.key, required this.label, required this.tile, this.icon, this.dense = false});

  final String label;
  final Tile tile;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 11, vertical: dense ? 3 : 6),
        decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: dense ? 12 : 14, color: tile.fg), const SizedBox(width: 4)],
            Text(
              label,
              style: TextStyle(color: tile.fg, fontWeight: FontWeight.w700, fontSize: dense ? 11 : 12),
            ),
          ],
        ),
      );
}

/// Inline, animated banner for errors / info on a solid tint.
class InlineBanner extends StatelessWidget {
  const InlineBanner({super.key, required this.message, this.isError = true, this.icon});

  final String? message;
  final bool isError;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tile = isError ? AppColors.rose : AppColors.sky;
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: tile.bg, borderRadius: BorderRadius.circular(18)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon ?? (isError ? Icons.error_rounded : Icons.info_rounded), color: tile.fg, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message!,
                      style: TextStyle(color: tile.fg, height: 1.35, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 250.ms).shake(hz: 3, offset: const Offset(4, 0), duration: 350.ms),
    );
  }
}

/// Square black app mark.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(size * 0.32)),
        child: Icon(Icons.forum_rounded, color: Colors.white, size: size * 0.5),
      );
}

/// The multicolour Google "G", drawn so no image asset is needed.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, s - stroke, s - stroke);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = math.pi / 180;
    canvas
      ..drawArc(rect, -40 * deg, -100 * deg, false, p(const Color(0xFFEA4335)))
      ..drawArc(rect, -140 * deg, -90 * deg, false, p(const Color(0xFFFBBC05)))
      ..drawArc(rect, 130 * deg, -100 * deg, false, p(const Color(0xFF34A853)))
      ..drawArc(rect, 30 * deg, -30 * deg, false, p(const Color(0xFF4285F4)))
      ..drawLine(
        Offset(s * 0.52, s / 2),
        Offset(s - stroke / 2, s / 2),
        p(const Color(0xFF4285F4))..strokeCap = StrokeCap.square,
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Section title used on the dashboard / detail screens.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Round 40px icon button on a solid grey disc.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.tooltip, this.tile});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Tile? tile;

  @override
  Widget build(BuildContext context) {
    final button = Pressable(
      onTap: onTap,
      scale: 0.9,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: tile?.bg ?? AppColors.surface, shape: BoxShape.circle),
        child: Icon(icon, size: 20, color: tile?.fg ?? AppColors.ink),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// "5m ago", "3h ago", "2d ago", or a date.
String timeAgo(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${months[t.month - 1]}';
}

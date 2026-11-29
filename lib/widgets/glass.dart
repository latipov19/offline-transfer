import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

// Performance model:
//  * The aurora is static and painted once into its own layer.
//  * Cards are "fake glass" (translucent fill + rim light, no blur): over a
//    smooth aurora a backdrop blur would look the same at a fraction of the cost.
//  * Real BackdropFilter is used only where content actually scrolls beneath
//    (top bar after scrolling) and for transient overlays (dialogs, toasts).
//  * Nothing animates while idle; animations run only on interaction/state change.

/// Static aurora backdrop.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ColoredBox(
      color: c.base,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              isComplex: true,
              painter: _AuroraPainter(c.aurora, c.auroraStrength),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter(this.colors, this.strength);

  final List<Color> colors;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final span = math.max(w, h);
    void blob(double x, double y, double radius, Color color, double alpha) {
      final center = Offset(w * x, h * y);
      final r = span * radius;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            r,
            [
              color.withValues(alpha: alpha),
              color.withValues(alpha: alpha * 0.38),
              color.withValues(alpha: 0),
            ],
            const [0, 0.52, 1],
          ),
      );
    }

    blob(0.04, 0.0, 0.62, colors[0], strength);
    blob(1.0, 0.24, 0.52, colors[1], strength * 0.85);
    blob(0.1, 0.78, 0.56, colors[2], strength * 0.5);
    blob(0.95, 1.02, 0.5, colors[3], strength * 0.45);
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.strength != strength || !_sameColors(old.colors, colors);

  static bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Paints a liquid-glass surface: translucent body, top sheen and a rim that
/// catches light at the top-left and, faintly, the bottom-right edge.
class GlassPainter extends CustomPainter {
  const GlassPainter({
    required this.radius,
    required this.fill,
    required this.rimLight,
    required this.rimShade,
    this.gradient,
    this.shadowColor,
    this.elevation = 0,
  });

  final double radius;
  final Color fill;
  final Color rimLight;
  final Color rimShade;
  final Gradient? gradient;
  final Color? shadowColor;
  final double elevation;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = math.min(radius, size.shortestSide / 2);
    final shape = ui.RSuperellipse.fromRectAndRadius(rect, Radius.circular(r));
    final shadow = shadowColor;
    if (elevation > 0 && shadow != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect.deflate(elevation * 0.35).shift(Offset(0, elevation * 0.55)),
          Radius.circular(r),
        ),
        Paint()
          ..color = shadow
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, elevation),
      );
    }
    final body = Paint();
    if (gradient != null) {
      body.shader = gradient!.createShader(rect);
    } else {
      body.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [fill, fill.withValues(alpha: fill.a * 0.72)],
      ).createShader(rect);
    }
    canvas.drawRSuperellipse(shape, body);
    canvas.drawRSuperellipse(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -0.1),
          colors: [
            rimLight.withValues(alpha: rimLight.a * 0.16),
            rimLight.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    canvas.drawRSuperellipse(
      ui.RSuperellipse.fromRectAndRadius(
        rect.deflate(0.5),
        Radius.circular(math.max(0, r - 0.5)),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            rimLight,
            rimShade,
            rimShade,
            rimLight.withValues(alpha: rimLight.a * 0.5),
          ],
          stops: const [0, 0.4, 0.72, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(GlassPainter old) =>
      old.radius != radius ||
      old.fill != fill ||
      old.rimLight != rimLight ||
      old.rimShade != rimShade ||
      old.gradient != gradient ||
      old.shadowColor != shadowColor ||
      old.elevation != elevation;
}

/// Scale-down press feedback with a light haptic, like iOS controls.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.97,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _scale = Tween<double>(begin: 1, end: widget.scale)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeOutBack,
        ),
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down() {
    if (widget.onTap != null) _controller.forward();
  }

  void _up() => _controller.reverse();

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down(),
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: enabled
            ? () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              }
            : null,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}

/// A translucent card.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 26,
    this.onTap,
    this.strong = false,
    this.tint,
    this.gradient,
    this.elevation = 0,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final bool strong;
  final Color? tint;
  final Gradient? gradient;
  final double elevation;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final base = strong ? c.glassStrong : c.glass;
    final fill = tint == null
        ? base
        : Color.alphaBlend(tint!.withValues(alpha: c.isDark ? 0.18 : 0.14), base);
    Widget surface = CustomPaint(
      painter: GlassPainter(
        radius: radius,
        fill: fill,
        rimLight: c.rimLight,
        rimShade: c.rimShade,
        gradient: gradient,
        shadowColor: c.shadow,
        elevation: elevation,
      ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap != null) {
      surface = Pressable(onTap: onTap, semanticLabel: semanticLabel, child: surface);
    }
    return surface;
  }
}

enum GlassButtonKind { primary, secondary, destructive }

/// Capsule button. Primary uses the brand gradient with a soft coloured glow.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.kind = GlassButtonKind.primary,
    this.loading = false,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final GlassButtonKind kind;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final enabled = onPressed != null && !loading;
    final primary = kind == GlassButtonKind.primary;
    final foreground = switch (kind) {
      GlassButtonKind.primary => Colors.white,
      GlassButtonKind.secondary => c.label,
      GlassButtonKind.destructive => c.danger,
    };
    final fill = switch (kind) {
      GlassButtonKind.destructive => Color.alphaBlend(
        c.danger.withValues(alpha: c.isDark ? 0.16 : 0.1),
        c.glass,
      ),
      _ => c.glassStrong,
    };
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          Spinner(color: foreground)
        else if (icon != null)
          Icon(icon, size: 20, color: foreground),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppText.headline.copyWith(color: foreground),
          ),
        ),
      ],
    );
    final surface = CustomPaint(
      painter: GlassPainter(
        radius: 28,
        fill: fill,
        rimLight: primary ? Colors.white.withValues(alpha: 0.55) : c.rimLight,
        rimShade: primary ? Colors.white.withValues(alpha: 0.08) : c.rimShade,
        gradient: primary ? c.brandGradient : null,
        shadowColor: primary && enabled ? c.brand[1].withValues(alpha: 0.45) : null,
        elevation: primary && enabled ? 16 : 0,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Center(widthFactor: expand ? null : 1, child: content),
        ),
      ),
    );
    return Pressable(
      onTap: enabled ? onPressed : null,
      semanticLabel: label,
      child: Opacity(opacity: enabled ? 1 : 0.45, child: surface),
    );
  }
}

/// Circular glass icon button (navigation chrome).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.size = 44,
    this.color,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onPressed,
        scale: 0.9,
        semanticLabel: tooltip,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: GlassPainter(
              radius: size / 2,
              fill: c.glassStrong,
              rimLight: c.rimLight,
              rimShade: c.rimShade,
            ),
            child: Icon(icon, size: size * 0.45, color: color ?? c.label),
          ),
        ),
      ),
    );
  }
}

/// Platform activity indicator that stays still when animations are disabled.
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.color, this.radius = 9});

  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) => CupertinoActivityIndicator(
    color: color ?? context.palette.secondaryLabel,
    radius: radius,
    animating: !MediaQuery.disableAnimationsOf(context),
  );
}

/// Page scaffold with an iOS large title and a bar that turns into blurred
/// glass only once content scrolls underneath it.
class GlassPage extends StatefulWidget {
  const GlassPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.largeTitle = true,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 24),
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? leading;
  final List<Widget> actions;
  final bool largeTitle;

  /// Pinned controls at the bottom (e.g. primary actions).
  final Widget? bottom;
  final EdgeInsets padding;

  @override
  State<GlassPage> createState() => _GlassPageState();
}

class _GlassPageState extends State<GlassPage> {
  static const double _barHeight = 56;
  final _scrolled = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final t = (notification.metrics.pixels / 48).clamp(0.0, 1.0);
    if ((t - _scrolled.value).abs() > 0.02 || (t != _scrolled.value && (t == 0 || t == 1))) {
      _scrolled.value = t;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final media = MediaQuery.of(context);
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final leading = widget.leading ??
        (canPop
            ? GlassIconButton(
                icon: CupertinoIcons.chevron_back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              )
            : null);
    return Scaffold(
      backgroundColor: c.base,
      body: AuroraBackground(
        child: Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: PageContent(
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: SizedBox(height: media.padding.top + _barHeight),
                    ),
                    if (widget.largeTitle)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          2,
                          22,
                          widget.subtitle == null ? 18 : 4,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            widget.title,
                            style: AppText.largeTitle.copyWith(color: c.label),
                          ),
                        ),
                      ),
                    if (widget.subtitle != null)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            widget.subtitle!,
                            style: AppText.subhead.copyWith(color: c.secondaryLabel),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: widget.padding,
                      sliver: SliverList.list(children: widget.children),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: media.padding.bottom + (widget.bottom == null ? 8 : 120),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<double>(
                valueListenable: _scrolled,
                builder: (context, t, _) => _GlassBar(
                  title: widget.title,
                  titleOpacity: widget.largeTitle ? t : 1,
                  progress: t,
                  leading: leading,
                  actions: widget.actions,
                  topInset: media.padding.top,
                  height: _barHeight,
                ),
              ),
            ),
            if (widget.bottom != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _BottomDock(child: widget.bottom!),
              ),
          ],
        ),
      ),
    );
  }
}

class _GlassBar extends StatelessWidget {
  const _GlassBar({
    required this.title,
    required this.titleOpacity,
    required this.progress,
    required this.leading,
    required this.actions,
    required this.topInset,
    required this.height,
  });

  final String title;
  final double titleOpacity;
  final double progress;
  final Widget? leading;
  final List<Widget> actions;
  final double topInset;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: c.barTint.withValues(alpha: c.barTint.a * progress),
        border: Border(
          bottom: BorderSide(
            color: c.separator.withValues(alpha: c.separator.a * progress),
            width: 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, topInset, 12, 0),
        child: SizedBox(
          height: height,
          child: NavigationToolbar(
            // The toolbar forces full height on its slots; centre the round buttons.
            leading: leading == null ? null : Center(widthFactor: 1, child: leading),
            middle: Opacity(
              opacity: titleOpacity,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.headline.copyWith(color: c.label),
              ),
            ),
            trailing: actions.isEmpty
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Center(widthFactor: 1, child: actions[i]),
                      ],
                    ],
                  ),
            middleSpacing: 12,
          ),
        ),
      ),
    );
    // No content underneath yet: skip the blur entirely.
    if (progress <= 0.02) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: bar,
      ),
    );
  }
}

/// Bottom action area: a cheap gradient scrim instead of a blur.
class _BottomDock extends StatelessWidget {
  const _BottomDock({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.base.withValues(alpha: 0), c.base.withValues(alpha: 0.92)],
          stops: const [0, 0.45],
        ),
      ),
      child: SafeArea(
        top: false,
        child: PageContent(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// iOS inset-grouped list on glass.
class GlassSection extends StatelessWidget {
  const GlassSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
    this.dividerIndent = 16,
  });

  final String? header;
  final String? footer;
  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: Text(
              header!,
              style: AppText.footnote.copyWith(
                color: c.secondaryLabel,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        Glass(
          padding: EdgeInsets.zero,
          radius: 24,
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(24),
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: EdgeInsets.only(left: dividerIndent),
                      child: SizedBox(
                        height: 0.5,
                        width: double.infinity,
                        child: ColoredBox(color: c.separator),
                      ),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Text(
              footer!,
              style: AppText.footnote.copyWith(color: c.secondaryLabel),
            ),
          ),
      ],
    );
  }
}

/// A row inside [GlassSection], with a pressed highlight instead of a ripple.
class GlassRow extends StatefulWidget {
  const GlassRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.titleColor,
    this.titleMaxLines = 1,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final Color? titleColor;
  final int titleMaxLines;

  @override
  State<GlassRow> createState() => _GlassRowState();
}

class _GlassRowState extends State<GlassRow> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || value == _pressed) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    maxLines: widget.titleMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(color: widget.titleColor ?? c.label),
                  ),
                  if (widget.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.footnote.copyWith(color: c.secondaryLabel),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.trailing != null) ...[const SizedBox(width: 10), widget.trailing!],
            if (widget.chevron) ...[
              const SizedBox(width: 6),
              Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
            ],
          ],
        ),
      ),
    );
    if (widget.onTap == null) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap!();
        },
        child: ColoredBox(
          color: _pressed ? c.glassStrong : Colors.transparent,
          child: row,
        ),
      ),
    );
  }
}

/// Settings-style coloured icon tile.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color, this.size = 30});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, 0.18)!, color],
      ),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * 0.3)),
    ),
    child: SizedBox.square(
      dimension: size,
      child: Icon(icon, color: Colors.white, size: size * 0.6),
    ),
  );
}

/// Sliding segmented control.
class GlassSegmented<T> extends StatelessWidget {
  const GlassSegmented({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<(T value, String label, IconData? icon)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final count = segments.length;
    final index = math.max(0, segments.indexWhere((s) => s.$1 == value));
    final height = MediaQuery.textScalerOf(context).scale(40).clamp(40.0, 64.0);
    final alignX = count == 1 ? 0.0 : -1 + 2 * index / (count - 1);
    return Glass(
      padding: const EdgeInsets.all(4),
      radius: 22,
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: Alignment(alignX, 0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                heightFactor: 1,
                child: CustomPaint(
                  painter: GlassPainter(
                    radius: 18,
                    fill: c.isDark ? const Color(0x38FFFFFF) : Colors.white,
                    rimLight: c.rimLight,
                    rimShade: c.rimShade,
                    shadowColor: c.shadow,
                    elevation: 6,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final segment in segments)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: segment.$1 == value,
                      label: segment.$2,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (segment.$1 == value) return;
                          HapticFeedback.selectionClick();
                          onChanged(segment.$1);
                        },
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (segment.$3 != null) ...[
                                    Icon(segment.$3, size: 16, color: c.label),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    segment.$2,
                                    style: AppText.subhead.copyWith(
                                      color: c.label,
                                      fontWeight: segment.$1 == value
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular progress with a brand-gradient arc; eases between updates.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    this.size = 220,
    this.stroke = 14,
    this.child,
  });

  final double progress;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final target = progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: target),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => CustomPaint(
            painter: _RingPainter(
              value: value,
              stroke: stroke,
              track: c.isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000),
              colors: c.brand,
            ),
            child: child,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.stroke,
    required this.track,
    required this.colors,
  });

  final double value;
  final double stroke;
  final Color track;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (value <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * value;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [...colors, colors.first],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
    final end = center +
        Offset(math.cos(-math.pi / 2 + sweep), math.sin(-math.pi / 2 + sweep)) * radius;
    canvas.drawCircle(end, stroke * 0.22, Paint()..color = Colors.white.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.track != track || old.stroke != stroke;
}

/// Small status capsule.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: color.withValues(alpha: 0.14),
      shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.3), width: 0.5)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Expanding rings for waiting states. Animates only while [active].
class PulseHalo extends StatefulWidget {
  const PulseHalo({
    super.key,
    required this.child,
    required this.color,
    this.size = 180,
    this.active = true,
  });

  final Widget child;
  final Color color;
  final double size;
  final bool active;

  @override
  State<PulseHalo> createState() => _PulseHaloState();
}

class _PulseHaloState extends State<PulseHalo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  void _sync() {
    final animate = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PulseHalo oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: CustomPaint(
        painter: _HaloPainter(_controller, widget.color),
        child: Center(child: widget.child),
      ),
    ),
  );
}

class _HaloPainter extends CustomPainter {
  _HaloPainter(this.animation, this.color) : super(repaint: animation);

  final Animation<double> animation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;
    final minRadius = maxRadius * 0.42;
    for (var i = 0; i < 3; i++) {
      final phase = (animation.value + i / 3) % 1.0;
      final radius = minRadius + (maxRadius - minRadius) * phase;
      final alpha = (1 - phase) * 0.32;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.color != color;
}

/// Constrains content on tablets without fixing its height on small phones.
class PageContent extends StatelessWidget {
  const PageContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: child,
    ),
  );
}

/// The app icon, used as the brand mark.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 44, this.heroTag});

  final double size;

  /// When set, the logo flies between screens (intro → home header).
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final logo = LayoutBuilder(
      builder: (context, constraints) {
        // During a Hero flight the box is resized; follow it.
        final side = constraints.hasBoundedWidth ? constraints.maxWidth : size;
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(side * 0.24)),
            shadows: [
              BoxShadow(
                color: context.palette.brand[1].withValues(alpha: 0.35),
                blurRadius: side * 0.35,
                offset: Offset(0, side * 0.12),
              ),
            ],
          ),
          // Decoded once at full resolution so it stays crisp at every size.
          child: Image.asset(
            'assets/images/app_logo.png',
            width: side,
            height: side,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'Offline Transfer',
          ),
        );
      },
    );
    final sized = SizedBox.square(dimension: size, child: logo);
    return heroTag == null ? sized : Hero(tag: heroTag!, child: sized);
  }
}

// ── Dialogs & toasts ──────────────────────────────────────────────────────

class GlassDialogAction<T> {
  const GlassDialogAction({
    required this.label,
    this.value,
    this.isDefault = false,
    this.isDestructive = false,
  });

  final String label;
  final T? value;
  final bool isDefault;
  final bool isDestructive;
}

/// iOS-style alert on frosted glass.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  required List<GlassDialogAction<T>> actions,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.3),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => _GlassAlert<T>(
      title: title,
      message: message,
      actions: actions,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 1.08, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _GlassAlert<T> extends StatelessWidget {
  const _GlassAlert({required this.title, required this.message, required this.actions});

  final String title;
  final String? message;
  final List<GlassDialogAction<T>> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final panel = c.isDark ? const Color(0xD9202026) : const Color(0xE6F7F7FA);
    Widget action(GlassDialogAction<T> a) => _DialogButton(
      label: a.label,
      color: a.isDestructive ? c.danger : c.accent,
      bold: a.isDefault,
      onTap: () => Navigator.of(context).pop(a.value),
    );
    final horizontal = actions.length == 2;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Material(
            type: MaterialType.transparency,
            child: ClipRSuperellipse(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: ColoredBox(
                  color: panel,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                        child: Column(
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppText.headline.copyWith(color: c.label),
                            ),
                            if (message != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                message!,
                                textAlign: TextAlign.center,
                                style: AppText.footnote.copyWith(color: c.secondaryLabel),
                              ),
                            ],
                          ],
                        ),
                      ),
                      SizedBox(height: 0.5, child: ColoredBox(color: c.separator)),
                      if (horizontal)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: action(actions[0])),
                              SizedBox(width: 0.5, child: ColoredBox(color: c.separator)),
                              Expanded(child: action(actions[1])),
                            ],
                          ),
                        )
                      else
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) SizedBox(height: 0.5, child: ColoredBox(color: c.separator)),
                          action(actions[i]),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatefulWidget {
  const _DialogButton({
    required this.label,
    required this.color,
    required this.bold,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool bold;
  final VoidCallback onTap;

  @override
  State<_DialogButton> createState() => _DialogButtonState();
}

class _DialogButtonState extends State<_DialogButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: ColoredBox(
        color: _pressed ? context.palette.glassStrong : Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(
                  color: widget.color,
                  fontWeight: widget.bold ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

OverlayEntry? _activeToast;

/// Brief frosted notification at the top of the screen.
void showGlassToast(
  BuildContext context,
  String message, {
  IconData icon = CupertinoIcons.info_circle_fill,
  Color? color,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _activeToast?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      icon: icon,
      color: color,
      onDone: () {
        if (identical(_activeToast, entry)) _activeToast = null;
        if (entry.mounted) entry.remove();
      },
    ),
  );
  _activeToast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.message,
    required this.icon,
    required this.color,
    required this.onDone,
  });

  final String message;
  final IconData icon;
  final Color? color;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 220),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2600), () async {
      if (!mounted) return;
      await _controller.reverse();
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 16,
      right: 16,
      child: Center(
        child: FadeTransition(
          opacity: _controller,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.6),
              end: Offset.zero,
            ).animate(curved),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                type: MaterialType.transparency,
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: ColoredBox(
                      color: c.isDark ? const Color(0xCC26262C) : const Color(0xE6FFFFFF),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(widget.icon, size: 20, color: widget.color ?? c.accent),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.message,
                                style: AppText.subhead.copyWith(
                                  color: c.label,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

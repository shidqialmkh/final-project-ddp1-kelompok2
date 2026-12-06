import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Returns true when the OS / platform has requested Reduced Motion.
bool pinotReducedMotion(BuildContext context) {
  return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Smooth, organic page transition (fade + subtle upward slide) that respects
/// Reduced Motion accessibility settings.
PageRoute<T> pinotPageRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (pinotReducedMotion(context)) {
        return FadeTransition(opacity: animation, child: child);
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Smooth, organic levitation/bobbing wrapper (Finote / Apple floating pill feel).
/// Isolated with RepaintBoundary so it stays silky smooth with minimal GPU cost.
class PinotFloatingLevitation extends StatefulWidget {
  final Widget child;
  final double amplitude;
  final Duration duration;
  final double phaseOffset;

  const PinotFloatingLevitation({
    super.key,
    required this.child,
    this.amplitude = 4.5,
    this.duration = const Duration(milliseconds: 3800),
    this.phaseOffset = 0.0,
  });

  @override
  State<PinotFloatingLevitation> createState() =>
      _PinotFloatingLevitationState();
}

class _PinotFloatingLevitationState extends State<PinotFloatingLevitation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (pinotReducedMotion(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final dy =
              math.sin((_ctrl.value * math.pi * 2) + widget.phaseOffset) *
              widget.amplitude;
          return Transform.translate(offset: Offset(0, dy), child: child);
        },
        child: widget.child,
      ),
    );
  }
}

/// Lightweight GPU-only staggered entrance animation (runs once, idle = 0% CPU).
class PinotStaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration stepDelay;
  final Duration duration;

  const PinotStaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.stepDelay = const Duration(milliseconds: 42),
    this.duration = const Duration(milliseconds: 300),
  });

  @override
  State<PinotStaggeredEntrance> createState() => _PinotStaggeredEntranceState();
}

class _PinotStaggeredEntranceState extends State<PinotStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(curved);

    final delayMs = (widget.index * widget.stepDelay.inMilliseconds).clamp(
      0,
      260,
    );
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (pinotReducedMotion(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Subtle elastic press-bounce wrapper for tactile buttons & chips.
class PinotBounceTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const PinotBounceTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
  });

  @override
  State<PinotBounceTap> createState() => _PinotBounceTapState();
}

class _PinotBounceTapState extends State<PinotBounceTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = pinotReducedMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: (!reduced && _pressed) ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Floating "+Rp 50rb" / "-Rp 25rb" micro-burst badge that rises and fades out.
void showPinotFloatingPop(
  BuildContext context, {
  required String label,
  required Color accent,
  IconData? icon,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!overlay.mounted) return;
    late OverlayEntry entry;
    void safeRemove() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (entry.mounted) {
          try {
            entry.remove();
          } catch (_) {}
        }
      });
    }

    entry = OverlayEntry(
      builder: (ctx) {
        final screenH = MediaQuery.maybeSizeOf(ctx)?.height ?? 700;
        return Positioned(
          left: 0,
          right: 0,
          top: screenH * 0.28,
          child: _FloatingPopOverlay(
            label: label,
            accent: accent,
            icon: icon,
            onDone: safeRemove,
          ),
        );
      },
    );
    overlay.insert(entry);
  });
}

class _FloatingPopOverlay extends StatefulWidget {
  final String label;
  final Color accent;
  final IconData? icon;
  final VoidCallback onDone;

  const _FloatingPopOverlay({
    required this.label,
    required this.accent,
    this.icon,
    required this.onDone,
  });

  @override
  State<_FloatingPopOverlay> createState() => _FloatingPopOverlayState();
}

class _FloatingPopOverlayState extends State<_FloatingPopOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final t = _ctrl.value;
          final rise = Curves.easeOutCubic.transform(t) * -64.0;
          final opacity = t < 0.2
              ? (t / 0.2)
              : (t > 0.65 ? (1.0 - (t - 0.65) / 0.35) : 1.0);
          final scale =
              0.92 +
              (0.08 * Curves.easeOutCubic.transform(t.clamp(0.0, 1.0)));

          return Center(
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, rise),
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          );
        },
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: widget.accent.withValues(alpha: 0.65),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.accent.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 15, color: widget.accent),
                  const SizedBox(width: 6),
                ],
                Text(
                  widget.label,
                  style: GoogleFonts.sourceCodePro(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtle hover lift & tactile focus wrapper for desktop/web cards and chips.
class PinotHoverCard extends StatefulWidget {
  final Widget child;
  final double liftY;
  final double hoverScale;

  const PinotHoverCard({
    super.key,
    required this.child,
    this.liftY = -2.0,
    this.hoverScale = 1.006,
  });

  @override
  State<PinotHoverCard> createState() => _PinotHoverCardState();
}

class _PinotHoverCardState extends State<PinotHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = pinotReducedMotion(context);
    final active = _hovered && !reduced;
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0.0, active ? widget.liftY : 0.0, 0.0),
        child: widget.child,
      ),
    );
  }
}

/// Horizontal damped elastic shake triggered whenever [trigger] increments.
/// Ideal for boundary limits (e.g. latest month swipe) or failed validation.
class PinotShakeBox extends StatefulWidget {
  final Widget child;
  final int trigger;
  final double distance;

  const PinotShakeBox({
    super.key,
    required this.child,
    required this.trigger,
    this.distance = 9.0,
  });

  @override
  State<PinotShakeBox> createState() => _PinotShakeBoxState();
}

class _PinotShakeBoxState extends State<PinotShakeBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didUpdateWidget(covariant PinotShakeBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger && widget.trigger > 0) {
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (pinotReducedMotion(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value;
        if (t == 0.0 || t == 1.0) return child!;
        final dx =
            math.sin(t * math.pi * 3.0) * math.exp(-t * 3.2) * widget.distance;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Lightweight GPU shimmer placeholder for loading / OCR processing states.
class PinotShimmerSkeleton extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;
  final Color? baseColor;
  final Color? highlightColor;

  const PinotShimmerSkeleton({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 12,
    this.baseColor,
    this.highlightColor,
  });

  @override
  State<PinotShimmerSkeleton> createState() => _PinotShimmerSkeletonState();
}

class _PinotShimmerSkeletonState extends State<PinotShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base =
        widget.baseColor ??
        (isDark ? const Color(0xFF1F2A3C) : const Color(0xFFE6ECF5));
    final hi =
        widget.highlightColor ??
        (isDark ? const Color(0xFF2D3C54) : const Color(0xFFF6F9FF));

    if (pinotReducedMotion(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final slide = (_ctrl.value * 2.4) - 1.2;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment(slide - 0.8, 0),
                end: Alignment(slide + 0.8, 0),
                colors: [base, hi, base],
                stops: const [0.1, 0.5, 0.9],
              ),
            ),
          );
        },
      ),
    );
  }
}

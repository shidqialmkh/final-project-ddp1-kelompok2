import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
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
              0.86 +
              (0.14 * Curves.easeOutBack.transform(t.clamp(0.0, 1.0)));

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

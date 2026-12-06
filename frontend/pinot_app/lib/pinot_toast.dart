import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'cashflow_store.dart';

enum PinotToastTone { info, success, warning, danger }

OverlayEntry? _activePinotToastEntry;
Timer? _activePinotToastTimer;

void dismissPinotToast() {
  _activePinotToastTimer?.cancel();
  _activePinotToastTimer = null;
  final entry = _activePinotToastEntry;
  _activePinotToastEntry = null;
  if (entry != null && entry.mounted) {
    try {
      entry.remove();
    } catch (_) {}
  }
}

/// Modern floating toast with guaranteed auto-dismiss, countdown bar,
/// swipe-to-dismiss, and an optional sleek Undo pill button.
void showPinotToast(
  BuildContext context, {
  required String message,
  String? subtitle,
  PinotToastTone tone = PinotToastTone.info,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 3600),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  if (tone == PinotToastTone.danger && actionLabel == null) {
    CashFlowStore.instance.playSound('error');
  }

  void insertToast() {
    if (!overlay.mounted) return;
    dismissPinotToast();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) {
        final bottomPadding = MediaQuery.maybePaddingOf(ctx)?.bottom ?? 0;
        final viewInsetsBottom =
            MediaQuery.maybeViewInsetsOf(ctx)?.bottom ?? 0;
        final bottomOffset =
            (viewInsetsBottom > 0 ? viewInsetsBottom + 14 : bottomPadding + 84);
        return Positioned(
          left: 16,
          right: 16,
          bottom: bottomOffset,
          child: _PinotToastOverlay(
            message: message,
            subtitle: subtitle,
            tone: tone,
            icon: icon,
            actionLabel: actionLabel,
            onAction: onAction,
            duration: duration,
            onDismiss: () {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_activePinotToastEntry == entry) {
                  dismissPinotToast();
                } else if (entry.mounted) {
                  try {
                    entry.remove();
                  } catch (_) {}
                }
              });
            },
          ),
        );
      },
    );

    _activePinotToastEntry = entry;
    overlay.insert(entry);
    // Hard safety timer so the toast can never get stuck on screen.
    _activePinotToastTimer = Timer(
      duration + const Duration(milliseconds: 450),
      () {
        if (_activePinotToastEntry == entry) {
          dismissPinotToast();
        }
      },
    );
  }

  WidgetsBinding.instance.addPostFrameCallback((_) => insertToast());
}

class _PinotToastOverlay extends StatefulWidget {
  final String message;
  final String? subtitle;
  final PinotToastTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDismiss;

  const _PinotToastOverlay({
    required this.message,
    this.subtitle,
    required this.tone,
    this.icon,
    this.actionLabel,
    this.onAction,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_PinotToastOverlay> createState() => _PinotToastOverlayState();
}

class _PinotToastOverlayState extends State<_PinotToastOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  late final AnimationController _progressCtrl;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 200),
    )..forward();

    _progressCtrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();

    _progressCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _triggerDismiss();
      }
    });
  }

  Future<void> _triggerDismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    try {
      await _enterCtrl.reverse();
    } catch (_) {}
    if (mounted) {
      widget.onDismiss();
    }
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  Color _accentForTone() {
    switch (widget.tone) {
      case PinotToastTone.success:
        return const Color(0xFF34D399);
      case PinotToastTone.warning:
        return const Color(0xFFFBBF24);
      case PinotToastTone.danger:
        return const Color(0xFFF87171);
      case PinotToastTone.info:
        return const Color(0xFF60A5FA);
    }
  }

  IconData _defaultIconForTone() {
    switch (widget.tone) {
      case PinotToastTone.success:
        return Icons.check_circle_rounded;
      case PinotToastTone.warning:
        return Icons.info_rounded;
      case PinotToastTone.danger:
        return Icons.delete_sweep_rounded;
      case PinotToastTone.info:
        return Icons.auto_awesome_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForTone();
    final iconData = widget.icon ?? _defaultIconForTone();

    final curved = CurvedAnimation(
      parent: _enterCtrl,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: _enterCtrl,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.45),
          end: Offset.zero,
        ).animate(curved),
        child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 120) {
                _triggerDismiss();
              }
            },
            child: Material(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF0F172A).withValues(alpha: 0.94),
                          const Color(0xFF1E293B).withValues(alpha: 0.92),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.42),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: PinotColors.darkNavy.withValues(alpha: 0.30),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 11, 10, 10),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.32),
                                  ),
                                ),
                                child: Icon(iconData, size: 18, color: accent),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.message,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        height: 1.25,
                                      ),
                                    ),
                                    if (widget.subtitle != null &&
                                        widget.subtitle!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.instrumentSans(
                                          fontSize: 11,
                                          color: const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (widget.actionLabel != null &&
                                  widget.onAction != null) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.onAction?.call();
                                    _triggerDismiss();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.20),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: accent.withValues(alpha: 0.55),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.undo_rounded,
                                          size: 13.5,
                                          color: accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          widget.actionLabel!,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 4),
                              InkWell(
                                borderRadius: BorderRadius.circular(9),
                                onTap: _triggerDismiss,
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Smooth animated countdown bar so user knows when it auto-dismisses
                        AnimatedBuilder(
                          animation: _progressCtrl,
                          builder: (context, _) {
                            final remaining =
                                (1.0 - _progressCtrl.value).clamp(0.0, 1.0);
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: remaining,
                                child: Container(
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        accent.withValues(alpha: 0.55),
                                        accent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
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

import 'dart:async';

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

/// Clean, compact floating toast with guaranteed auto-dismiss,
/// swipe/tap-to-dismiss, and an optional action pill.
void showPinotToast(
  BuildContext context, {
  required String message,
  String? subtitle,
  PinotToastTone tone = PinotToastTone.info,
  IconData? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 3200),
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
        final bottomOffset = viewInsetsBottom > 0
            ? viewInsetsBottom + 14
            : bottomPadding + 86;
        return Positioned(
          left: 16,
          right: 16,
          bottom: bottomOffset,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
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
            ),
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterCtrl;
  Timer? _autoDismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 170),
    )..forward();

    _autoDismissTimer = Timer(widget.duration, _triggerDismiss);
  }

  Future<void> _triggerDismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoDismissTimer?.cancel();
    try {
      await _enterCtrl.reverse();
    } catch (_) {}
    if (mounted) {
      widget.onDismiss();
    }
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _enterCtrl.dispose();
    if (_activePinotToastTimer != null) {
      _activePinotToastTimer?.cancel();
      _activePinotToastTimer = null;
    }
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
        return Icons.check_rounded;
      case PinotToastTone.warning:
        return Icons.priority_high_rounded;
      case PinotToastTone.danger:
        return Icons.error_outline_rounded;
      case PinotToastTone.info:
        return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForTone();
    final iconData = widget.icon ?? _defaultIconForTone();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final surfaceColor = isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFF111827);

    final hasSubtitle =
        widget.subtitle != null && widget.subtitle!.trim().isNotEmpty;
    final hasAction =
        widget.actionLabel != null && widget.onAction != null;

    final card = Semantics(
      liveRegion: true,
      child: GestureDetector(
        onTap: _triggerDismiss,
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 100) {
            _triggerDismiss();
          }
        },
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              12,
              hasSubtitle ? 10 : 9,
              hasAction ? 8 : 14,
              hasSubtitle ? 10 : 9,
            ),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(iconData, size: 14.5, color: accent),
                ),
                const SizedBox(width: 10),
                Flexible(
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
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      if (hasSubtitle) ...[
                        const SizedBox(height: 1),
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.instrumentSans(
                            fontSize: 11,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasAction) ...[
                  const SizedBox(width: 10),
                  Material(
                    color: accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onAction?.call();
                        _triggerDismiss();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          widget.actionLabel!,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (reduceMotion) return card;

    final curved = CurvedAnimation(
      parent: _enterCtrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.28),
          end: Offset.zero,
        ).animate(curved),
        child: card,
      ),
    );
  }
}

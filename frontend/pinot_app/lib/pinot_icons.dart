import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cashflow_store.dart';

/// Custom crisp vector icons painted on Canvas (2px rounded stroke, fintech style)
/// so PINOT looks modern, cohesive, and professional without emojis or basic glyphs.
enum PinotVectorIcon {
  home,
  cashFlow,
  settings,
  qrisScan,
  arrowDownLeft,
  arrowUpRight,
  plus,
  minus,
  analyticsPie,
  trendChart,
  sparkInsight,
  alertTriangle,
  search,
  calendar,
  trash,
  chevronLeft,
  chevronRight,
  chevronDown,
  close,
  check,
  editPen,
  diningCup,
  transitTrain,
  shoppingBag,
  boltBill,
  lifestylePlay,
  walletIncome,
  briefcaseWork,
  customTag,
  logout,
}

class PinotIcon extends StatelessWidget {
  final PinotVectorIcon icon;
  final double size;
  final Color? color;
  final double strokeWidth;

  const PinotIcon(
    this.icon, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.9,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PinotVectorIconPainter(
          icon: icon,
          color: color ?? PinotPalette.of(context).textPrimary,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

/// Polished rounded icon container with soft duotone background and subtle inner border.
class PinotIconBadge extends StatelessWidget {
  final PinotVectorIcon icon;
  final Color iconColor;
  final Color backgroundColor;
  final double boxSize;
  final double iconSize;
  final double radius;

  const PinotIconBadge({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    this.boxSize = 40,
    this.iconSize = 19,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: boxSize,
      height: boxSize,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: iconColor.withValues(alpha: 0.14), width: 1),
      ),
      child: Center(
        child: PinotIcon(
          icon,
          size: iconSize,
          color: iconColor,
          strokeWidth: 1.9,
        ),
      ),
    );
  }
}

PinotVectorIcon categoryVectorIcon(String categoryId) {
  switch (categoryId) {
    case 'dining':
      return PinotVectorIcon.diningCup;
    case 'transport':
      return PinotVectorIcon.transitTrain;
    case 'shopping':
      return PinotVectorIcon.shoppingBag;
    case 'bills':
      return PinotVectorIcon.boltBill;
    case 'entertainment':
      return PinotVectorIcon.lifestylePlay;
    case 'transfer':
      return PinotVectorIcon.arrowUpRight;
    case 'allowance':
      return PinotVectorIcon.walletIncome;
    case 'freelance':
      return PinotVectorIcon.briefcaseWork;
    default:
      return PinotVectorIcon.customTag;
  }
}

class _PinotVectorIconPainter extends CustomPainter {
  final PinotVectorIcon icon;
  final Color color;
  final double strokeWidth;

  const _PinotVectorIconPainter({
    required this.icon,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    Offset p(double x, double y) => Offset(x * s, y * s);
    Rect r(double l, double t, double w, double h) =>
        Rect.fromLTWH(l * s, t * s, w * s, h * s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (size.width / 20.0).clamp(0.85, 1.25)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (icon) {
      case PinotVectorIcon.home:
        final path = Path()
          ..moveTo(3 * s, 10.5 * s)
          ..lineTo(12 * s, 3 * s)
          ..lineTo(21 * s, 10.5 * s)
          ..lineTo(21 * s, 20 * s)
          ..quadraticBezierTo(21 * s, 21 * s, 20 * s, 21 * s)
          ..lineTo(4 * s, 21 * s)
          ..quadraticBezierTo(3 * s, 21 * s, 3 * s, 20 * s)
          ..close();
        canvas.drawPath(path, stroke);
        final door = Path()
          ..moveTo(9.5 * s, 21 * s)
          ..lineTo(9.5 * s, 14 * s)
          ..lineTo(14.5 * s, 14 * s)
          ..lineTo(14.5 * s, 21 * s);
        canvas.drawPath(door, stroke);
        break;

      case PinotVectorIcon.cashFlow:
        // Crisp dual vertical flow arrows inside soft frame
        canvas.drawLine(p(8, 19), p(8, 5), stroke);
        final upHead = Path()
          ..moveTo(4.5 * s, 8.5 * s)
          ..lineTo(8 * s, 5 * s)
          ..lineTo(11.5 * s, 8.5 * s);
        canvas.drawPath(upHead, stroke);

        canvas.drawLine(p(16, 5), p(16, 19), stroke);
        final downHead = Path()
          ..moveTo(12.5 * s, 15.5 * s)
          ..lineTo(16 * s, 19 * s)
          ..lineTo(19.5 * s, 15.5 * s);
        canvas.drawPath(downHead, stroke);
        break;

      case PinotVectorIcon.settings:
        // Clean sliders control icon (fintech settings standard)
        canvas.drawLine(p(4, 7), p(20, 7), stroke);
        canvas.drawLine(p(4, 17), p(20, 17), stroke);
        canvas.drawCircle(p(9, 7), 2.5 * s, Paint()..color = Colors.white);
        canvas.drawCircle(p(9, 7), 2.5 * s, stroke);
        canvas.drawCircle(p(15, 17), 2.5 * s, Paint()..color = Colors.white);
        canvas.drawCircle(p(15, 17), 2.5 * s, stroke);
        break;

      case PinotVectorIcon.qrisScan:
        // 4 corner scan brackets + center scan line + mini QR squares
        final corners = Path()
          ..moveTo(4 * s, 8 * s)
          ..lineTo(4 * s, 5 * s)
          ..lineTo(7 * s, 5 * s)
          ..moveTo(17 * s, 5 * s)
          ..lineTo(20 * s, 5 * s)
          ..lineTo(20 * s, 8 * s)
          ..moveTo(20 * s, 16 * s)
          ..lineTo(20 * s, 19 * s)
          ..lineTo(17 * s, 19 * s)
          ..moveTo(7 * s, 19 * s)
          ..lineTo(4 * s, 19 * s)
          ..lineTo(4 * s, 16 * s);
        canvas.drawPath(corners, stroke);
        canvas.drawLine(p(6, 12), p(18, 12), stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            r(7.5, 7.5, 3, 2.5),
            Radius.circular(0.8 * s),
          ),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            r(13.5, 14, 3, 2.5),
            Radius.circular(0.8 * s),
          ),
          stroke,
        );
        break;

      case PinotVectorIcon.arrowDownLeft:
        canvas.drawLine(p(17, 7), p(7, 17), stroke);
        final head = Path()
          ..moveTo(15 * s, 17 * s)
          ..lineTo(7 * s, 17 * s)
          ..lineTo(7 * s, 9 * s);
        canvas.drawPath(head, stroke);
        break;

      case PinotVectorIcon.arrowUpRight:
        canvas.drawLine(p(7, 17), p(17, 7), stroke);
        final head = Path()
          ..moveTo(9 * s, 7 * s)
          ..lineTo(17 * s, 7 * s)
          ..lineTo(17 * s, 15 * s);
        canvas.drawPath(head, stroke);
        break;

      case PinotVectorIcon.plus:
        canvas.drawCircle(p(12, 12), 8.5 * s, stroke);
        canvas.drawLine(p(12, 8.5), p(12, 15.5), stroke);
        canvas.drawLine(p(8.5, 12), p(15.5, 12), stroke);
        break;

      case PinotVectorIcon.minus:
        canvas.drawCircle(p(12, 12), 8.5 * s, stroke);
        canvas.drawLine(p(8.5, 12), p(15.5, 12), stroke);
        break;

      case PinotVectorIcon.analyticsPie:
        canvas.drawArc(
          Rect.fromCircle(center: p(11.5, 12.5), radius: 7.5 * s),
          0.15,
          math.pi * 1.4,
          false,
          stroke,
        );
        final slice = Path()
          ..moveTo(13 * s, 11 * s)
          ..lineTo(13 * s, 4 * s)
          ..arcToPoint(
            p(20, 11),
            radius: Radius.circular(7 * s),
            clockwise: true,
          )
          ..close();
        canvas.drawPath(slice, stroke);
        break;

      case PinotVectorIcon.trendChart:
        canvas.drawLine(p(4, 19), p(20, 19), stroke);
        final trend = Path()
          ..moveTo(5 * s, 15 * s)
          ..lineTo(10 * s, 10.5 * s)
          ..lineTo(13.5 * s, 13.5 * s)
          ..lineTo(19 * s, 7 * s);
        canvas.drawPath(trend, stroke);
        final arrow = Path()
          ..moveTo(15.5 * s, 7 * s)
          ..lineTo(19 * s, 7 * s)
          ..lineTo(19 * s, 10.5 * s);
        canvas.drawPath(arrow, stroke);
        break;

      case PinotVectorIcon.sparkInsight:
        final star = Path()
          ..moveTo(12 * s, 3.5 * s)
          ..quadraticBezierTo(12.8 * s, 10 * s, 19.5 * s, 12 * s)
          ..quadraticBezierTo(12.8 * s, 14 * s, 12 * s, 20.5 * s)
          ..quadraticBezierTo(11.2 * s, 14 * s, 4.5 * s, 12 * s)
          ..quadraticBezierTo(11.2 * s, 10 * s, 12 * s, 3.5 * s)
          ..close();
        canvas.drawPath(star, stroke);
        canvas.drawCircle(p(18.5, 5.5), 1.1 * s, fill);
        break;

      case PinotVectorIcon.alertTriangle:
        final tri = Path()
          ..moveTo(12 * s, 4 * s)
          ..lineTo(20.5 * s, 19 * s)
          ..lineTo(3.5 * s, 19 * s)
          ..close();
        canvas.drawPath(tri, stroke);
        canvas.drawLine(p(12, 10), p(12, 14), stroke);
        canvas.drawCircle(p(12, 16.7), 0.9 * s, fill);
        break;

      case PinotVectorIcon.search:
        canvas.drawCircle(p(11, 11), 6.5 * s, stroke);
        canvas.drawLine(p(16, 16), p(20, 20), stroke);
        break;

      case PinotVectorIcon.calendar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(4, 5.5, 16, 14.5), Radius.circular(3 * s)),
          stroke,
        );
        canvas.drawLine(p(8, 3.5), p(8, 7), stroke);
        canvas.drawLine(p(16, 3.5), p(16, 7), stroke);
        canvas.drawLine(p(4, 10), p(20, 10), stroke);
        break;

      case PinotVectorIcon.trash:
        canvas.drawLine(p(5, 7), p(19, 7), stroke);
        final lid = Path()
          ..moveTo(9.5 * s, 7 * s)
          ..lineTo(9.5 * s, 4.8 * s)
          ..lineTo(14.5 * s, 4.8 * s)
          ..lineTo(14.5 * s, 7 * s);
        canvas.drawPath(lid, stroke);
        final bin = Path()
          ..moveTo(7 * s, 7 * s)
          ..lineTo(7.8 * s, 19.5 * s)
          ..lineTo(16.2 * s, 19.5 * s)
          ..lineTo(17 * s, 7 * s);
        canvas.drawPath(bin, stroke);
        canvas.drawLine(p(10.5, 11), p(10.5, 16), stroke);
        canvas.drawLine(p(13.5, 11), p(13.5, 16), stroke);
        break;

      case PinotVectorIcon.chevronLeft:
        final pth = Path()
          ..moveTo(14.5 * s, 6.5 * s)
          ..lineTo(9 * s, 12 * s)
          ..lineTo(14.5 * s, 17.5 * s);
        canvas.drawPath(pth, stroke);
        break;

      case PinotVectorIcon.chevronRight:
        final pth = Path()
          ..moveTo(9.5 * s, 6.5 * s)
          ..lineTo(15 * s, 12 * s)
          ..lineTo(9.5 * s, 17.5 * s);
        canvas.drawPath(pth, stroke);
        break;

      case PinotVectorIcon.chevronDown:
        final pth = Path()
          ..moveTo(6.5 * s, 9.5 * s)
          ..lineTo(12 * s, 15 * s)
          ..lineTo(17.5 * s, 9.5 * s);
        canvas.drawPath(pth, stroke);
        break;

      case PinotVectorIcon.close:
        canvas.drawLine(p(7, 7), p(17, 17), stroke);
        canvas.drawLine(p(17, 7), p(7, 17), stroke);
        break;

      case PinotVectorIcon.check:
        final pth = Path()
          ..moveTo(5.5 * s, 12.5 * s)
          ..lineTo(10 * s, 17 * s)
          ..lineTo(18.5 * s, 7.5 * s);
        canvas.drawPath(pth, stroke);
        break;

      case PinotVectorIcon.editPen:
        final pen = Path()
          ..moveTo(15.5 * s, 4.5 * s)
          ..lineTo(19.5 * s, 8.5 * s)
          ..lineTo(8.5 * s, 19.5 * s)
          ..lineTo(4.5 * s, 19.5 * s)
          ..lineTo(4.5 * s, 15.5 * s)
          ..close();
        canvas.drawPath(pen, stroke);
        break;

      case PinotVectorIcon.diningCup:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(5, 8, 11, 9.5), Radius.circular(3.5 * s)),
          stroke,
        );
        canvas.drawArc(
          r(14.5, 9.5, 4.5, 5.5),
          -math.pi / 2,
          math.pi,
          false,
          stroke,
        );
        canvas.drawLine(p(4.5, 20), p(16.5, 20), stroke);
        canvas.drawLine(p(8.5, 4.5), p(8.5, 6), stroke);
        canvas.drawLine(p(12.5, 4.5), p(12.5, 6), stroke);
        break;

      case PinotVectorIcon.transitTrain:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(6, 4, 12, 13.5), Radius.circular(3.5 * s)),
          stroke,
        );
        canvas.drawLine(p(6, 11), p(18, 11), stroke);
        canvas.drawCircle(p(9.2, 14.5), 1 * s, fill);
        canvas.drawCircle(p(14.8, 14.5), 1 * s, fill);
        canvas.drawLine(p(8.5, 17.5), p(6.5, 20.5), stroke);
        canvas.drawLine(p(15.5, 17.5), p(17.5, 20.5), stroke);
        break;

      case PinotVectorIcon.shoppingBag:
        final bag = Path()
          ..moveTo(6 * s, 8.5 * s)
          ..lineTo(18 * s, 8.5 * s)
          ..lineTo(19 * s, 19.5 * s)
          ..lineTo(5 * s, 19.5 * s)
          ..close();
        canvas.drawPath(bag, stroke);
        canvas.drawArc(r(9, 4.5, 6, 7.5), math.pi, math.pi, false, stroke);
        break;

      case PinotVectorIcon.boltBill:
        final bolt = Path()
          ..moveTo(13 * s, 3.5 * s)
          ..lineTo(6 * s, 13 * s)
          ..lineTo(11.8 * s, 13 * s)
          ..lineTo(11 * s, 20.5 * s)
          ..lineTo(18 * s, 11 * s)
          ..lineTo(12.2 * s, 11 * s)
          ..close();
        canvas.drawPath(bolt, stroke);
        break;

      case PinotVectorIcon.lifestylePlay:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(4, 5, 16, 14), Radius.circular(3.5 * s)),
          stroke,
        );
        final play = Path()
          ..moveTo(10.2 * s, 9 * s)
          ..lineTo(15.5 * s, 12 * s)
          ..lineTo(10.2 * s, 15 * s)
          ..close();
        canvas.drawPath(play, stroke);
        break;

      case PinotVectorIcon.walletIncome:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(4, 6.5, 16, 12.5), Radius.circular(3 * s)),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            r(14, 10.5, 6, 4.5),
            Radius.circular(1.5 * s),
          ),
          stroke,
        );
        canvas.drawCircle(p(16.5, 12.75), 0.9 * s, fill);
        break;

      case PinotVectorIcon.briefcaseWork:
        canvas.drawRRect(
          RRect.fromRectAndRadius(r(4, 8, 16, 11.5), Radius.circular(2.8 * s)),
          stroke,
        );
        final handle = Path()
          ..moveTo(9 * s, 8 * s)
          ..lineTo(9 * s, 5.5 * s)
          ..lineTo(15 * s, 5.5 * s)
          ..lineTo(15 * s, 8 * s);
        canvas.drawPath(handle, stroke);
        canvas.drawLine(p(4, 13), p(20, 13), stroke);
        break;

      case PinotVectorIcon.customTag:
        final tag = Path()
          ..moveTo(4.5 * s, 11.5 * s)
          ..lineTo(4.5 * s, 5 * s)
          ..lineTo(11 * s, 5 * s)
          ..lineTo(19.5 * s, 13.5 * s)
          ..lineTo(13 * s, 20 * s)
          ..close();
        canvas.drawPath(tag, stroke);
        canvas.drawCircle(p(8.2, 8.2), 1.1 * s, fill);
        break;

      case PinotVectorIcon.logout:
        final door = Path()
          ..moveTo(10 * s, 4.5 * s)
          ..lineTo(5.5 * s, 4.5 * s)
          ..lineTo(5.5 * s, 19.5 * s)
          ..lineTo(10 * s, 19.5 * s);
        canvas.drawPath(door, stroke);
        canvas.drawLine(p(10, 12), p(19.5, 12), stroke);
        final arr = Path()
          ..moveTo(16 * s, 8.5 * s)
          ..lineTo(19.5 * s, 12 * s)
          ..lineTo(16 * s, 15.5 * s);
        canvas.drawPath(arr, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _PinotVectorIconPainter oldDelegate) {
    return oldDelegate.icon != icon ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

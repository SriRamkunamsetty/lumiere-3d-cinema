import 'package:flutter/material.dart';

/// Delicate purple line-art landmark illustrations inspired by District's Popular Cities grid.
class CityLandmarkIcon extends StatelessWidget {
  const CityLandmarkIcon({super.key, required this.city, this.size = 44});
  final String city;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stroke = isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D5BD0);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LandmarkPainter(city: city, color: stroke)),
    );
  }
}

class _LandmarkPainter extends CustomPainter {
  _LandmarkPainter({required this.city, required this.color});
  final String city;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = s.width;
    final h = s.height;
    final b = h * 0.84;
    // Ground line
    canvas.drawLine(Offset(w * 0.08, b), Offset(w * 0.92, b), p);

    switch (city) {
      case 'Hyderabad':
        // Charminar silhouette (4 slender minarets + central arch + dome)
        canvas.drawRect(Rect.fromLTRB(w * 0.24, h * 0.44, w * 0.76, b), p);
        canvas.drawLine(Offset(w * 0.24, h * 0.16), Offset(w * 0.24, b), p);
        canvas.drawLine(Offset(w * 0.76, h * 0.16), Offset(w * 0.76, b), p);
        canvas.drawCircle(Offset(w * 0.24, h * 0.14), w * 0.04, p);
        canvas.drawCircle(Offset(w * 0.76, h * 0.14), w * 0.04, p);
        canvas.drawLine(Offset(w * 0.36, h * 0.30), Offset(w * 0.36, h * 0.44), p);
        canvas.drawLine(Offset(w * 0.64, h * 0.30), Offset(w * 0.64, h * 0.44), p);
        final arch = Path()
          ..moveTo(w * 0.38, b)
          ..lineTo(w * 0.38, h * 0.62)
          ..quadraticBezierTo(w * 0.50, h * 0.48, w * 0.62, h * 0.62)
          ..lineTo(w * 0.62, b);
        canvas.drawPath(arch, p);
      case 'Mumbai':
        // Gateway of India
        canvas.drawRect(Rect.fromLTRB(w * 0.16, h * 0.36, w * 0.84, b), p);
        canvas.drawRect(Rect.fromLTRB(w * 0.30, h * 0.24, w * 0.70, h * 0.36), p);
        canvas.drawArc(Rect.fromLTWH(w * 0.39, h * 0.16, w * 0.22, h * 0.16), 3.14, 3.14, false, p);
        final gate = Path()
          ..moveTo(w * 0.37, b)
          ..lineTo(w * 0.37, h * 0.60)
          ..quadraticBezierTo(w * 0.50, h * 0.45, w * 0.63, h * 0.60)
          ..lineTo(w * 0.63, b);
        canvas.drawPath(gate, p);
      case 'Delhi NCR':
        // India Gate
        canvas.drawRect(Rect.fromLTRB(w * 0.22, h * 0.34, w * 0.78, b), p);
        canvas.drawRect(Rect.fromLTRB(w * 0.30, h * 0.24, w * 0.70, h * 0.34), p);
        final gate = Path()
          ..moveTo(w * 0.40, b)
          ..lineTo(w * 0.40, h * 0.58)
          ..quadraticBezierTo(w * 0.50, h * 0.46, w * 0.60, h * 0.58)
          ..lineTo(w * 0.60, b);
        canvas.drawPath(gate, p);
      case 'Bengaluru':
        // Vidhana Soudha (grand columned hall + central dome)
        canvas.drawRect(Rect.fromLTRB(w * 0.12, h * 0.52, w * 0.88, b), p);
        canvas.drawRect(Rect.fromLTRB(w * 0.32, h * 0.36, w * 0.68, h * 0.52), p);
        canvas.drawArc(Rect.fromLTWH(w * 0.38, h * 0.18, w * 0.24, h * 0.22), 3.14, 3.14, false, p);
        for (var i = 0; i < 6; i++) {
          final x = w * (0.20 + i * 0.12);
          canvas.drawLine(Offset(x, h * 0.58), Offset(x, b), p);
        }
      case 'Chennai':
        // Temple gopuram silhouette
        final gop = Path()
          ..moveTo(w * 0.22, b)
          ..lineTo(w * 0.34, h * 0.24)
          ..lineTo(w * 0.66, h * 0.24)
          ..lineTo(w * 0.78, b);
        canvas.drawPath(gop, p);
        for (var i = 1; i <= 4; i++) {
          final y = h * (0.24 + i * 0.12);
          final inset = (4 - i) * 0.03;
          canvas.drawLine(Offset(w * (0.22 + inset), y), Offset(w * (0.78 - inset), y), p);
        }
      default:
        // Ongole / coastal city modern skyline + lighthouse
        canvas.drawRect(Rect.fromLTRB(w * 0.16, h * 0.44, w * 0.36, b), p);
        canvas.drawRect(Rect.fromLTRB(w * 0.40, h * 0.24, w * 0.62, b), p);
        canvas.drawRect(Rect.fromLTRB(w * 0.66, h * 0.38, w * 0.84, b), p);
        canvas.drawLine(Offset(w * 0.46, h * 0.36), Offset(w * 0.56, h * 0.36), p);
        canvas.drawLine(Offset(w * 0.46, h * 0.50), Offset(w * 0.56, h * 0.50), p);
        canvas.drawLine(Offset(w * 0.46, h * 0.64), Offset(w * 0.56, h * 0.64), p);
    }
  }

  @override
  bool shouldRepaint(covariant _LandmarkPainter oldDelegate) =>
      oldDelegate.city != city || oldDelegate.color != color;
}

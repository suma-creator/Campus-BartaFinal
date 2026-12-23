import 'package:flutter/material.dart';

/// Brand splash artwork based on the supplied light/dark splash designs.
class CstuSplashScreen extends StatelessWidget {
  const CstuSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xFF231F20) : const Color(0xFFFFFEFC);
    final ink = dark ? Colors.white : const Color(0xFF171516);
    final muted = dark ? const Color(0xFFB8B4B2) : const Color(0xFF858181);
    final gold = const Color(0xFFE8A835);

    return Scaffold(
      backgroundColor: background,
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SplashArtworkPainter(dark: dark),
              ),
            ),
            Align(
              alignment: const Alignment(0, -0.08),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 142,
                    height: 142,
                    decoration: BoxDecoration(
                      color: gold,
                      borderRadius: BorderRadius.circular(36),
                      boxShadow: [
                        BoxShadow(
                          color: gold.withOpacity(dark ? .22 : .18),
                          blurRadius: 34,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: _ChatGraduationMark(),
                    ),
                  ),
                  const SizedBox(height: 42),
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                        color: ink,
                      ),
                      children: const [
                        TextSpan(text: 'Campus '),
                        TextSpan(
                          text: 'Barta',
                          style: TextStyle(color: Color(0xFFB87912)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Your campus. Your news.',
                    style: TextStyle(
                      color: muted,
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      letterSpacing: .15,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: MediaQuery.sizeOf(context).height * .24,
              child: CustomPaint(
                painter: _CampusBuildingPainter(dark: dark),
              ),
            ),
            Positioned(
              bottom: 22,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: 92,
                  height: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: .58,
                      backgroundColor: dark
                          ? const Color(0xFF514A43)
                          : const Color(0xFFE5E1DB),
                      valueColor: const AlwaysStoppedAnimation(Color(0xFFE8A835)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatGraduationMark extends StatelessWidget {
  const _ChatGraduationMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 82,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 100,
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF231F20),
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          const Positioned(
            bottom: 1,
            left: 10,
            child: Icon(Icons.chat_bubble, color: Color(0xFF231F20), size: 31),
          ),
          const Icon(Icons.school_rounded, color: Colors.white, size: 62),
          const Positioned(
            right: 5,
            top: 22,
            child: Icon(Icons.circle, color: Color(0xFFE8A835), size: 10),
          ),
        ],
      ),
    );
  }
}

class _SplashArtworkPainter extends CustomPainter {
  const _SplashArtworkPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = const Color(0xFFE8A835);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = gold.withOpacity(dark ? .24 : .22);
    // The logo is the first 142px item in the vertically centered brand column.
    // Its center sits 56px above the column center; align the orbit to that point.
    final center = Offset(size.width / 2, size.height * .46 - 56);
    for (final radius in [size.width * .22, size.width * .32, size.width * .44]) {
      canvas.drawCircle(center, radius, ring);
    }
    final dot = Paint()..color = gold;
    final points = [
      Offset(size.width * .22, size.height * .20),
      Offset(size.width * .82, size.height * .22),
      Offset(size.width * .16, size.height * .43),
      Offset(size.width * .85, size.height * .42),
      Offset(size.width * .74, size.height * .12),
    ];
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], i == 1 ? 6 : 4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashArtworkPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

class _CampusBuildingPainter extends CustomPainter {
  const _CampusBuildingPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = const Color(0xFFE8A835);
    final shadow = dark ? const Color(0xFF49391F) : const Color(0xFFFFF2D9);
    final fill = Paint()..color = gold;
    final detail = Paint()..color = dark ? const Color(0xFF231F20) : Colors.white;

    final baseY = size.height * .94;
    final building = Path()
      ..moveTo(0, baseY)
      ..lineTo(0, size.height * .72)
      ..quadraticBezierTo(size.width * .08, size.height * .60, size.width * .16, size.height * .72)
      ..lineTo(size.width * .32, size.height * .72)
      ..lineTo(size.width * .32, size.height * .50)
      ..lineTo(size.width * .50, size.height * .27)
      ..lineTo(size.width * .68, size.height * .50)
      ..lineTo(size.width * .68, size.height * .72)
      ..lineTo(size.width * .84, size.height * .72)
      ..quadraticBezierTo(size.width * .92, size.height * .60, size.width, size.height * .72)
      ..lineTo(size.width, baseY)
      ..close();
    canvas.drawPath(building, fill);

    final side = Path()
      ..moveTo(size.width * .10, size.height * .72)
      ..lineTo(size.width * .20, size.height * .72)
      ..lineTo(size.width * .20, size.height * .56)
      ..lineTo(size.width * .25, size.height * .52)
      ..lineTo(size.width * .32, size.height * .56)
      ..lineTo(size.width * .32, size.height * .72)
      ..close();
    canvas.drawPath(side, Paint()..color = shadow);

    final columns = [0.19, 0.27, 0.39, 0.47, 0.53, 0.61, 0.73, 0.81];
    for (final x in columns) {
      final w = size.width * .025;
      final h = size.height * (x == .47 || x == .53 ? .38 : .28);
      final rect = Rect.fromLTWH(size.width * x - w / 2, baseY - h, w, h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(w / 2)),
        detail,
      );
    }

    final flagPole = Paint()
      ..color = dark ? Colors.white : const Color(0xFF231F20)
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(size.width / 2, size.height * .27),
      Offset(size.width / 2, size.height * .02),
      flagPole,
    );
    final flag = Path()
      ..moveTo(size.width / 2, size.height * .03)
      ..lineTo(size.width * .57, size.height * .07)
      ..lineTo(size.width / 2, size.height * .12)
      ..close();
    canvas.drawPath(flag, Paint()..color = gold);
    canvas.drawCircle(
      Offset(size.width / 2, size.height * .43),
      8,
      detail,
    );
  }

  @override
  bool shouldRepaint(covariant _CampusBuildingPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

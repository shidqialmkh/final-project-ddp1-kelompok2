import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const Color primary = Color(0xFF2563EB);
const Color secondaryBlue = Color(0xFF60A5FA);

class PinotLogo extends StatelessWidget {
  final double size;

  const PinotLogo({super.key, this.size = 42});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(size * 0.23),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            'P',
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: size * 0.73,
              fontWeight: FontWeight.w800,
            ),
          ),
          Positioned(
            bottom: size * 0.22,
            right: size * 0.19,
            child: Container(
              width: size * 0.23,
              height: size * 0.13,
              decoration: BoxDecoration(
                color: secondaryBlue,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

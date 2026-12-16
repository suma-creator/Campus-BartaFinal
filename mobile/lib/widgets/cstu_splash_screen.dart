import 'dart:convert';
import 'package:flutter/material.dart';

const String _cstuShieldJpeg = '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';

class CstuSplashScreen extends StatelessWidget {
  const CstuSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF2),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.memory(
                base64Decode(_cstuShieldJpeg),
                width: 112,
                height: 148,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.school, size: 96),
              ),
              const SizedBox(height: 18),
              const Text(
                'CHANDPUR SCIENCE AND TECHNOLOGY UNIVERSITY',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: .5, color: Color(0xFF231F20)),
              ),
              const SizedBox(height: 10),
              const Text(
                'CAMPUS BARTA',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.4, color: Color(0xFFE8A835)),
              ),
              const SizedBox(height: 22),
              const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFE8A835))),
            ],
          ),
        ),
      ),
    );
  }
}

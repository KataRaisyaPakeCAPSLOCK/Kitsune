import 'package:flutter/material.dart';

class KitsuneMark extends StatelessWidget {
  const KitsuneMark({this.size = 72, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: Image.asset(
            'assets/images/kitsune_fox.png',
            fit: BoxFit.cover,
            width: size,
            height: size,
            errorBuilder: (context, error, stackTrace) => DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFF6E9F), Color(0xFFB25AC7)],
                ),
              ),
              child: Icon(Icons.pets_rounded,
                  color: Colors.white, size: size * .5),
            ),
          ),
        ),
      );
}

import 'package:flutter/material.dart';

class WarungImage extends StatelessWidget {
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;

  const WarungImage(
    this.path, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  Widget _placeholder() => Container(
        width: width,
        height: height,
        color: Colors.brown.shade100,
        child: Icon(Icons.restaurant, color: Colors.brown.shade300),
      );

  @override
  Widget build(BuildContext context) {
    final p = path.trim();
    if (p.isEmpty) return _placeholder();

    if (p.startsWith('http://') || p.startsWith('https://')) {
      return Image.network(p,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => _placeholder());
    }

    return Image.asset('assets/images/$p',
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _placeholder());
  }
}
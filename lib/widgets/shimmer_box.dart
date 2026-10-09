import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// A looping shimmer placeholder shaped like real content — used for
/// skeleton cards while a tool is generating (§5), never a bare spinner.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const ShimmerBox({super.key, this.width, required this.height, this.radius = AppRadius.sm});

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).brightness == Brightness.dark ? AppColors.cardDark : AppColors.borderLight;
    final highlight = Theme.of(context).brightness == Brightness.dark ? AppColors.borderDark : Colors.white;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) {
              final t = _controller.value;
              return LinearGradient(
                colors: [base, highlight, base],
                stops: const [0.0, 0.5, 1.0],
                begin: Alignment(-1 + 3 * t, 0),
                end: Alignment(1 + 3 * t, 0),
              ).createShader(bounds);
            },
            child: Container(width: widget.width, height: widget.height, color: base),
          ),
        );
      },
    );
  }
}

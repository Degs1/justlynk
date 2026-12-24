import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Thin indeterminate monochrome sliding bar matching Splash & OAuth Stitch specs.
class MonochromeProgressBar extends StatefulWidget {
  const MonochromeProgressBar({
    super.key,
    this.width = 144,
    this.height = 2.5,
    this.thumbFraction = 0.44,
    this.duration = const Duration(milliseconds: 1800),
  });

  final double width;
  final double height;
  final double thumbFraction;
  final Duration duration;

  @override
  State<MonochromeProgressBar> createState() => _MonochromeProgressBarState();
}

class _MonochromeProgressBarState extends State<MonochromeProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.jl;
    final thumbWidth = widget.width * widget.thumbFraction;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: AppRadii.fullAll,
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.surface3),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final eased = AppMotion.stateChangeCurve.transform(
                _controller.value,
              );
              final travel = widget.width + thumbWidth;
              final left = -thumbWidth + (travel * eased);
              return Stack(
                children: [
                  Positioned(
                    left: left,
                    top: 0,
                    bottom: 0,
                    width: thumbWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: AppRadii.fullAll,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

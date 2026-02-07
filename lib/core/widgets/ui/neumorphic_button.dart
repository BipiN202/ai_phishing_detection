import 'package:flutter/material.dart';

class NeumorphicButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;
  final Color? color;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const NeumorphicButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.color,
    this.borderRadius = 20,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
  });

  @override
  Widget build(BuildContext context) {
    // This is a "Soft" neumorphic style, not the hard-edged clay look.
    // It's more about soft colored shadows and elevation.
    
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          // Light top-left shadow
          BoxShadow(
            color: Colors.white.withOpacity(0.8),
            offset: const Offset(-4, -4),
            blurRadius: 10,
          ),
          // Dark bottom-right shadow (color tinted)
          BoxShadow(
            color: (color ?? Theme.of(context).colorScheme.primary).withOpacity(0.3),
            offset: const Offset(4, 4),
            blurRadius: 10,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color ?? Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(borderRadius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  (color ?? Theme.of(context).colorScheme.primary).withOpacity(0.9),
                  (color ?? Theme.of(context).colorScheme.primary),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

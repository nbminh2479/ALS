import 'package:flutter/material.dart';

class AccessibleActionButton extends StatelessWidget {
  const AccessibleActionButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.buttonSize = 56,
    this.borderRadius = 10,
    this.borderWidth = 0,
    this.fillColor = Colors.blue,
    this.iconColor = Colors.white,
    this.iconSize = 24,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final double buttonSize;
  final double borderRadius;
  final double borderWidth;
  final Color fillColor;
  final Color iconColor;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: SizedBox(
        width: buttonSize,
        height: buttonSize,
        child: Material(
          color: fillColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: BorderSide(color: Colors.transparent, width: borderWidth),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(borderRadius),
            onTap: onPressed,
            excludeFromSemantics: true,
            child: ExcludeSemantics(
              child: Icon(icon, color: iconColor, size: iconSize),
            ),
          ),
        ),
      ),
    );
  }
}

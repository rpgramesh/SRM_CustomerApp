import 'package:flutter/material.dart';

/// Shared premium design standard for Delhi Nights (Customer + Admin).
/// Cream background, dark green primary, gold accents, white cards.
class PremiumTokens {
  PremiumTokens._();

  static const Color cream = Color(0xFFF7F3EF);
  static const Color darkGreen = Color(0xFF173D2A);
  static const Color gold = Color(0xFFC9A227);
  static const Color goldCreamBorder = Color(0xFFE3D5B8);
  static const Color goldTint = Color(0xFFF3EAD3);
  static const Color ink = Color(0xFF22312A);
  static const Color muted = Color(0xFF5F6F66);
  static const Color card = Colors.white;
  static const Color success = Color(0xFF2E7D32);
  static const Color error = Color(0xFFB71C1C);

  static const double cardRadius = 18;
  static const double buttonRadius = 16;

  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x14173D2A),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];

  static BoxDecoration cardDecoration() {
    return BoxDecoration(
      color: card,
      border: Border.all(color: goldCreamBorder),
      borderRadius: BorderRadius.circular(cardRadius),
      boxShadow: cardShadow,
    );
  }

  static ButtonStyle primaryButtonStyle() {
    return ElevatedButton.styleFrom(
      backgroundColor: darkGreen,
      foregroundColor: Colors.white,
      elevation: 2,
      shadowColor: const Color(0x33173D2A),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
        side: const BorderSide(color: gold),
      ),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    );
  }
}

class PremiumCard extends StatelessWidget {
  const PremiumCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: PremiumTokens.cardDecoration(),
      child: child,
    );
  }
}

class PremiumButton extends StatelessWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: PremiumTokens.primaryButtonStyle(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class PremiumChip extends StatelessWidget {
  const PremiumChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      backgroundColor: Colors.white,
      selectedColor: PremiumTokens.darkGreen,
      checkmarkColor: Colors.white,
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected
              ? PremiumTokens.darkGreen
              : PremiumTokens.goldCreamBorder,
        ),
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : PremiumTokens.ink,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

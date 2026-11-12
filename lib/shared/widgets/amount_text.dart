import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';

class AmountText extends StatelessWidget {
  const AmountText(
    this.valueInCents, {
    super.key,
    this.fontSize = 16,
    this.color,
    this.weight = FontWeight.w700,
    this.showSign = false,
  });

  final int valueInCents;
  final double fontSize;
  final Color? color;
  final FontWeight weight;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    return Text(
      showSign ? Formatters.signedCurrency(valueInCents) : Formatters.currency(valueInCents),
      style: TextStyle(
        fontFamily: 'Outfit',
        fontSize: fontSize,
        fontWeight: weight,
        letterSpacing: -0.2,
        color: color ??
            (valueInCents < 0
                ? context.palette.danger
                : Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

import 'package:flutter/material.dart';

class StripeElementsWidget extends StatelessWidget {
  final int amountCents;
  final String currency;
  final String customerEmail;
  final String? customerName;
  const StripeElementsWidget({super.key, required this.amountCents, required this.currency, required this.customerEmail, this.customerName});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

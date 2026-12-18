import 'package:flutter/material.dart';

class StripeElementsWidget extends StatelessWidget {
  final int amountCents;
  final String currency;
  final String customerEmail;
  final String? customerName;
  final ValueChanged<Future<void> Function()>? onSubmitReady;
  final ValueChanged<bool>? onProcessingChanged;
  final ValueChanged<String>? onSetupError;
  final bool setupOnly;
  const StripeElementsWidget({
    super.key,
    required this.amountCents,
    required this.currency,
    required this.customerEmail,
    this.customerName,
    this.onSubmitReady,
    this.onProcessingChanged,
    this.onSetupError,
    this.setupOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

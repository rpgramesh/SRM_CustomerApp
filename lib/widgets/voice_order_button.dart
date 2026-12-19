import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/truganina_menu.dart';
import '../models/menu_item.dart';
import '../providers/cart_provider.dart';

/// Sample voice ordering: tap mic, say "add butter chicken" or
/// "two aloo puri", matching item is added to Pickup cart.
class VoiceOrderButton extends StatefulWidget {
  const VoiceOrderButton({super.key});

  @override
  State<VoiceOrderButton> createState() => _VoiceOrderButtonState();
}

class _VoiceOrderButtonState extends State<VoiceOrderButton> {
  final SpeechToText _speech = SpeechToText();
  bool _listening = false;
  String _transcript = '';

  Future<void> _startListening() async {
    final available = await _speech.initialize(
      onError: (e) => _showMessage('Voice error: ${e.errorMsg}. Please allow microphone permission.'),
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
    );
    if (!available) {
      _showMessage('Microphone not available. Please allow mic permission in browser/app settings.');
      return;
    }
    setState(() {
      _listening = true;
      _transcript = '';
    });
    _showListeningDialog();
    await _speech.listen(
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(seconds: 3),
      onResult: (result) {
        _transcript = result.recognizedWords;
        if (result.finalResult) {
          if (mounted) Navigator.of(context, rootNavigator: true).maybePop();
          _handleCommand(_transcript);
        }
      },
    );
  }

  void _showListeningDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFFF7F3EF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(children: [
          Icon(Icons.mic, color: Color(0xFF173D2A)),
          SizedBox(width: 8),
          Text('Listening...', style: TextStyle(color: Color(0xFF173D2A), fontWeight: FontWeight.w800)),
        ]),
        content: const Text('Say: "Add butter chicken" or "Two aloo puri"'),
        actions: [
          TextButton(
            onPressed: () async {
              await _speech.stop();
              if (mounted) Navigator.of(context, rootNavigator: true).maybePop();
              if (_transcript.isNotEmpty) _handleCommand(_transcript);
            },
            child: const Text('Done', style: TextStyle(color: Color(0xFF173D2A), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _handleCommand(String raw) {
    final text = raw.toLowerCase().trim();
    if (text.isEmpty) {
      _showMessage('I did not hear anything. Please try again.');
      return;
    }
    final qty = _parseQuantity(text);
    final item = _matchItem(text);
    if (item == null) {
      _showMessage('Heard "$raw". Item not found in menu. Try "add butter chicken".');
      return;
    }
    if (!item.inStock) {
      _showMessage('${item.name} is sold out right now.');
      return;
    }
    final cart = context.read<CartProvider>();
    cart.setMode('delivery'); // internal Pickup cart mode
    final menuItem = item.hasVariants ? item.withVariant(item.variants.first) : item;
    for (var i = 0; i < qty; i++) {
      cart.addItem(menuItem);
    }
    _showMessage('Added $qty x ${menuItem.name} to Pickup cart.');
  }

  int _parseQuantity(String text) {
    const words = {'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10};
    for (final e in words.entries) {
      if (RegExp('\\b${e.key}\\b').hasMatch(text)) return e.value;
    }
    final m = RegExp(r'\b(\d+)\b').firstMatch(text);
    if (m != null) return int.tryParse(m.group(1)!)?.clamp(1, 20) ?? 1;
    return 1;
  }

  MenuItem? _matchItem(String text) {
    final cleaned = text
        .replaceAll(RegExp(r'\b(add|order|please|one|two|three|four|five|six|seven|eight|nine|ten|i want|give me)\b'), ' ')
        .replaceAll(RegExp(r'\d+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    final items = [...TruganinaMenu.items, ...MenuItem.dummyItems];
    MenuItem? best;
    var bestScore = 0;
    for (final item in items) {
      final name = item.name.toLowerCase();
      var score = 0;
      if (text.contains(name)) score += 100;
      if (name.contains(cleaned)) score += 80;
      for (final word in cleaned.split(' ')) {
        if (word.length > 2 && name.contains(word)) score += 10;
      }
      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }
    return bestScore >= 20 ? best : null;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF173D2A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(_listening ? Icons.mic : Icons.mic_none,
          size: 26, color: const Color(0xFFE8C766)),
      tooltip: 'Order by voice',
      onPressed: _startListening,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );
  }
}

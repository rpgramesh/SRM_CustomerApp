import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/truganina_menu.dart';
import '../models/menu_item.dart';
import '../providers/cart_provider.dart';

/// Conversational voice assistant sample (rule-based, no AI key yet).
/// Later: replace _reply logic with AI API call on payment server.
class VoiceOrderButton extends StatelessWidget {
  const VoiceOrderButton({super.key});

  static void showAssistant(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AssistantSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.mic_none, size: 26, color: Color(0xFFE8C766)),
      tooltip: 'Talk to Delhi Nights assistant',
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      onPressed: () => showAssistant(context),
    );
  }
}

class _Msg {
  final String text;
  final bool user;
  const _Msg(this.text, this.user);
}

class _AssistantSheet extends StatefulWidget {
  const _AssistantSheet();
  @override
  State<_AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<_AssistantSheet> {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_Msg> _msgs = [
    const _Msg(
        'Namaste! I am your Delhi Nights assistant. Tell me what you feel like. '
        'Try: "Dinner for 4 people, medium spicy, under 80 dollars" or '
        '"Add two butter chicken".',
        false),
  ];
  bool _listening = false;
  bool _speechReady = false;
  String _liveTranscript = '';
  String _statusText = '';
  bool _handledFinal = false;
  List<MenuItem> _pendingBundle = [];

  @override
  void dispose() {
    _speech.stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _addMsg(String text, bool user) {
    setState(() => _msgs.add(_Msg(text, user)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _listen() async {
    // Tap again stops recording and uses words heard so far.
    if (_listening || _speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() { _listening = false; _statusText = ''; });
      final words = _liveTranscript.trim();
      if (words.isNotEmpty && !_handledFinal) {
        _handledFinal = true;
        _input.clear();
        _handle(words);
      }
      return;
    }
    _handledFinal = false;
    _liveTranscript = '';
    if (mounted) setState(() => _statusText = 'Starting microphone...');
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          debugLogging: true,
          onError: (e) {
            if (!mounted) return;
            setState(() { _listening = false; _statusText = ''; });
            final msg = e.errorMsg.toLowerCase();
            if (msg.contains('not-allowed') || msg.contains('permission') ||
                msg.contains('denied') || msg.contains('service-not-allowed')) {
              _addMsg('Microphone permission blocked. In Chrome click the lock/tune icon '
                  'left of localhost:7358 address, set Microphone to Allow, reload page, '
                  'then tap mic again. Or type below.', false);
            } else if (msg.contains('no-speech') || msg.contains('timeout')) {
              _addMsg('I did not hear anything. Tap mic and speak close to microphone, '
                  'for example: Add butter chicken.', false);
            } else if (msg.contains('network')) {
              _addMsg('Chrome speech service network error. Check internet, reload page, '
                  'then tap mic again. Or type below.', false);
            } else {
              _addMsg('Voice error: ${e.errorMsg}. Please allow microphone in Chrome, '
                  'or type below.', false);
            }
          },
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'listening') {
              setState(() { _listening = true; _statusText = 'Listening... speak now'; });
            } else if (status == 'done' || status == 'notListening') {
              setState(() { _listening = false; _statusText = ''; });
            }
          },
        );
      }
      if (!_speechReady) {
        if (mounted) setState(() => _statusText = '');
        _addMsg('Speech recognition not available in this browser. Use Chrome on '
            'localhost:7358, allow microphone, or type below.', false);
        return;
      }
      final hasPermission = await _speech.hasPermission;
      if (!hasPermission) {
        if (mounted) setState(() => _statusText = '');
        _addMsg('Microphone permission not granted. In Chrome click lock/tune icon left '
            'of localhost:7358, set Microphone to Allow, reload, then tap mic.', false);
        return;
      }
      String? localeId;
      try {
        final locales = await _speech.locales();
        for (final l in locales) {
          if (l.localeId.toLowerCase().startsWith('en_au') ||
              l.localeId.toLowerCase() == 'en-au') { localeId = l.localeId; break; }
        }
        localeId ??= (await _speech.systemLocale())?.localeId;
      } catch (_) {}
      if (mounted) {
        setState(() { _listening = true; _statusText = 'Listening... speak now'; });
      }
      await _speech.listen(
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 4),
        localeId: localeId,
        cancelOnError: false,
        partialResults: true,
        listenMode: ListenMode.dictation,
        onSoundLevelChange: (level) {
          if (mounted && _listening && _liveTranscript.isEmpty) {
            setState(() => _statusText = level > 0.5
                ? 'Listening... I can hear you'
                : 'Listening... speak now');
          }
        },
        onResult: (r) {
          final words = r.recognizedWords.trim();
          if (words.isEmpty) return;
          if (mounted) {
            setState(() {
              _liveTranscript = words;
              _input.text = words;
              _input.selection = TextSelection.collapsed(offset: words.length);
              _statusText = r.finalResult ? '' : 'Heard: $words';
              if (r.finalResult) _listening = false;
            });
          }
          if (r.finalResult && !_handledFinal) {
            _handledFinal = true;
            _input.clear();
            _handle(words);
          }
        },
      );
    } catch (e) {
      if (mounted) setState(() { _listening = false; _statusText = ''; });
      _addMsg('Could not start microphone: $e. Allow microphone in Chrome for '
          'localhost:7358, reload page, or type below.', false);
    }
  }

  int _num(String text, List<String> keys, int fallback) {
    const words = {'one':1,'two':2,'three':3,'four':4,'five':5,'six':6,'seven':7,'eight':8,'nine':9,'ten':10};
    for (final k in keys) {
      final m = RegExp('(\\d+)\\s*$k').firstMatch(text);
      if (m != null) return int.parse(m.group(1)!);
      for (final e in words.entries) {
        if (RegExp('\\b${e.key}\\s+$k\\b').hasMatch(text)) return e.value;
      }
    }
    return fallback;
  }

  MenuItem? _matchItem(String text) {
    final items = [...MenuItem.dummyItems, ...TruganinaMenu.items];
    MenuItem? best;
    var bestScore = 0;
    for (final item in items) {
      final name = item.name.toLowerCase();
      var score = 0;
      if (text.contains(name)) score += 100;
      for (final w in name.split(RegExp(r'[^a-z]+'))) {
        if (w.length > 3 && text.contains(w)) score += 12;
      }
      if (score > bestScore) { bestScore = score; best = item; }
    }
    return bestScore >= 24 ? best : null;
  }

  MenuItem _cartReady(MenuItem i) =>
      i.hasVariants ? i.withVariant(i.variants.first) : i;

  void _handle(String raw) {
    _addMsg(raw, true);
    final text = raw.toLowerCase();
    final cart = context.read<CartProvider>();

    // Confirmation of recommended bundle
    if (_pendingBundle.isNotEmpty &&
        RegExp(r'\b(yes|add|ok|okay|sure|confirm)\b').hasMatch(text) &&
        !text.contains('remove')) {
      cart.setMode('delivery'); // internal Pickup cart mode
      var total = 0.0;
      for (final i in _pendingBundle) { cart.addItem(_cartReady(i)); total += _cartReady(i).price; }
      final names = _pendingBundle.map((e) => e.name).join(', ');
      _pendingBundle = [];
      _addMsg('Added to Pickup cart: $names. Bundle total A\$${total.toStringAsFixed(2)}. '
          'Say "show cart" or tap Pickup tab to checkout.', false);
      return;
    }
    if (text.contains('no') && _pendingBundle.isNotEmpty) {
      _pendingBundle = [];
      _addMsg('No problem. Tell me veg or non-veg, spicy level and budget, I will suggest again.', false);
      return;
    }

    // Cart total / checkout / booking guidance
    if (text.contains('cart') || text.contains('total')) {
      cart.setMode('delivery');
      if (cart.items.isEmpty) {
        _addMsg('Your Pickup cart is empty. Tell me an item name, or ask dinner for 2 people under 50 dollars.', false);
      } else {
        final lines = cart.items.values.map((i) => '${i.quantity} x ${i.name}').join(', ');
        _addMsg('Pickup cart: $lines. Subtotal A\$${cart.totalAmount.toStringAsFixed(2)}. '
            'Tap Pickup tab, choose pickup time, then checkout.', false);
      }
      return;
    }
    if (text.contains('checkout') || text.contains('pay') || text.contains('pickup')) {
      _addMsg('For pickup: tap Pickup tab below, select pickup time inside opening hours, '
          'check items, then Schedule and pay by card or saved card.', false);
      return;
    }
    if (text.contains('table') || text.contains('book') || text.contains('reserve')) {
      _addMsg('For table booking: tap Reserve tab, choose date and time, guests, select one or '
          'multiple tables, add pre-order items, then Pay Now or Pay at Counter.', false);
      return;
    }

    // Remove item
    if (text.contains('remove') || text.contains('delete')) {
      final item = _matchItem(text);
      if (item == null) { _addMsg('Which item should I remove? Say the item name.', false); return; }
      cart.setMode('delivery');
      cart.removeItem(_cartReady(item).id);
      cart.removeItem(item.id);
      _addMsg('Removed ${item.name} from Pickup cart.', false);
      return;
    }

    // Recommendation: dinner/people/budget/veg/spicy
    final wantsSuggestion = text.contains('dinner') || text.contains('lunch') ||
        text.contains('people') || text.contains('budget') || text.contains('under') ||
        text.contains('suggest') || text.contains('recommend') || text.contains('family');
    if (wantsSuggestion) {
      final people = _num(text, ['people','person','guests','members'], 2).clamp(1, 20);
      var budget = 25.0 * people;
      final bm = RegExp(r'(?:under|below|budget|max|within)\s*(?:a\$|\$)?\s*(\d+)').firstMatch(text);
      if (bm != null) budget = double.parse(bm.group(1)!);
      final veg = text.contains('veg') && !text.contains('non veg') && !text.contains('non-veg');
      final nonVeg = text.contains('non veg') || text.contains('non-veg') || text.contains('chicken') || text.contains('meat');
      final spicy = text.contains('spicy') && !text.contains('mild') && !text.contains('medium');
      final mild = text.contains('mild') || text.contains('medium') || text.contains('not spicy');

      var pool = [...MenuItem.dummyItems, ...TruganinaMenu.items]
          .where((i) => i.inStock && i.price > 0 && i.price <= budget)
          .where((i) => i.category != 'Sweets' && !i.category.contains('Bulk') && !i.category.contains('Jumbo'))
          .toList();
      if (veg) pool = pool.where((i) => i.isVegetarian).toList();
      if (nonVeg) pool = pool.where((i) => !i.isVegetarian).toList();
      if (spicy) pool.sort((a, b) => (b.isSpicy ? 1 : 0) - (a.isSpicy ? 1 : 0));
      if (mild) pool.sort((a, b) => (a.isSpicy ? 1 : 0) - (b.isSpicy ? 1 : 0));
      // Prefer mains/curries, then reasonable price
      pool.sort((a, b) {
        int rank(MenuItem i) => (i.category.contains('Curries') || i.category == 'Main Course') ? 0 : 1;
        final r = rank(a) - rank(b);
        return r != 0 ? r : b.price.compareTo(a.price);
      });

      final wanted = (people / 2).ceil().clamp(1, 6);
      final bundle = <MenuItem>[];
      var total = 0.0;
      for (final i in pool) {
        if (bundle.length >= wanted) break;
        if (bundle.any((e) => e.name == i.name)) continue;
        if (total + _cartReady(i).price <= budget) {
          bundle.add(i);
          total += _cartReady(i).price;
        }
      }
      if (bundle.isEmpty) {
        _addMsg('Sorry, I could not find items under A\$${budget.toStringAsFixed(0)}. '
            'Try a higher budget or tell me an item name.', false);
        return;
      }
      _pendingBundle = bundle;
      final lines = bundle.map((i) => '• ${i.name} — A\$${_cartReady(i).price.toStringAsFixed(2)}').join('\n');
      _addMsg('For $people people${veg ? ', veg' : ''}${spicy ? ', spicy' : mild ? ', medium/mild' : ''}, '
          'under A\$${budget.toStringAsFixed(0)}, I suggest:\n$lines\n'
          'Total A\$${total.toStringAsFixed(2)}. Shall I add these? Say Yes or tap Add.', false);
      return;
    }

    // Direct item add
    final item = _matchItem(text);
    if (item != null) {
      if (!item.inStock) { _addMsg('${item.name} is sold out right now.', false); return; }
      final qty = _num(text, [item.name.toLowerCase().split(' ').first, 'x'], 1);
      const words = {'one':1,'two':2,'three':3,'four':4,'five':5};
      var q = qty;
      for (final e in words.entries) {
        if (RegExp('\\b${e.key}\\b').hasMatch(text)) q = e.value;
      }
      cart.setMode('delivery');
      for (var i = 0; i < q.clamp(1, 20); i++) { cart.addItem(_cartReady(item)); }
      _addMsg('Added $q x ${_cartReady(item).name} to Pickup cart. '
          'Anything else? Say "show cart" for total.', false);
      return;
    }

    _addMsg('I can help with ordering. Try: "Dinner for 4 people, veg, medium spicy, under 80 dollars", '
        '"Add two butter chicken", "Remove butter chicken", or "Show cart".', false);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: Color(0xFFF7F3EF),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              decoration: const BoxDecoration(
                color: Color(0xFF173D2A),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(children: [
                const Icon(Icons.restaurant, color: Color(0xFFE8C766)),
                const SizedBox(width: 8),
                const Expanded(child: Text('Delhi Nights Assistant',
                    style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(14),
                itemCount: _msgs.length,
                itemBuilder: (_, i) {
                  final m = _msgs[i];
                  return Align(
                    alignment: m.user ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                      decoration: BoxDecoration(
                        color: m.user ? const Color(0xFF173D2A) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE3D5B8)),
                      ),
                      child: Text(m.text,
                          style: TextStyle(
                              color: m.user ? Colors.white : const Color(0xFF173D2A),
                              fontSize: 14, height: 1.35)),
                    ),
                  );
                },
              ),
            ),
            if (_pendingBundle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Row(children: [
                  Expanded(child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A)),
                    onPressed: () => _handle('yes add'),
                    child: const Text('Yes, Add'),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton(
                    onPressed: () => _handle('no'),
                    child: const Text('No'),
                  )),
                ]),
              ),
            if (_statusText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Row(children: [
                  Icon(Icons.mic, size: 16,
                      color: _listening ? Colors.red : const Color(0xFF173D2A)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_statusText,
                      style: TextStyle(
                          color: _listening ? Colors.red : const Color(0xFF173D2A),
                          fontSize: 13, fontWeight: FontWeight.w700))),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
              child: Row(children: [
                IconButton.filled(
                  style: IconButton.styleFrom(
                      backgroundColor: _listening ? Colors.red : const Color(0xFF173D2A)),
                  icon: Icon(_listening ? Icons.stop : Icons.mic_none, color: const Color(0xFFE8C766)),
                  onPressed: _listen,
                ),
                const SizedBox(width: 8),
                Expanded(child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(
                    hintText: _listening ? (_liveTranscript.isEmpty ? 'Listening... speak now' : _liveTranscript) : 'Type or tap mic...',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(99),
                        borderSide: const BorderSide(color: Color(0xFFE3D5B8))),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  onSubmitted: (v) {
                    if (v.trim().isEmpty) return;
                    _input.clear();
                    _handle(v.trim());
                  },
                )),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFFC9A227)),
                  icon: const Icon(Icons.send, color: Color(0xFF173D2A)),
                  onPressed: () {
                    final v = _input.text.trim();
                    if (v.isEmpty) return;
                    _input.clear();
                    _handle(v);
                  },
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

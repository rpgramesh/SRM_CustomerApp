import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/reserve_table_screen.dart';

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
        '"Add two butter chicken", or "Book a table tomorrow at 7 PM for two people".',
        false),
  ];
  bool _listening = false;
  bool _speechReady = false;
  String _liveTranscript = '';
  String _statusText = '';
  bool _handledFinal = false;
  List<MenuItem> _pendingBundle = [];
  DateTime? _pendingBookingWhen;
  int _pendingBookingGuests = 2;
  int _pendingBookingDuration = 90;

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


  int? _wordOrDigit(String text, List<String> keys) {
    const words = {'one':1,'two':2,'three':3,'four':4,'five':5,'six':6,'seven':7,'eight':8,'nine':9,'ten':10,'eleven':11,'twelve':12};
    for (final k in keys) {
      var m = RegExp('(\\d+)\\s*(?:$k)\\b').firstMatch(text);
      if (m != null) return int.parse(m.group(1)!);
      m = RegExp('(?:$k)\\s*(?:of\\s*)?(\\d+)').firstMatch(text);
      if (m != null) return int.parse(m.group(1)!);
      for (final e in words.entries) {
        if (RegExp('\\b${e.key}\\s+(?:$k)\\b').hasMatch(text)) return e.value;
        if (RegExp('(?:$k)\\s+(?:of\\s*)?${e.key}\\b').hasMatch(text)) return e.value;
      }
    }
    return null;
  }

  DateTime? _parseBookingDate(String text) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (text.contains('day after tomorrow')) return today.add(const Duration(days: 2));
    if (text.contains('tomorrow')) return today.add(const Duration(days: 1));
    if (text.contains('today') || text.contains('tonight')) return today;
    const months = {'jan':1,'feb':2,'mar':3,'apr':4,'may':5,'jun':6,'jul':7,'aug':8,'sep':9,'oct':10,'nov':11,'dec':12};
    var m = RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\b').firstMatch(text);
    if (m != null) {
      var d = DateTime(now.year, months[m.group(2)]!, int.parse(m.group(1)!));
      if (d.isBefore(today)) d = DateTime(now.year + 1, d.month, d.day);
      return d;
    }
    m = RegExp(r'\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+(\d{1,2})(?:st|nd|rd|th)?\b').firstMatch(text);
    if (m != null) {
      var d = DateTime(now.year, months[m.group(1)]!, int.parse(m.group(2)!));
      if (d.isBefore(today)) d = DateTime(now.year + 1, d.month, d.day);
      return d;
    }
    m = RegExp(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b').firstMatch(text);
    if (m != null) {
      final y = m.group(3) == null ? now.year : int.parse(m.group(3)!.length == 2 ? '20${m.group(3)}' : m.group(3)!);
      return DateTime(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    const days = {'monday':1,'tuesday':2,'wednesday':3,'thursday':4,'friday':5,'saturday':6,'sunday':7};
    for (final e in days.entries) {
      if (text.contains(e.key)) {
        var add = (e.value - today.weekday) % 7;
        if (add == 0 || text.contains('next ${e.key}')) add += 7;
        return today.add(Duration(days: add));
      }
    }
    return null;
  }

  ({int hour, int minute})? _parseBookingTime(String rawText) {
    final text = rawText.toLowerCase()
        .replaceAll('a.m.', 'am')
        .replaceAll('p.m.', 'pm');
    if (text.contains('noon')) return (hour: 12, minute: 0);
    if (text.contains('midnight')) return (hour: 0, minute: 0);
    final m = RegExp(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?(?![a-z])').allMatches(text).where((x) {
      // Ignore guest counts and durations.
      final after = text.substring(x.end).trimLeft();
      return !after.startsWith('people') && !after.startsWith('person') &&
          !after.startsWith('guest') && !after.startsWith('hour') &&
          !after.startsWith('minute');
    }).toList();
    // Prefer a time with am/pm, then one after "at".
    RegExpMatch? chosen;
    for (final x in m) { if (x.group(3) != null) { chosen = x; break; } }
    if (chosen == null) {
      final at = RegExp(r'\bat\s+(\d{1,2})(?::(\d{2}))?\b').firstMatch(text);
      if (at != null) {
        var h = int.parse(at.group(1)!);
        if (text.contains('evening') || text.contains('night') || h < 8) h += 12;
        return (hour: h % 24, minute: int.parse(at.group(2) ?? '0'));
      }
      return null;
    }
    var h = int.parse(chosen.group(1)!);
    final min = int.parse(chosen.group(2) ?? '0');
    final ap = chosen.group(3)!.replaceAll('.', '');
    if (ap == 'pm' && h < 12) h += 12;
    if (ap == 'am' && h == 12) h = 0;
    return (hour: h, minute: min);
  }

  bool _withinHours(Map<String, dynamic> store, DateTime start, DateTime end) {
    if (store['holidayClosed'] == true) return false;
    final hours = store['hours'];
    if (hours is! Map) return true;
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    for (final offset in [0, -1]) {
      final day = DateTime(start.year, start.month, start.day).add(Duration(days: offset));
      final text = hours[days[day.weekday - 1]]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) continue;
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length < 2) continue;
      final open = DateTime(day.year, day.month, day.day, int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
      var close = DateTime(day.year, day.month, day.day, int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
      if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
      if (!start.isBefore(open) && !end.isAfter(close)) return true;
    }
    return false;
  }

  String _fmtWhen(DateTime d) {
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    return '${days[d.weekday - 1]}, ${months[d.month - 1]} ${d.day} at $h12:${d.minute.toString().padLeft(2, '0')} $ap';
  }

  Future<void> _confirmBooking() async {
    final when = _pendingBookingWhen;
    if (when == null) return;
    final prefs = await SharedPreferences.getInstance();
    const p = 'reserve_selection_';
    await prefs.setString('${p}date',
        '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}');
    await prefs.setInt('${p}hour', when.hour);
    await prefs.setInt('${p}minute', when.minute);
    await prefs.setInt('${p}party', _pendingBookingGuests.clamp(1, 8));
    await prefs.setInt('${p}duration', _pendingBookingDuration);
    for (final k in ['table','capacity','tables','capacities','lockId','lockIds']) {
      await prefs.remove('$p$k');
    }
    _pendingBookingWhen = null;
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute(builder: (_) => const ReserveTableScreen()));
  }

  Future<void> _startBooking(String text) async {
    final date = _parseBookingDate(text);
    final time = _parseBookingTime(text);
    final guests = _wordOrDigit(text, ['people','person','guests','guest']) ??
        _wordOrDigit(text, ['party','table for','for']) ?? 2;
    var duration = 90;
    final dm = RegExp(r'(\d+(?:\.\d+)?)\s*(?:hours|hour|hrs|hr)\b').firstMatch(text);
    final wordDur = RegExp(r'\b(one|two|three)\s+(?:hours|hour)\b').firstMatch(text);
    if (dm != null) duration = (double.parse(dm.group(1)!) * 60).round();
    if (wordDur != null) duration = {'one':60,'two':120,'three':120}[wordDur.group(1)]!;
    final minDur = RegExp(r'(\d+)\s*(?:minutes|minute|mins|min)\b').firstMatch(text);
    if (minDur != null) duration = int.parse(minDur.group(1)!);
    duration = duration <= 60 ? 60 : duration <= 90 ? 90 : 120;
    if (date == null || time == null) {
      _addMsg('I can book that. Please tell me date and time, for example: '
          '"Book a table tomorrow at 7 PM for two people".', false);
      return;
    }
    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (when.isBefore(DateTime.now())) {
      _addMsg('${_fmtWhen(when)} is in the past. Please choose a future date and time.', false);
      return;
    }
    _pendingBookingWhen = when;
    _pendingBookingGuests = guests.clamp(1, 20);
    _pendingBookingDuration = duration;
    var warning = '';
    try {
      final snap = await FirebaseFirestore.instance.collection('storeSettings').doc('main').get();
      final store = snap.data() ?? {};
      if (store.isNotEmpty && !_withinHours(store, when, when.add(Duration(minutes: duration)))) {
        warning = '\nNote: this time looks outside opening hours, so Reserve may ask you to choose an available slot.';
      }
    } catch (_) {}
    if (!mounted) return;
    _addMsg('Table booking: ${_fmtWhen(when)}, $_pendingBookingGuests '
        '${_pendingBookingGuests == 1 ? 'person' : 'people'}, '
        '${duration == 60 ? '1 hour' : duration == 90 ? '1.5 hours' : '2 hours'}.$warning\n'
        'Shall I open Reserve with these details prefilled? You will select table and confirm payment there. Say Yes or tap Open Reserve.', false);
  }

  void _handle(String raw) {
    _addMsg(raw, true);
    final text = raw.toLowerCase()
        .replaceAll('a.m.', 'am')
        .replaceAll('p.m.', 'pm')
        .replaceAll('a. m.', 'am')
        .replaceAll('p. m.', 'pm')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final cart = context.read<CartProvider>();
    if (_pendingBookingWhen != null &&
        RegExp(r'\b(yes|open|ok|okay|sure|confirm|reserve)\b').hasMatch(text)) {
      _confirmBooking();
      return;
    }
    if (_pendingBookingWhen != null && RegExp(r'\b(no|cancel)\b').hasMatch(text)) {
      _pendingBookingWhen = null;
      _addMsg('No problem, table booking cancelled. Tell me another date and time if you like.', false);
      return;
    }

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
    if ((text.contains('table') || text.contains('reserve')) &&
        (text.contains('book') || text.contains('reserve') || text.contains('tomorrow') ||
         text.contains('today') || text.contains('people') || text.contains('guests'))) {
      _startBooking(text);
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
        '"Add two butter chicken", "Book a table tomorrow at 7 PM for two people", or "Show cart".', false);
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
            if (_pendingBundle.isNotEmpty || _pendingBookingWhen != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Row(children: [
                  Expanded(child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A)),
                    onPressed: () => _handle('yes add'),
                    child: Text(_pendingBookingWhen != null ? 'Yes, Open Reserve' : 'Yes, Add'),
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

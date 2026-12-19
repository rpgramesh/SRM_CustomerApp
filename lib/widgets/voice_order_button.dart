import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/elements_payment_screen.dart';
import '../screens/order_online_screen.dart';
import '../services/branch_service.dart';
import '../services/notification_service.dart';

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
        'Try: "What is butter chicken?", "Veg options", "Price of palak paneer", '
        '"Dinner for 4 people under 80 dollars", "My last order", or '
        '"Book a table tomorrow at 7 PM for two people", or '
        '"Change pickup time to 11:30".',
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
  Map<int, int> _pendingTables = {};
  String _pendingPayment = 'counter';
  bool _bookingBusy = false;
  bool _awaitingContact = false;
  bool _showOpenPickup = false;
  String _contactName = '';
  String _contactPhone = '';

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

  List<MenuItem> get _allItems {
    final byName = <String, MenuItem>{};
    for (final item in [...MenuItem.dummyItems, ...TruganinaMenu.items]) {
      final key = item.name.trim().toLowerCase();
      final existing = byName[key];
      // Prefer the entry with size variants so prices/sizes are complete.
      if (existing == null || (item.hasVariants && !existing.hasVariants)) {
        byName[key] = item;
      }
    }
    return byName.values.toList();
  }

  MenuItem? _matchItem(String text) {
    const stop = {'add','please','what','is','the','price','of','describe',
      'tell','me','about','how','much','ingredients','in','a','an','one',
      'two','three','four','five','order','item','dish','food','with'};
    final words = text.split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length > 2 && !stop.contains(w)).toSet();
    MenuItem? best;
    var bestScore = 0;
    for (final item in _allItems) {
      final name = item.name.trim().toLowerCase();
      var score = 0;
      if (text.contains(name)) score += 100;
      for (final w in name.split(RegExp(r'[^a-z0-9]+'))) {
        if (w.length > 3 && words.contains(w)) score += 14;
      }
      // Description / ingredient / category keywords, e.g. "creamy spinach".
      final hay = '${item.description} ${item.category}'.toLowerCase();
      for (final w in words) {
        if (w.length > 3 && hay.contains(w)) score += 6;
      }
      if (item.isVegetarian && (text.contains('veg') || text.contains('vegetarian'))) score += 4;
      if (item.isSpicy && text.contains('spicy')) score += 4;
      if (score > bestScore) { bestScore = score; best = item; }
    }
    return bestScore >= 12 ? best : null;
  }

  MenuItem _cartReady(MenuItem i) =>
      i.hasVariants ? i.withVariant(i.variants.first) : i;

  /// Picks the spoken size when present, e.g. "add 500g roasted kalakand".
  MenuItem _cartReadyFor(String text, MenuItem i) {
    if (!i.hasVariants) return i;
    final compact = text.replaceAll(' ', '');
    for (final v in i.variants) {
      if (compact.contains(v.label.toLowerCase().replaceAll(' ', ''))) {
        return i.withVariant(v);
      }
    }
    return _cartReady(i);
  }

  String _priceText(MenuItem i) {
    if (i.hasVariants) {
      return i.variants
          .map((v) => '${v.label} A\$${v.price.toStringAsFixed(2)}')
          .join(', ');
    }
    return 'A\$${i.price.toStringAsFixed(2)}';
  }

  String _describeItem(MenuItem i) {
    final desc = i.description.trim();
    final tags = <String>[
      i.category,
      if (i.isVegetarian) 'vegetarian',
      if (i.isSpicy) 'spicy',
      if (!i.inStock) 'sold out right now',
    ].join(' · ');
    final body = desc.isEmpty
        ? 'No description is saved for this item in the menu.'
        : desc;
    return '${i.name} — $body\n$tags\nPrice: ${_priceText(i)}'
        '${i.inStock ? '\nSay "add ${i.name.toLowerCase()}" if you want it.' : ''}';
  }

  String _listItems(String title, List<MenuItem> items) {
    final shown = items.where((i) => i.inStock).take(8).toList();
    if (shown.isEmpty) return 'Sorry, I could not find $title in the menu right now.';
    final lines = shown
        .map((i) => '• ${i.name} — ${_priceText(i)}')
        .join('\n');
    return '$title:\n$lines\nSay an item name to hear its description, or "add" plus the name to order.';
  }

  Future<void> _showOrderHistory({bool reorderLast = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _addMsg('Please sign in first, then ask "my last order" and I can show your order name, items, total and status.', false);
      return;
    }
    _addMsg('Checking your orders...', false);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: user.uid)
          .get();
      final docs = snap.docs.toList()
        ..sort((a, b) {
          DateTime t(Map<String, dynamic> d) {
            final v = d['orderTime'] ?? d['createdAt'];
            if (v is Timestamp) return v.toDate();
            return DateTime.tryParse(v?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
          }
          return t(b.data()).compareTo(t(a.data()));
        });
      if (!mounted) return;
      if (docs.isEmpty) {
        _addMsg('No previous orders found for your account yet. Tell me an item name and I will add it to your Pickup cart.', false);
        return;
      }
      String orderLine(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        final d = doc.data();
        final rawItems = (d['items'] as List?) ?? const [];
        final names = rawItems.whereType<Map>().map((it) {
          final qty = it['quantity'] ?? 1;
          return '$qty x ${it['name'] ?? 'item'}';
        }).join(', ');
        final total = (d['totalAmount'] as num?)?.toDouble() ?? 0;
        final status = (d['status'] ?? 'pending').toString();
        final branch = (d['branchName'] ?? '').toString();
        return 'Order ${doc.id}: $names. Total A\$${total.toStringAsFixed(2)}, status $status'
            '${branch.isEmpty ? '' : ', $branch branch'}.';
      }
      if (reorderLast) {
        final d = docs.first.data();
        final rawItems = (d['items'] as List?) ?? const [];
        final cart = context.read<CartProvider>();
        cart.setMode('delivery'); // internal Pickup cart mode
        var added = 0;
        for (final raw in rawItems.whereType<Map>()) {
          final name = (raw['name'] ?? '').toString().toLowerCase();
          final match = _matchItem(name);
          if (match == null || !match.inStock) continue;
          final qty = (raw['quantity'] as num?)?.toInt() ?? 1;
          for (var i = 0; i < qty.clamp(1, 20); i++) {
            cart.addItem(_cartReady(match));
          }
          added++;
        }
        _addMsg(added == 0
            ? 'I found your last order, but those items are not available to reorder right now. ${orderLine(docs.first)}'
            : 'Reorder added to Pickup cart from your last order. ${orderLine(docs.first)} Say "show cart" for the new total.', false);
        return;
      }
      final lines = docs.take(3).map(orderLine).join('\n');
      _addMsg('Your recent orders:\n$lines\nSay "reorder my last order" to add the latest items again.', false);
    } catch (e) {
      if (mounted) _addMsg('Sorry, I could not read your orders: $e', false);
    }
  }

  /// Menu knowledge questions. Returns true when handled.
  bool _handleKnowledge(String text) {
    // Order history / reorder phrases
    if (text.contains('reorder') ||
        text.contains('order again') ||
        text.contains('same order') ||
        text.contains('last order') ||
        text.contains('my orders') ||
        text.contains('order history') ||
        text.contains('previous order') ||
        text.contains('order name') ||
        text.contains('order details')) {
      _showOrderHistory(
          reorderLast: text.contains('reorder') ||
              text.contains('order again') ||
              text.contains('same order'));
      return true;
    }
    // Categories
    if (text.contains('categories') || text.contains('menu sections') ||
        text == 'menu' || text.contains('what do you have')) {
      final cats = _allItems.map((i) => i.category).toSet().toList()..sort();
      _addMsg('Our menu categories: ${cats.join(', ')}.\n'
          'Ask "veg options", "spicy items", "sweets", "tiffin packs", or an item name like "what is butter chicken?"', false);
      return true;
    }
    // Category / attribute lists (only when not adding a specific item)
    final isAdd = text.startsWith('add ') || text.contains(' add ');
    if (!isAdd) {
      if (text.contains('tiffin pack')) {
        _addMsg(_listItems('Tiffin Packs',
            _allItems.where((i) => i.category == 'Tiffin Packs').toList()), false);
        return true;
      }
      if (text.contains('tiffin')) {
        _addMsg(_listItems('Tiffin Curries',
            _allItems.where((i) => i.category == 'Tiffin Curries').toList()), false);
        return true;
      }
      if (text.contains('sweet') || text.contains('dessert')) {
        _addMsg(_listItems('Sweets',
            _allItems.where((i) => i.category == 'Sweets' || i.category == 'Desserts').toList()), false);
        return true;
      }
      if (text.contains('snack')) {
        _addMsg(_listItems('Snacks',
            _allItems.where((i) => i.category == 'Snacks').toList()), false);
        return true;
      }
      if (text.contains('bulk') || text.contains('jumbo') || text.contains('catering')) {
        _addMsg(_listItems('Bulk and Jumbo Packs',
            _allItems.where((i) => i.category.contains('Bulk') || i.category.contains('Jumbo')).toList()), false);
        return true;
      }
      if ((text.contains('veg') || text.contains('vegetarian')) &&
          (text.contains('option') || text.contains('items') ||
           text.contains('dishes') || text.contains('what'))) {
        _addMsg(_listItems('Vegetarian options',
            _allItems.where((i) => i.isVegetarian && i.category != 'Sweets').toList()), false);
        return true;
      }
      if (text.contains('spicy') &&
          (text.contains('option') || text.contains('items') ||
           text.contains('dishes') || text.contains('what'))) {
        _addMsg(_listItems('Spicy items',
            _allItems.where((i) => i.isSpicy).toList()), false);
        return true;
      }
    }
    // Describe / price / ingredient questions about one item
    final asksInfo = text.contains('what is') || text.contains('describe') ||
        text.contains('tell me about') || text.contains('price') ||
        text.contains('how much') || text.contains('ingredients') ||
        text.contains('made of') || text.contains('details of');
    if (asksInfo) {
      final item = _matchItem(text);
      if (item == null) {
        _addMsg('Which item? Say the name, for example "what is butter chicken?" or "price of palak paneer".', false);
      } else {
        _addMsg(_describeItem(item), false);
      }
      return true;
    }
    // Recommend by description / ingredient keywords
    if ((text.contains('recommend') || text.contains('suggest') ||
         text.contains('something with') || text.contains('anything with')) &&
        !text.contains('dinner') && !text.contains('people')) {
      final item = _matchItem(text);
      if (item != null) {
        _addMsg('You may like this:\n${_describeItem(item)}', false);
        return true;
      }
    }
    return false;
  }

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

  String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _timeLabel(DateTime d) {
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h12:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }
  String get _tablesLabel =>
      (_pendingTables.keys.toList()..sort()).map((t) => 'Table $t').join(' + ');
  int get _tablesCapacity => _pendingTables.values.fold(0, (a, b) => a + b);

  // Smallest available table/combination whose capacity covers guests.
  Future<Map<int, int>?> _autoSelectTables(DateTime when, int guests, int duration) async {
    await BranchService.load();
    final end = when.add(Duration(minutes: duration));
    final tablesSnap = await FirebaseFirestore.instance
        .collection('restaurantTables').orderBy('number').get();
    final configured = <int, int>{};
    for (final d in tablesSnap.docs) {
      final data = d.data();
      if (data['active'] == false) continue;
      final n = data['number']; final c = data['capacity'];
      if (n is num && c is num) configured[n.toInt()] = c.toInt();
    }
    if (configured.isEmpty) return null;
    final booked = <int>{};
    final resSnap = await FirebaseFirestore.instance.collection('reservations')
        .where('date', isEqualTo: _dateKey(when)).get();
    for (final d in resSnap.docs) {
      final data = d.data();
      final status = (data['status'] ?? 'pending').toString().toLowerCase();
      if (status == 'cancelled' || status == 'completed' || status == 'released') continue;
      if ((data['branchId'] ?? 'cobblebank').toString() != BranchService.current.id) continue;
      DateTime? start;
      final ts = data['reservationAt'];
      if (ts is Timestamp) start = ts.toDate();
      if (start == null) continue;
      final dur = (data['durationMinutes'] as num?)?.toInt() ?? 90;
      if (!(when.isBefore(start.add(Duration(minutes: dur))) && start.isBefore(end))) continue;
      final raw = data['tableNumbers'];
      if (raw is List) {
        for (final v in raw) { if (v is num) booked.add(v.toInt()); }
      } else if (data['tableNumber'] is num) {
        booked.add((data['tableNumber'] as num).toInt());
      }
    }
    // Table locks for this exact slot also block (own locks excluded).
    final uid = FirebaseAuth.instance.currentUser?.uid;
    for (final t in configured.keys) {
      final lockId = '${_dateKey(when)}_table${t}_${when.hour.toString().padLeft(2, '0')}${when.minute.toString().padLeft(2, '0')}';
      try {
        final lock = await FirebaseFirestore.instance.collection('tableLocks').doc(lockId).get();
        if (lock.exists && lock.data()?['userId']?.toString() != uid) booked.add(t);
      } catch (_) {}
    }
    final free = configured.entries.where((e) => !booked.contains(e.key)).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    Map<int, int>? best;
    var bestExcess = 1 << 30;
    void search(int i, Map<int, int> cur, int cap) {
      if (cap >= guests) {
        final excess = cap - guests;
        if (best == null || cur.length < best!.length ||
            (cur.length == best!.length && excess < bestExcess)) {
          best = Map.of(cur); bestExcess = excess;
        }
        return;
      }
      if (i >= free.length || (best != null && cur.length >= best!.length)) return;
      cur[free[i].key] = free[i].value;
      search(i + 1, cur, cap + free[i].value);
      cur.remove(free[i].key);
      search(i + 1, cur, cap);
    }
    search(0, {}, 0);
    return best;
  }

  void _showBookingConfirmation() {
    final when = _pendingBookingWhen;
    if (when == null) return;
    final cart = context.read<CartProvider>();
    final previousMode = cart.mode;
    cart.setMode('reserve');
    final items = cart.items.values.toList();
    final total = cart.totalAmount;
    cart.setMode(previousMode);
    final itemLines = items.isEmpty
        ? 'No pre-order items yet.'
        : items.map((i) => '${i.quantity} x ${i.name}').join(', ');
    _addMsg('I found $_tablesLabel (capacity $_tablesCapacity) for '
        '$_pendingBookingGuests guest(s) at ${BranchService.current.name}.\n'
        '${_fmtWhen(when)}, ${_pendingBookingDuration == 60 ? '1 hour' : _pendingBookingDuration == 90 ? '1.5 hours' : '2 hours'}.\n'
        'Pre-order: $itemLines\nTotal: A\$${total.toStringAsFixed(2)}\n'
        'Payment: ${_pendingPayment == 'pay_now' ? 'Pay Now (secure card page)' : 'Pay at Counter'}.\n'
        '${items.isEmpty ? 'Reserve needs at least one pre-order item, same rule as Reserve page. Tell me an item to add, for example "Add butter chicken", then I will confirm here. ' : ''}'
        'Say "Confirm booking", "Pay now", "Pay at counter", or "No".', false);
  }

  Future<void> _persistPendingSelection(List<String> lockIds) async {
    final when = _pendingBookingWhen!;
    final prefs = await SharedPreferences.getInstance();
    const p = 'reserve_selection_';
    final tables = _pendingTables.keys.toList()..sort();
    await prefs.setString('${p}date', _dateKey(when));
    await prefs.setInt('${p}hour', when.hour);
    await prefs.setInt('${p}minute', when.minute);
    await prefs.setInt('${p}party', _pendingBookingGuests.clamp(1, 8));
    await prefs.setInt('${p}duration', _pendingBookingDuration);
    await prefs.setString('${p}payment', _pendingPayment);
    await prefs.setInt('${p}table', tables.first);
    await prefs.setInt('${p}capacity', _tablesCapacity);
    await prefs.setStringList('${p}tables', tables.map((e) => '$e').toList());
    await prefs.setStringList('${p}capacities',
        tables.map((t) => '${_pendingTables[t]}').toList());
    await prefs.setString('${p}lockId', lockIds.first);
    await prefs.setStringList('${p}lockIds', lockIds);
  }

  Future<void> _confirmBookingInChat() async {
    final when = _pendingBookingWhen;
    if (when == null || _bookingBusy) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _addMsg('Please sign in first, then say "Confirm booking" again. '
          'Your table details are kept here.', false);
      return;
    }
    final cart = context.read<CartProvider>();
    cart.setMode('reserve');
    final items = cart.items.values.map((i) => {
          'id': i.id, 'name': i.name, 'price': i.price, 'imageUrl': i.imageUrl,
          'quantity': i.quantity, 'total': i.price * i.quantity,
        }).toList();
    final total = cart.totalAmount;
    if (items.isEmpty) {
      _addMsg('Reserve needs at least one pre-order item, same rule as the '
          'Reserve page, so I cannot confirm a table-only booking. '
          'Tell me an item to add, for example "Add butter chicken".', false);
      return;
    }
    // Contact details from profile, same sources as Reserve form.
    var name = _contactName.isNotEmpty ? _contactName : (user.displayName ?? '');
    var phone = _contactPhone.isNotEmpty ? _contactPhone : (user.phoneNumber ?? '');
    var email = user.email ?? '';
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data() ?? const <String, dynamic>{};
      String pick(List<String> keys) {
        for (final k in keys) {
          final v = data[k];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
        return '';
      }
      if (name.isEmpty) name = pick(['fullName', 'name', 'displayName']);
      if (phone.isEmpty) phone = pick(['phoneNumber', 'phone']);
      if (email.isEmpty) email = pick(['email']);
    } catch (_) {}
    if (name.isEmpty || phone.isEmpty) {
      _awaitingContact = true;
      _addMsg('Almost done. Please type your name and mobile number, '
          'for example "Ramesh 04xx xxx xxx", then I will confirm here.', false);
      return;
    }
    _bookingBusy = true;
    try {
      // Re-check availability right before confirming.
      final tables = await _autoSelectTables(when, _pendingBookingGuests, _pendingBookingDuration);
      if (tables == null || tables.isEmpty) {
        _addMsg('Sorry, no table is available for $_pendingBookingGuests guest(s) '
            'at ${_fmtWhen(when)} now. Please tell me another time.', false);
        _pendingBookingWhen = null; _pendingTables = {};
        return;
      }
      _pendingTables = tables;
      final tableList = tables.keys.toList()..sort();
      final lockIds = tableList.map((t) =>
          '${_dateKey(when)}_table${t}_${when.hour.toString().padLeft(2, '0')}${when.minute.toString().padLeft(2, '0')}').toList();
      await _persistPendingSelection(lockIds);
      for (var i = 0; i < lockIds.length; i++) {
        await FirebaseFirestore.instance.collection('tableLocks').doc(lockIds[i]).set({
          'tableNumber': tableList[i], 'tableNumbers': tableList,
          'date': _dateKey(when), 'time': _timeLabel(when), 'userId': user.uid,
          'createdAt': FieldValue.serverTimestamp()});
      }
      var paymentIntentId = '';
      if (_pendingPayment == 'pay_now') {
        if (!mounted) return;
        final result = await Navigator.push<Object?>(context, MaterialPageRoute(
          builder: (_) => ElementsPaymentScreen(
            fixedAmount: total, fixedTitle: '$_tablesLabel Reservation')));
        final ok = result == true || (result is Map && result['success'] == true);
        paymentIntentId = result is Map ? result['paymentIntentId']?.toString() ?? '' : '';
        if (!ok || paymentIntentId.isEmpty) {
          if (mounted) _addMsg('Payment not completed. $_tablesLabel selection is '
              'kept, say "Confirm booking" to try payment again.', false);
          return;
        }
      }
      await BranchService.load();
      final doc = await FirebaseFirestore.instance.collection('reservations').add({
        ...BranchService.orderFields,
        'tableNumber': tableList.first,
        'tableNumbers': tableList,
        'tableCapacities': tableList.map((t) => tables[t] ?? 0).toList(),
        'totalCapacity': _tablesCapacity,
        'tableCapacity': _tablesCapacity,
        'durationMinutes': _pendingBookingDuration,
        'tableLockId': lockIds.first, 'tableLockIds': lockIds,
        'userId': user.uid,
        'customerName': name, 'customerPhone': phone, 'customerEmail': email,
        'partySize': _pendingBookingGuests,
        'reservationAt': Timestamp.fromDate(when),
        'date': _dateKey(when), 'time': _timeLabel(when),
        'specialRequests': '',
        'items': items, 'itemsTotal': total,
        'promoCode': '', 'promoDiscount': 0, 'memberMoneyDiscount': 0,
        'giftCardDiscount': 0, 'payableTotal': total,
        'paymentMethod': _pendingPayment,
        'paymentStatus': _pendingPayment == 'pay_now' ? 'paid' : 'unpaid',
        'paymentIntentId': paymentIntentId,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      try {
        await NotificationService().notifyAdmin(
          type: 'reservation', title: 'New table reservation',
          body: '$name - $_tablesLabel for $_pendingBookingGuests, '
              '${_fmtWhen(when)} - ${items.length} pre-order item(s) '
              'A\$${total.toStringAsFixed(2)}',
          orderId: doc.id, dedupeKey: 'reservation_${doc.id}');
      } catch (_) {}
      final receiptTables = _tablesLabel;
      cart.clear(); // reserve cart
      final prefs = await SharedPreferences.getInstance();
      for (final k in ['table','capacity','tables','capacities','date','hour',
          'minute','party','duration','payment','lockId','lockIds']) {
        await prefs.remove('reserve_selection_$k');
      }
      _pendingBookingWhen = null; _pendingTables = {}; _awaitingContact = false;
      if (mounted) {
        _addMsg('✅ Booking confirmed in chat!\n'
            'Reservation ID: ${doc.id.substring(0, 8)}\n'
            '$receiptTables for $_pendingBookingGuests guest(s), '
            '${BranchService.current.name}\n${_fmtWhen(when)}\n'
            'Pre-order total A\$${total.toStringAsFixed(2)} - '
            '${_pendingPayment == 'pay_now' ? 'Paid online' : 'Pay at Counter'}.\n'
            'We keep your items ready on arrival. See My Orders for details.', false);
      }
    } catch (e) {
      if (mounted) _addMsg('Sorry, booking could not be completed: $e. '
          'Your details are kept, say "Confirm booking" to retry.', false);
    } finally {
      _bookingBusy = false;
    }
  }


  /// Pickup time commands, e.g. "change pickup time from 10:30 to 11:30",
  /// "set pickup tomorrow at 7 pm", "pickup in 30 minutes".
  /// Returns true when handled. Saved selection is shared with Pickup screen.
  Future<bool> _handlePickupTime(String text) async {
    final isPickupTime = text.contains('pickup') &&
        (text.contains('time') || text.contains('change') ||
         text.contains('set ') || text.contains('move') ||
         text.contains('reschedule') || text.contains('schedule') ||
         RegExp(r'\bin\s+\d+\s*(minutes|minute|mins|min|hours|hour)\b').hasMatch(text) ||
         RegExp(r'\bpickup\s+(at|for)\s+\d').hasMatch(text));
    if (!isPickupTime) return false;

    if (text.contains('my order') || text.contains('paid order') ||
        text.contains('already ordered') || text.contains('already paid') ||
        text.contains('order i placed')) {
      _addMsg('I can change the pickup time for a new order before checkout, '
          'but a paid/placed order pickup time cannot be changed in the app. '
          'Please contact the restaurant so the kitchen can update it safely.', false);
      return true;
    }

    final now = DateTime.now();
    DateTime? when;
    final rel = RegExp(r'\bin\s+(\d+|one|two|three|four|five|ten|fifteen|twenty|thirty|forty|sixty)\s*(minutes|minute|mins|min|hours|hour|hrs|hr)\b')
        .firstMatch(text);
    if (rel != null) {
      const words = {'one':1,'two':2,'three':3,'four':4,'five':5,'ten':10,
        'fifteen':15,'twenty':20,'thirty':30,'forty':40,'sixty':60};
      final n = int.tryParse(rel.group(1)!) ?? words[rel.group(1)!] ?? 0;
      final isHours = rel.group(2)!.startsWith('hour') || rel.group(2)!.startsWith('hr');
      when = now.add(Duration(minutes: isHours ? n * 60 : n));
    } else {
      final times = RegExp(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?(?![a-z])')
          .allMatches(text).where((x) {
        final after = text.substring(x.end).trimLeft();
        return !after.startsWith('people') && !after.startsWith('person') &&
            !after.startsWith('guest') && !after.startsWith('minute') &&
            !after.startsWith('dollar');
      }).toList();
      // "from 10:30 to 11:30": new time is the last time spoken.
      // A bare number with no colon and no am/pm is not a time.
      final usable = times.where((x) => x.group(2) != null || x.group(3) != null).toList();
      if (usable.isEmpty) {
        _addMsg('What pickup time would you like? For example: '
            '"Change pickup time to 11:30", "Pickup tomorrow at 7 PM", '
            'or "Pickup in 30 minutes".', false);
        return true;
      }
      final chosen = usable.last;
      var hour = int.parse(chosen.group(1)!);
      final minute = int.parse(chosen.group(2) ?? '0');
      final ap = chosen.group(3);
      final baseDate = _parseBookingDate(text) ??
          DateTime(now.year, now.month, now.day);
      final explicitDate = text.contains('tomorrow') || text.contains('today') ||
          text.contains('tonight') || _parseBookingDate(text) != null;
      if (ap != null) {
        if (ap == 'pm' && hour < 12) hour += 12;
        if (ap == 'am' && hour == 12) hour = 0;
        when = DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
        if (!explicitDate && !when.isAfter(now.add(const Duration(minutes: 10)))) {
          when = when.add(const Duration(days: 1));
        }
      } else {
        // No am/pm: pick the next future reading, e.g. at 10:01 AM
        // "11:30" means today 11:30 AM, "7:30" means today 7:30 PM.
        final candidates = <DateTime>[];
        for (final dayOffset in [0, 1]) {
          final d = baseDate.add(Duration(days: dayOffset));
          for (final h in {hour % 24, (hour % 12) + 12}) {
            candidates.add(DateTime(d.year, d.month, d.day, h, minute));
          }
        }
        candidates.sort();
        when = candidates.firstWhere(
            (c) => c.isAfter(now.add(const Duration(minutes: 10))),
            orElse: () => candidates.last);
        if (explicitDate) {
          final sameDay = candidates.where((c) =>
              c.year == baseDate.year && c.month == baseDate.month &&
              c.day == baseDate.day &&
              c.isAfter(now.add(const Duration(minutes: 10)))).toList();
          if (sameDay.isNotEmpty) when = sameDay.first;
        }
      }
    }

    if (when == null || !when.isAfter(now.add(const Duration(minutes: 10)))) {
      _addMsg('Pickup needs at least 15-20 minutes preparation. '
          'Please choose a future time, for example "pickup in 30 minutes".', false);
      return true;
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('storeSettings').doc('main').get();
      final store = snap.data() ?? {};
      if (store.isNotEmpty && !_withinHours(store, when, when)) {
        _addMsg('${_fmtWhen(when)} is outside opening hours, so I have not '
            'changed your pickup time. Please tell me a time inside opening hours, '
            'for example "change pickup time to 11:30".', false);
        return true;
      }
    } catch (_) {}
    if (!mounted) return true;
    final prefs = await SharedPreferences.getInstance();
    final oldIso = prefs.getString('pickup_time_iso');
    final old = oldIso == null ? null : DateTime.tryParse(oldIso);
    await prefs.setString('pickup_time_iso', when.toIso8601String());
    setState(() => _showOpenPickup = true);
    final spokenOld = RegExp(r'from\s+(\d{1,2}:\d{2}\s*(?:am|pm)?)\s+to\b').firstMatch(text)?.group(1);
    _addMsg('Pickup time changed${old != null && old.isAfter(now) ? ' from ${_fmtWhen(old)}' : spokenOld != null ? ' from $spokenOld' : ''} '
        'to ${_fmtWhen(when)}. It is saved for your Pickup order before checkout. '
        'Tap Open Pickup below to check items and schedule.', false);
    return true;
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
  "Book a table tomorrow at 7 PM for two people", or '
        '"Change pickup time to 11:30".', false);
      return;
    }
    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (when.isBefore(DateTime.now())) {
      _addMsg('${_fmtWhen(when)} is in the past. Please choose a future date and time.', false);
      return;
    }
    if (text.contains('pay now') || text.contains('pay online')) _pendingPayment = 'pay_now';
    if (text.contains('pay at counter') || text.contains('counter')) _pendingPayment = 'counter';
    try {
      final snap = await FirebaseFirestore.instance.collection('storeSettings').doc('main').get();
      final store = snap.data() ?? {};
      if (store.isNotEmpty && !_withinHours(store, when, when.add(Duration(minutes: duration)))) {
        _addMsg('${_fmtWhen(when)} is outside opening hours, and booking must '
            'finish before closing. Please tell me a time inside opening hours.', false);
        return;
      }
    } catch (_) {}
    _addMsg('Checking available tables for ${_fmtWhen(when)}...', false);
    Map<int, int>? tables;
    try {
      tables = await _autoSelectTables(when, guests.clamp(1, 20), duration);
    } catch (e) {
      if (mounted) _addMsg('Sorry, I could not check tables: $e', false);
      return;
    }
    if (!mounted) return;
    if (tables == null || tables.isEmpty) {
      _addMsg('Sorry, no available table for ${guests.clamp(1, 20)} guest(s) at '
          '${_fmtWhen(when)}. Please tell me another date or time.', false);
      return;
    }
    _pendingBookingWhen = when;
    _pendingBookingGuests = guests.clamp(1, 20);
    _pendingBookingDuration = duration;
    _pendingTables = tables;
    _showBookingConfirmation();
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
    if (_awaitingContact && _pendingBookingWhen != null) {
      final phoneMatch = RegExp(r'(\+?\d[\d\s]{7,}\d)').firstMatch(raw);
      if (phoneMatch != null) {
        _contactPhone = phoneMatch.group(1)!.replaceAll(' ', '');
        _contactName = raw.replaceAll(phoneMatch.group(1)!, '').trim();
        _awaitingContact = false;
        _confirmBookingInChat();
        return;
      }
      _addMsg('Please type name and mobile number, for example "Ramesh 04xx xxx xxx".', false);
      return;
    }
    if (_pendingBookingWhen != null &&
        (text.contains('pay now') || text.contains('pay online'))) {
      _pendingPayment = 'pay_now';
      _showBookingConfirmation();
      return;
    }
    if (_pendingBookingWhen != null && text.contains('pay at counter')) {
      _pendingPayment = 'counter';
      _showBookingConfirmation();
      return;
    }
    if (_pendingBookingWhen != null &&
        RegExp(r'\b(yes|ok|okay|sure|confirm|book it)\b').hasMatch(text)) {
      _confirmBookingInChat();
      return;
    }
    if (_pendingBookingWhen != null && RegExp(r'\b(no|cancel)\b').hasMatch(text)) {
      _pendingBookingWhen = null; _pendingTables = {};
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

    if (text.contains('pickup')) {
      _handlePickupTime(text).then((handled) {
        if (!handled && mounted) {
          _addMsg('For pickup: say "change pickup time to 11:30", '
              'or tap Pickup tab, check items, then Schedule and pay by card or saved card.', false);
        }
      });
      return;
    }
    if (_handleKnowledge(text)) return;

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
    if (text.contains('checkout') || text.contains('pay')) {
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
      cart.setMode(_pendingBookingWhen != null ? 'reserve' : 'delivery');
      final ready = _cartReadyFor(text, item);
      for (var i = 0; i < q.clamp(1, 20); i++) { cart.addItem(ready); }
      if (_pendingBookingWhen != null) {
        _addMsg('Added $q x ${ready.name} as pre-order item.', false);
        _showBookingConfirmation();
      } else {
        _addMsg('Added $q x ${ready.name} to Pickup cart. '
            'Anything else? Say "show cart" for total.', false);
      }
      return;
    }

    _addMsg('I can help with menu and ordering. Try: "What is butter chicken?", "Veg options", '
        '"Price of palak paneer", "Dinner for 4 people under 80 dollars", "My last order", '
        '"Book a table tomorrow at 7 PM for two people", or "Show cart".', false);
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
            if (_showOpenPickup)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A)),
                  icon: const Icon(Icons.storefront, color: Color(0xFFE8C766)),
                  label: const Text('Open Pickup'),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const OrderOnlineScreen()));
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
                    child: Text(_pendingBookingWhen != null ? 'Confirm Booking' : 'Yes, Add'),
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

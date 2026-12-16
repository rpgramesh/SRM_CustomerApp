import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

bool storeWithinOpeningHours(Map<String, dynamic> store) {
  final hours = store['hours'];
  if (hours is! Map) return false;
  const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
  final now = DateTime.now();
  // Check today and yesterday (yesterday may close after midnight, e.g. 11:00-02:00).
  for (final offset in [0, -1]) {
    final day = now.add(Duration(days: offset));
    final text = hours[days[day.weekday - 1]]?.toString() ?? '';
    final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
    if (m.length < 2) continue;
    var open = DateTime(day.year, day.month, day.day, int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
    var close = DateTime(day.year, day.month, day.day, int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
    if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
    if (!now.isBefore(open) && now.isBefore(close)) return true;
  }
  return false;
}

bool storeEffectivelyClosed(Map<String, dynamic> store) =>
    store['holidayClosed'] == true || !storeWithinOpeningHours(store);

class StoreCountdownBanner extends StatefulWidget {
  const StoreCountdownBanner({super.key});
  @override
  State<StoreCountdownBanner> createState() => _StoreCountdownBannerState();
}

class _StoreCountdownBannerState extends State<StoreCountdownBanner> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _countdown(String openingTime, String closingTime) {
    DateTime at(String time, int addDays) {
      final parts = time.split(':');
      return DateTime(_now.year, _now.month, _now.day,
          int.tryParse(parts[0]) ?? 11,
          parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0).add(Duration(days: addDays));
    }
    final openToday = at(openingTime, 0);
    var closeToday = at(closingTime, 0);
    if (!closeToday.isAfter(openToday)) closeToday = closeToday.add(const Duration(days: 1));
    if (!_now.isBefore(openToday) && _now.isBefore(closeToday)) {
      return 'Opening time $openingTime reached - store will open shortly';
    }
    final open = _now.isBefore(openToday) ? openToday : at(openingTime, 1);
    final diff = open.difference(_now);
    return 'Opens at $openingTime - ${diff.inHours}h ${(diff.inMinutes % 60).toString().padLeft(2, '0')}m ${(diff.inSeconds % 60).toString().padLeft(2, '0')}s remaining';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots(),
      builder: (context, snap) {
        final store = snap.data?.data() ?? const <String, dynamic>{};
        final closed = storeEffectivelyClosed(store);
        final busy = store['busyMode'] == true;
        if (!closed && !busy) return const SizedBox();
        var openingTime = store['openingTime']?.toString() ?? '11:00';
        var closingTime = '22:00';
        final hours = store['hours'];
        if (hours is Map) {
          const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
          final today = hours[days[_now.weekday - 1]]?.toString() ?? '';
          final matches = RegExp(r'(\d{1,2}:\d{2})').allMatches(today).toList();
          if (matches.isNotEmpty) openingTime = matches.first.group(1)!;
          if (matches.length > 1) closingTime = matches[1].group(1)!;
        }
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: closed ? const Color(0xFFFDE8E8) : const Color(0xFFFFF3E0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              closed
                  ? 'Delhi Nights is currently closed. Please order when we reopen.'
                  : 'Busy mode: orders may take longer than usual.',
              style: TextStyle(fontWeight: FontWeight.w700,
                  color: closed ? const Color(0xFFB3261E) : const Color(0xFF8A5A00)),
            ),
            if (closed)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('⏰ ${_countdown(openingTime, closingTime)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFB3261E))),
              ),
          ]),
        );
      },
    );
  }
}

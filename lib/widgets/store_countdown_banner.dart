import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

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

  String _countdown(String openingTime) {
    final parts = openingTime.split(':');
    if (parts.length != 2) return '';
    final hour = int.tryParse(parts[0]) ?? 11;
    final minute = int.tryParse(parts[1]) ?? 0;
    var open = DateTime(_now.year, _now.month, _now.day, hour, minute);
    if (!open.isAfter(_now)) open = open.add(const Duration(days: 1));
    final diff = open.difference(_now);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    final sec = diff.inSeconds % 60;
    return 'Opens at $openingTime - ${h}h ${m.toString().padLeft(2, '0')}m ${sec.toString().padLeft(2, '0')}s remaining';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots(),
      builder: (context, snap) {
        final store = snap.data?.data() ?? const <String, dynamic>{};
        final closed = store['isOpen'] == false || store['holidayClosed'] == true;
        final busy = store['busyMode'] == true;
        if (!closed && !busy) return const SizedBox();
        var openingTime = store['openingTime']?.toString() ?? '11:00';
        final hours = store['hours'];
        if (hours is Map) {
          const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
          final today = hours[days[_now.weekday - 1]]?.toString() ?? '';
          final match = RegExp(r'(\d{1,2}:\d{2})').firstMatch(today);
          if (match != null) openingTime = match.group(1)!;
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
                child: Text('⏰ ${_countdown(openingTime)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFB3261E))),
              ),
          ]),
        );
      },
    );
  }
}

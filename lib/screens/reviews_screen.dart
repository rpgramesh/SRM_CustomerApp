import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/stripe_config_service.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/widgets_1/customNavBar.dart';

/// My Reviews: real reviews from Firestore reviews collection.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _filter = 0; // 0 = All, otherwise star rating

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'Reviews'),
      body: Column(children: [
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF173D2A),
            unselectedLabelColor: const Color(0xFF5F6F66),
            indicatorColor: const Color(0xFFC9A227),
            indicatorWeight: 3,
            tabs: const [
              Tab(text: 'Google Reviews'),
              Tab(text: 'My Reviews'),
              Tab(text: 'Statistics'),
            ],
          ),
        ),
        Expanded(child: user == null
          ? TabBarView(controller: _tabController, children: [
              _googleTab(),
              const Center(child: Text('Sign in to view your reviews.')),
              const Center(child: Text('Sign in to view statistics.')),
            ])
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('reviews')
                  .where('userId', isEqualTo: user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Reviews unavailable: ${snapshot.error}'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs.toList()
                  ..sort((a, b) => _date(b.data()).compareTo(_date(a.data())));
                return TabBarView(
                  controller: _tabController,
                  children: [
                    _googleTab(),
                    _reviewsTab(docs),
                    _statisticsTab(docs),
                  ],
                );
              },
            )),
      ]),
    );
  }

  Widget _googleTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: () async {
        final res = await http.get(Uri.parse('${StripeConfigService.baseUrl}/google-reviews'))
            .timeout(const Duration(seconds: 15));
        return json.decode(res.body) as Map<String, dynamic>;
      }(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF173D2A)));
        }
        if (snap.hasError || snap.data == null) {
          return const Center(child: Padding(padding: EdgeInsets.all(20),
              child: Text('Google reviews unavailable. Start payment server and try again.',
                  textAlign: TextAlign.center)));
        }
        final data = snap.data!;
        if (data['configured'] != true) {
          return Center(child: Padding(padding: const EdgeInsets.all(20),
              child: Text(data['message']?.toString() ?? 'Google reviews not configured yet.',
                  textAlign: TextAlign.center)));
        }
        final reviews = ((data['reviews'] as List?) ?? []).cast<Map>();
        return ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE3D5B8))),
            child: Row(children: [
              const Icon(Icons.star, color: Color(0xFFF59E0B), size: 36),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${data['rating'] ?? '-'} on Google',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
                Text('${data['total'] ?? 0} Google reviews \u00b7 Latest 5 shown',
                    style: const TextStyle(color: Color(0xFF5F6F66))),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          if (((data['photos'] as List?) ?? []).isNotEmpty) ...[
            const Text('Photos from Google', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
            const SizedBox(height: 8),
            SizedBox(height: 120, child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ((data['photos'] as List).length),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  '${StripeConfigService.baseUrl}/google-photo?name=${Uri.encodeQueryComponent((data['photos'] as List)[i].toString())}',
                  width: 160, height: 120, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(width: 160, height: 120, color: const Color(0xFFF3EAD3),
                      child: const Icon(Icons.image_not_supported, color: Color(0xFF173D2A))),
                ),
              ),
            )),
            const SizedBox(height: 14),
          ],
          if (reviews.isEmpty) const Text('No Google reviews yet.'),
          for (final r in reviews)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    CircleAvatar(backgroundColor: const Color(0xFFF3EAD3),
                        child: Text((r['author']?.toString() ?? 'G').substring(0, 1),
                            style: const TextStyle(color: Color(0xFF173D2A), fontWeight: FontWeight.w900))),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r['author']?.toString() ?? 'Google user',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
                      Text(r['relativeTime']?.toString() ?? '',
                          style: const TextStyle(color: Color(0xFF5F6F66), fontSize: 12)),
                    ])),
                    Row(children: [for (var i = 0; i < ((r['rating'] as num?)?.toInt() ?? 0); i++)
                      const Icon(Icons.star, color: Color(0xFFF59E0B), size: 18)]),
                  ]),
                  const SizedBox(height: 10),
                  Text(r['text']?.toString() ?? ''),
                ])),
            ),
          const Text('Reviews from Google', style: TextStyle(color: Color(0xFF5F6F66), fontSize: 12)),
        ]);
      },
    );
  }

  Widget _reviewsTab(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final filtered = _filter == 0
        ? docs
        : docs
            .where((d) => (d.data()['rating'] as num?)?.toInt() == _filter)
            .toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16,10,16,10),
          child: Row(
            children: [
              _chip(0, 'All'),
              for (var stars = 5; stars >= 1; stars--)
                _chip(stars, '$stars Stars'),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'No reviews yet.\nRate your order after payment to see it here.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final data = filtered[index].data();
                    final rating = (data['rating'] as num?)?.toInt() ?? 0;
                    final reply = data['reply']?.toString() ?? '';
                    final date = _date(data);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16,10,16,10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  child: Icon(Icons.restaurant_outlined),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Delhi Nights',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '${date.day}/${date.month}/${date.year}',
                                        style:
                                            const TextStyle(color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    for (var i = 1; i <= 5; i++)
                                      Icon(
                                        i <= rating
                                            ? Icons.star
                                            : Icons.star_border,
                                        color: Colors.orange,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              (data['comment']?.toString() ?? '').isEmpty
                                  ? 'No comment'
                                  : data['comment'].toString(),
                            ),
                            if (reply.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Restaurant Reply',
                                      style: TextStyle(
                                        color: Colors.deepOrange,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(reply),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _statisticsTab(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    return FutureBuilder<Map<String, dynamic>>(
      future: () async {
        final res = await http
            .get(Uri.parse('${StripeConfigService.baseUrl}/google-reviews'))
            .timeout(const Duration(seconds: 15));
        return json.decode(res.body) as Map<String, dynamic>;
      }(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Color(0xFF173D2A)));
        }
        final data = snap.data;
        if (snap.hasError || data == null || data['configured'] != true) {
          return const Center(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Google statistics unavailable yet.',
                      textAlign: TextAlign.center)));
        }
        final rating = (data['rating'] as num?)?.toDouble() ?? 0;
        final total = data['total'] ?? 0;
        final reviews = ((data['reviews'] as List?) ?? []).cast<Map>();
        final latestRatings = reviews
            .map((r) => (r['rating'] as num?)?.toInt() ?? 0)
            .toList();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE3D5B8))),
              child: Column(
                children: [
                  Text(rating.toStringAsFixed(1),
                      style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF173D2A))),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 1; i <= 5; i++)
                        Icon(
                          i <= rating.round()
                              ? Icons.star
                              : Icons.star_border,
                          color: const Color(0xFFF59E0B),
                          size: 30,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('$total Google reviews \u00b7 Cobblebank',
                      style: const TextStyle(
                          color: Color(0xFF5F6F66),
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Latest 5 Google reviews breakdown',
                style: TextStyle(
                    fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
            const SizedBox(height: 6),
            const Text(
                'Google API gives overall rating and total reviews, but not full star distribution for all reviews. Breakdown below is only latest 5 shown in app.',
                style: TextStyle(color: Color(0xFF5F6F66), fontSize: 12)),
            const SizedBox(height: 12),
            for (var stars = 5; stars >= 1; stars--)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(width: 70, child: Text('$stars Stars')),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: latestRatings.isEmpty
                            ? 0
                            : latestRatings.where((r) => r == stars).length /
                                latestRatings.length,
                        minHeight: 14,
                        color: const Color(0xFFF59E0B),
                        backgroundColor: Colors.grey.shade300,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('${latestRatings.where((r) => r == stars).length}'),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _chip(int value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        selectedColor: const Color(0xFF173D2A),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE3D5B8)),
        labelStyle: TextStyle(color: _filter == value ? Colors.white : const Color(0xFF173D2A),
            fontWeight: FontWeight.w700),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }

  DateTime _date(Map<String, dynamic> data) {
    final value = data['createdAt'];
    return value is Timestamp
        ? value.toDate()
        : DateTime.fromMillisecondsSinceEpoch(0);
  }
}

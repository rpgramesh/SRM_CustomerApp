import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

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
    _tabController = TabController(length: 2, vsync: this);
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
      appBar: AppBar(
        title: const Text('My Reviews'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'My Reviews'),
            Tab(text: 'Statistics'),
          ],
        ),
      ),
      body: user == null
          ? const Center(child: Text('Sign in to view your reviews.'))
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
                    _reviewsTab(docs),
                    _statisticsTab(docs),
                  ],
                );
              },
            ),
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
    if (docs.isEmpty) {
      return const Center(child: Text('No reviews yet.'));
    }
    final ratings =
        docs.map((d) => (d.data()['rating'] as num?)?.toDouble() ?? 0).toList();
    final average = ratings.reduce((a, b) => a + b) / ratings.length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  average.toStringAsFixed(1),
                  style: const TextStyle(
                      fontSize: 44, fontWeight: FontWeight.bold),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                        i <= average.round() ? Icons.star : Icons.star_border,
                        color: Colors.orange,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${docs.length} reviews'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (var stars = 5; stars >= 1; stars--)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(width: 70, child: Text('$stars Stars')),
                Expanded(
                  child: LinearProgressIndicator(
                    value: ratings.where((r) => r.toInt() == stars).length /
                        ratings.length,
                    minHeight: 14,
                    color: Colors.orange,
                    backgroundColor: Colors.grey.shade300,
                  ),
                ),
                const SizedBox(width: 10),
                Text('${ratings.where((r) => r.toInt() == stars).length}'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _chip(int value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _filter == value,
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

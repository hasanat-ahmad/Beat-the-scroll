import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/firebase/reviews_repository.dart';
import '../../data/models/place_review.dart';

/// Reusable review section for Haseeb's place details screen.
///
/// Usage: `ReviewSection(placeId: place.placeId)`.
/// One review per user per place (upsert); the form pre-fills with the
/// signed-in user's existing review.
class ReviewSection extends StatefulWidget {
  const ReviewSection({super.key, required this.placeId});

  final String placeId;

  @override
  State<ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<ReviewSection> {
  final _text = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  int _rating = 0;
  bool _loading = false;
  bool _prefilled = false;
  String? _error;
  StreamSubscription<PlaceReview?>? _mine;

  @override
  void initState() {
    super.initState();
    // Pre-fill the form once with the user's existing review. setState so
    // the stars redraw with the saved rating, not only the text.
    _mine = ReviewsRepository.instance
        .watchMyReview(widget.placeId)
        .listen((mine) {
      if (mine == null || _prefilled || !mounted) return;
      setState(() {
        _prefilled = true;
        _rating = mine.rating;
        _text.text = mine.text;
      });
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _mine?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    if (_rating < 1) {
      setState(() => _error = 'Choose a rating from 1 to 5.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ReviewsRepository.instance.submitReview(
        placeId: widget.placeId,
        rating: _rating,
        text: _text.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review saved.')),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save review: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reviews', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),

        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    tooltip: '$star star${star == 1 ? '' : 's'}',
                    onPressed: _loading
                        ? null
                        : () => setState(() => _rating = star),
                    icon: Icon(
                      star <= _rating ? Icons.star : Icons.star_border,
                      color: theme.colorScheme.tertiary,
                    ),
                  );
                }),
              ),
              TextFormField(
                controller: _text,
                maxLength: kMaxReviewLength,
                maxLines: 3,
                enabled: !_loading,
                decoration: const InputDecoration(
                  labelText: 'Your review',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) return 'Write a short review.';
                  if (v.length > kMaxReviewLength) {
                    return 'Keep it under $kMaxReviewLength characters.';
                  }
                  return null;
                },
              ),
              if (_error != null) ...[
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                const SizedBox(height: 8),
              ],
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit review'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        StreamBuilder<List<PlaceReview>>(
          stream: ReviewsRepository.instance.watchReviews(widget.placeId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(8),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final reviews = snapshot.data!;
            if (reviews.isEmpty) {
              return const Text('No reviews yet. Be the first!');
            }
            return Column(
              children: reviews
                  .map((r) => _ReviewTile(review: r, isMine: r.uid == myUid))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.isMine});

  final PlaceReview review;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Row(
          children: [
            ...List.generate(
              5,
              (i) => Icon(
                i < review.rating ? Icons.star : Icons.star_border,
                size: 16,
                color: Theme.of(context).colorScheme.tertiary,
              ),
            ),
            const SizedBox(width: 8),
            if (isMine) const Chip(label: Text('You'), visualDensity: VisualDensity.compact),
          ],
        ),
        subtitle: Text(review.text),
      ),
    );
  }
}

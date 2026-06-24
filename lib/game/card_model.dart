class MemoryCard {
  MemoryCard({
    required this.id,
    required this.face,
  });

  /// Unique per-card id (two cards share the same [face] to form a pair).
  final int id;
  final String face;

  bool isFaceUp = false;
  bool isMatched = false;
}

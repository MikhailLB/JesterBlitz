/// Memory board difficulties. The board is always 4 columns wide to fit a
/// portrait phone comfortably; the number of rows controls the challenge.
enum Difficulty {
  easy(label: 'Easy', columns: 4, rows: 3),
  medium(label: 'Medium', columns: 4, rows: 4),
  hard(label: 'Hard', columns: 4, rows: 5);

  const Difficulty({
    required this.label,
    required this.columns,
    required this.rows,
  });

  final String label;
  final int columns;
  final int rows;

  int get cardCount => columns * rows;
  int get pairs => cardCount ~/ 2;

  String get prefsKey => 'best_${name}_score';
}

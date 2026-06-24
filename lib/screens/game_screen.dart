import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/card_model.dart';
import '../game/difficulty.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/flip_card.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.difficulty});

  final Difficulty difficulty;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late List<MemoryCard> _cards;
  final List<int> _selected = [];
  bool _busy = false;
  int _moves = 0;
  int _matchedPairs = 0;
  int _seconds = 0;
  Timer? _timer;
  bool _started = false;
  bool _finished = false;
  int? _bestSeconds;

  @override
  void initState() {
    super.initState();
    _setupBoard();
    _loadBest();
  }

  void _setupBoard() {
    final faces = List<String>.from(JBAssets.faces)..shuffle(Random());
    final chosen = faces.take(widget.difficulty.pairs).toList();
    final deck = <MemoryCard>[];
    var id = 0;
    for (final face in chosen) {
      deck.add(MemoryCard(id: id++, face: face));
      deck.add(MemoryCard(id: id++, face: face));
    }
    deck.shuffle(Random());
    _cards = deck;
  }

  Future<void> _loadBest() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _bestSeconds = prefs.getInt(widget.difficulty.prefsKey));
  }

  void _startTimer() {
    _started = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
    });
  }

  void _onCardTap(int index) {
    final card = _cards[index];
    if (_busy || card.isFaceUp || card.isMatched || _finished) return;
    if (!_started) _startTimer();

    setState(() {
      card.isFaceUp = true;
      _selected.add(index);
    });

    if (_selected.length == 2) {
      _busy = true;
      setState(() => _moves++);
      _resolveSelection();
    }
  }

  Future<void> _resolveSelection() async {
    final first = _cards[_selected[0]];
    final second = _cards[_selected[1]];

    if (first.face == second.face) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      setState(() {
        first.isMatched = true;
        second.isMatched = true;
        _matchedPairs++;
        _selected.clear();
        _busy = false;
      });
      if (_matchedPairs == widget.difficulty.pairs) {
        _onWin();
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 850));
      if (!mounted) return;
      setState(() {
        first.isFaceUp = false;
        second.isFaceUp = false;
        _selected.clear();
        _busy = false;
      });
    }
  }

  Future<void> _onWin() async {
    _finished = true;
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    final prev = prefs.getInt(widget.difficulty.prefsKey);
    final bool isNewBest = prev == null || _seconds < prev;
    if (isNewBest) {
      await prefs.setInt(widget.difficulty.prefsKey, _seconds);
    }
    if (!mounted) return;
    setState(() => _bestSeconds = isNewBest ? _seconds : prev);
    _showWinDialog(isNewBest);
  }

  void _restart() {
    _timer?.cancel();
    setState(() {
      _selected.clear();
      _busy = false;
      _moves = 0;
      _matchedPairs = 0;
      _seconds = 0;
      _started = false;
      _finished = false;
      _setupBoard();
    });
  }

  void _showWinDialog(bool isNewBest) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: JBColors.purpleDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: JBColors.gold, width: 2.5),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Victory!', style: JBText.title(28)),
              const SizedBox(height: 6),
              if (isNewBest)
                Text('New Best Time!',
                    style: JBText.heading(16, color: JBColors.goldLight)),
              const SizedBox(height: 18),
              _statRow('Time', _formatTime(_seconds)),
              const SizedBox(height: 8),
              _statRow('Moves', '$_moves'),
              const SizedBox(height: 8),
              _statRow('Best', _bestSeconds == null
                  ? '--'
                  : _formatTime(_bestSeconds!)),
              const SizedBox(height: 22),
              JBButton(
                label: 'Play Again',
                icon: Icons.refresh_rounded,
                onTap: () {
                  Navigator.of(context).pop();
                  _restart();
                },
              ),
              const SizedBox(height: 12),
              JBButton(
                label: 'Main Menu',
                primary: false,
                icon: Icons.home_rounded,
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: JBText.body(17, color: Colors.white70)),
        Text(value, style: JBText.heading(18)),
      ],
    );
  }

  static String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: JBBackground(
        dim: 0.5,
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(
                difficulty: widget.difficulty,
                moves: _moves,
                time: _formatTime(_seconds),
                best: _bestSeconds == null ? '--' : _formatTime(_bestSeconds!),
                onBack: () => Navigator.of(context).pop(),
                onRestart: _restart,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                  child: _buildGrid(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    const double spacing = 10;
    final int cols = widget.difficulty.columns;
    final int rows = widget.difficulty.rows;
    // Compute an aspect ratio that makes every card fit the viewport without
    // scrolling, while staying as close to the natural 2:3 card shape as space
    // allows.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double cardW = (constraints.maxWidth - (cols - 1) * spacing) / cols;
        final double cardH = (constraints.maxHeight - (rows - 1) * spacing) / rows;
        final double aspect = cardW / cardH;
        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            childAspectRatio: aspect,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
          ),
          itemCount: _cards.length,
          itemBuilder: (context, index) {
            final card = _cards[index];
            return FlipCard(
              faceAsset: card.face,
              showFront: card.isFaceUp || card.isMatched,
              isMatched: card.isMatched,
              onTap: () => _onCardTap(index),
            );
          },
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.difficulty,
    required this.moves,
    required this.time,
    required this.best,
    required this.onBack,
    required this.onRestart,
  });

  final Difficulty difficulty;
  final int moves;
  final String time;
  final String best;
  final VoidCallback onBack;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              _IconBtn(icon: Icons.arrow_back_rounded, onTap: onBack),
              Expanded(
                child: Text(
                  difficulty.label,
                  textAlign: TextAlign.center,
                  style: JBText.title(22),
                ),
              ),
              _IconBtn(icon: Icons.refresh_rounded, onTap: onRestart),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Stat(icon: Icons.timer_outlined, label: 'Time', value: time),
              _Stat(icon: Icons.touch_app_outlined, label: 'Moves', value: '$moves'),
              _Stat(icon: Icons.emoji_events_outlined, label: 'Best', value: best),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: JBColors.purpleDark.withValues(alpha: 0.85),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: JBColors.gold, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: JBColors.goldLight, size: 24),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: JBColors.purpleDark.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: JBColors.gold.withValues(alpha: 0.6), width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: JBColors.goldLight, size: 16),
              const SizedBox(width: 5),
              Text(label, style: JBText.body(12, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 2),
          Text(value, style: JBText.heading(18)),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../game/difficulty.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'game_screen.dart';
import 'webview_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  static const String privacyUrl = 'https://jesterbliitz.com/privacy-policy.html';
  static const String supportUrl = 'https://jesterbliitz.com/support.html';

  void _openGame(BuildContext context, Difficulty difficulty) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(difficulty: difficulty)),
    );
  }

  void _openWeb(BuildContext context, String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebViewScreen(title: title, url: url)),
    );
  }

  void _showHowTo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: JBColors.purpleDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: JBColors.gold, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('How to Play', style: JBText.title(22)),
              const SizedBox(height: 14),
              Text(
                'Flip two cards on each turn.\n\n'
                'If the jester illustrations match, the pair stays open. '
                'If not, they flip back.\n\n'
                'Clear the whole board in as few moves and as little time '
                'as possible. Blitz your best score!',
                textAlign: TextAlign.center,
                style: JBText.body(15),
              ),
              const SizedBox(height: 18),
              JBButton(
                label: 'Got it',
                expand: false,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: JBBackground(
        dim: 0.45,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Hero(
                  tag: 'logo',
                  child: Image.asset(
                    JBAssets.logo,
                    width: MediaQuery.of(context).size.width * 0.7,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'CARD MEMORY BLITZ',
                  style: JBText.heading(15, color: JBColors.goldLight),
                ),
                const Spacer(flex: 2),
                Text('Choose your challenge', style: JBText.body(16)),
                const SizedBox(height: 14),
                for (final d in Difficulty.values) ...[
                  JBButton(
                    label: '${d.label}  •  ${d.cardCount} cards',
                    onTap: () => _openGame(context, d),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 4),
                JBButton(
                  label: 'How to Play',
                  primary: false,
                  icon: Icons.help_outline_rounded,
                  onTap: () => _showHowTo(context),
                ),
                const Spacer(flex: 2),
                Row(
                  children: [
                    Expanded(
                      child: _FooterLink(
                        label: 'Privacy Policy',
                        icon: Icons.privacy_tip_outlined,
                        onTap: () => _openWeb(
                          context,
                          'Privacy Policy',
                          privacyUrl,
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 18,
                      color: JBColors.gold.withValues(alpha: 0.5),
                    ),
                    Expanded(
                      child: _FooterLink(
                        label: 'Support',
                        icon: Icons.support_agent_rounded,
                        onTap: () => _openWeb(context, 'Support', supportUrl),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: JBColors.goldLight),
      label: Text(
        label,
        style: JBText.body(14, color: JBColors.goldLight),
      ),
    );
  }
}

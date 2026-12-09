import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../../../core/database/hive_service.dart';

class AthleteProfileScreen extends StatelessWidget {
  const AthleteProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = HiveService.getUserProfile();
    final name = profile['name'] as String? ?? 'Alex Morgan';
    final tier = profile['tier'] as String? ?? 'Independent Athlete • Prime Tier';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text('Athlete Profile', style: AppTypography.headlineMd),
        actions: [
          IconButton(icon: const Icon(LucideIcons.settings, size: 20), onPressed: () {}),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // Profile Avatar & Badges
          Center(
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 2),
                    color: AppColors.cardHigh,
                  ),
                  child: const Center(
                    child: Icon(LucideIcons.user, size: 40, color: AppColors.gold),
                  ),
                ),
                const SizedBox(height: 12),
                Text(name, style: AppTypography.headlineLg),
                const SizedBox(height: 4),
                Text(tier, style: AppTypography.bodySm.copyWith(color: AppColors.gold)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Lifetime Stats Row
          const Row(
            children: [
              Expanded(child: _ProfileStatCard(label: 'WORKOUTS', value: '42', subtext: '+3 this week')),
              SizedBox(width: 8),
              Expanded(child: _ProfileStatCard(label: 'STEPS', value: '248.5k', subtext: '98% Pace')),
              SizedBox(width: 8),
              Expanded(child: _ProfileStatCard(label: 'ACTIVE DAYS', value: '18', subtext: 'Streak')),
            ],
          ),
          const SizedBox(height: 24),

          // HERO GATEWAY: Member of a Ruvanta Partner Gym?
          AurumCard(
            borderColor: AppColors.borderGold,
            backgroundColor: AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AurumPill(label: 'PARTNER GYM INTEGRATION', style: PillStyle.gold),
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(LucideIcons.qrCode, color: AppColors.gold, size: 18),
                  ],
                ),
                const SizedBox(height: 14),
                Text('Member of a Ruvanta Partner Gym?', style: AppTypography.headlineSm),
                const SizedBox(height: 6),
                Text(
                  'Connect your club account to instantly unlock contactless NFC/QR turnstile access, direct split sync with coaches, and consolidated billing.',
                  style: AppTypography.bodySm,
                ),
                const SizedBox(height: 16),
                AurumGoldButton(
                  label: 'Scan Gym QR Pass',
                  icon: LucideIcons.scanLine,
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('QR Scanner gateway initialized')),
                    );
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(LucideIcons.keyRound, size: 16),
                    label: const Text('Enter 6-Digit Gym Code'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Local Device System Preferences
          Text('SYSTEM PREFERENCES', style: AppTypography.labelSm),
          const SizedBox(height: 10),
          _PreferenceTile(
            icon: LucideIcons.footprints,
            title: 'Step Counter Sensitivity',
            subtitle: 'High Precision (Built-in Motion Core)',
            trailing: Switch(value: true, onChanged: (_) {}, activeTrackColor: AppColors.emerald),
          ),
          _PreferenceTile(
            icon: LucideIcons.vibrate,
            title: 'Rest Timer Vibration',
            subtitle: 'Haptic chime on interval complete',
            trailing: Switch(value: true, onChanged: (_) {}, activeTrackColor: AppColors.emerald),
          ),
          _PreferenceTile(
            icon: LucideIcons.hardDrive,
            title: 'Biometric Data Vault',
            subtitle: '100% On-Device Offline Storage',
            trailing: const AurumPill(label: 'ACTIVE', style: PillStyle.emerald),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtext;

  const _ProfileStatCard({required this.label, required this.value, required this.subtext});

  @override
  Widget build(BuildContext context) {
    return AurumCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        children: [
          Text(label, style: AppTypography.labelSm.copyWith(fontSize: 8)),
          const SizedBox(height: 6),
          Text(value, style: AppTypography.metricMd.copyWith(color: AppColors.gold)),
          const SizedBox(height: 4),
          Text(subtext, style: AppTypography.bodySm.copyWith(fontSize: 10)),
        ],
      ),
    );
  }
}

class _PreferenceTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  const _PreferenceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
                Text(subtitle, style: AppTypography.bodySm.copyWith(fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

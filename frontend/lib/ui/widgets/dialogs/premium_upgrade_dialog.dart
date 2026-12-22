import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/readnext_modules.dart';
import '../../../state/license_provider.dart';

/// Returns true when the user has Pro access (or unlocks it in the dialog).
Future<bool> ensureProAccess(
  BuildContext context,
  WidgetRef ref, {
  ReadNextModule? module,
  String? featureName,
}) async {
  if (ref.read(licenseProvider).isPremium) return true;
  await PremiumUpgradeDialog.show(
    context,
    lockedFeature: module != null
        ? '${module.code} · ${module.title}'
        : featureName,
  );
  return ref.read(licenseProvider).isPremium;
}

class PremiumUpgradeDialog extends ConsumerStatefulWidget {
  final String? lockedFeature;

  const PremiumUpgradeDialog({super.key, this.lockedFeature});

  static Future<void> show(
    BuildContext context, {
    String? lockedFeature,
  }) async {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => PremiumUpgradeDialog(lockedFeature: lockedFeature),
    );
  }

  @override
  ConsumerState<PremiumUpgradeDialog> createState() =>
      _PremiumUpgradeDialogState();
}

class _PremiumUpgradeDialogState extends ConsumerState<PremiumUpgradeDialog> {
  final TextEditingController _licenseController = TextEditingController();
  LicensePlan _selectedPlan = LicensePlan.annual;
  String? _errorMessage;
  bool _isLoading = false;

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final license = ref.watch(licenseProvider);
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          license.isPremium
                              ? 'ReadNext Pro is active'
                              : 'Unlock ReadNext Pro',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.lockedFeature != null && !license.isPremium
                              ? '${widget.lockedFeature} is a Pro module. Upgrade to unlock all 15 Pro modules (36–50), or start with the 35 free modules.'
                              : '35 free modules (01–35) plus 15 Pro modules (36–50) with OCR, Office conversion, advanced editing, redaction, signature, repair, batch processing and more.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.72,
                            ),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Pricing Tier Selector Cards (from the official checklist)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildPlanCard(
                      plan: LicensePlan.monthly,
                      title: 'Pro Monthly',
                      price: AppConstants.monthlyPrice,
                      period: '/ month',
                      subtitle: 'Billed monthly · cancel anytime',
                      isPopular: false,
                    ),
                    const SizedBox(width: 10),
                    _buildPlanCard(
                      plan: LicensePlan.annual,
                      title: 'Pro Annual',
                      price: AppConstants.annualPrice,
                      period: '/ year',
                      subtitle: '₹83 / month · save 44%',
                      isPopular: true,
                    ),
                    const SizedBox(width: 10),
                    _buildPlanCard(
                      plan: LicensePlan.lifetime,
                      title: 'Lifetime',
                      price: AppConstants.lifetimePrice,
                      period: 'one-time',
                      subtitle: 'Pay once, own forever',
                      isPopular: false,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Feature matrix
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.4,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: const [
                    _FeatureRow(
                      'Free forever: modules 01–35 — reader, annotate, merge, split, compress, rotate, extract, watermark, passwords, convert basics',
                    ),
                    _FeatureRow(
                      'Pro: Smart OCR in English, Hindi & Marathi and PDF → Word / Excel / PowerPoint',
                    ),
                    _FeatureRow(
                      'Pro: Advanced PDF Editor, Digital Signature, Redact & Secure Pro, Form Fill & Create',
                    ),
                    _FeatureRow(
                      'Pro: Compare PDFs, Repair PDF, Batch Process and Advanced Convert & Layout',
                    ),
                    _FeatureRow(
                      'Pro: Unlimited Workspace & Cloud Backup, Collaboration, Analytics, Customization, Enterprise Tools',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // License key entry
              TextField(
                controller: _licenseController,
                decoration: InputDecoration(
                  labelText: 'Have a License Key?',
                  hintText: 'e.g. READNEXT-PRO-2026-VIP',
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  errorText: _errorMessage,
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: TextButton(
                      onPressed: _isLoading ? null : _handleActivateKey,
                      child: const Text('Activate'),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Demo toggle & status
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Status: ${license.isPremium ? license.planLabel : "Free tier"}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: license.isPremium
                          ? const Color(0xFF059669)
                          : theme.colorScheme.primary,
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: Icon(
                      license.isPremium
                          ? Icons.lock_reset_rounded
                          : Icons.bolt_rounded,
                      size: 18,
                    ),
                    label: Text(
                      license.isPremium
                          ? 'Switch to Free Mode'
                          : 'Instant Demo Premium (1-Click)',
                    ),
                    onPressed: () async {
                      if (license.isPremium) {
                        await ref.read(licenseProvider.notifier).setFreeTier();
                        if (mounted) setState(() {});
                      } else {
                        // Unlock demo Pro and close the dialog so the gated
                        // module opens immediately.
                        await ref
                            .read(licenseProvider.notifier)
                            .setDemoPremium(true);
                        if (context.mounted) Navigator.of(context).pop();
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlanCard({
    required LicensePlan plan,
    required String title,
    required String price,
    required String period,
    required String subtitle,
    required bool isPopular,
  }) {
    final isSelected = _selectedPlan == plan;
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _selectedPlan = plan),
      child: Container(
        width: 176,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPopular
                ? const Color(0xFFF59E0B)
                : isSelected
                ? theme.colorScheme.primary
                : theme.dividerColor,
            width: isSelected || isPopular ? 2.0 : 1,
          ),
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.08)
              : theme.cardColor,
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (isPopular) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade700,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'POPULAR',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              price,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: isSelected ? theme.colorScheme.primary : null,
              ),
            ),
            Text(
              period,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                height: 1.25,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleActivateKey() async {
    final key = _licenseController.text.trim();
    if (key.isEmpty) {
      setState(() => _errorMessage = 'Please enter a valid license key');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final success = await ref
        .read(licenseProvider.notifier)
        .activateLicense(key, plan: _selectedPlan);

    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('ReadNext Pro activated successfully!')),
        );
        Navigator.of(context).pop();
      } else {
        setState(
          () => _errorMessage =
              'Invalid key. Enter a key like READNEXT-PRO-2026-VIP or use Instant Demo Premium.',
        );
      }
    }
  }
}

class _FeatureRow extends StatelessWidget {
  final String text;
  const _FeatureRow(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF10B981),
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

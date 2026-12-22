import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/module_catalog.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/readnext_logo.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _displayNameCtrl = TextEditingController();
  final _curPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  bool _subBusy = false;
  bool _simulatePaymentFailure = false;
  String _selectedTestMethod = 'TEST_VISA_4242';
  List<SubscriptionHistoryModel> _subHistory = const [];

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      _displayNameCtrl.text = user.displayName;
      Future.microtask(_loadSubHistory);
    }
  }

  @override
  void dispose() {
    _displayNameCtrl.dispose();
    _curPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSubHistory() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final list = await ref
        .read(libraryRepoProvider)
        .listSubscriptionHistory(user.id);
    if (mounted) setState(() => _subHistory = list);
  }

  Future<void> _upgradeToPro() async {
    setState(() => _subBusy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .upgradeToPro(
            paymentMethod: _selectedTestMethod,
            simulateFailure: _simulatePaymentFailure,
          );
      await _loadSubHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Test Payment Succeeded! ReadNext Pro (all 50 modules) unlocked.',
            ),
          ),
        );
      }
    } catch (e) {
      await _loadSubHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Upgrade failed: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _subBusy = false);
    }
  }

  Future<void> _downgradeToFree() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Downgrade to Free Plan?'),
        content: const Text(
          'Your documents, folders, bookmarks, highlights, notes, and profile will NOT be deleted. '
          'Pro-only modules (36–50) will simply be restricted until you upgrade again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Pro'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Downgrade to Free'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _subBusy = true);
    try {
      await ref.read(authProvider.notifier).downgradeToFree();
      await _loadSubHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Downgraded to Free plan. All existing data remains intact.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _subBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final appearance = ref.watch(appearanceProvider);
    final syncSvc = ref.watch(syncServiceProvider);
    final lib = ref.watch(libraryProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final df = DateFormat('MMM d, y HH:mm');
    final totalBytes = lib.documents.fold<int>(0, (acc, d) => acc + d.fileSize);

    return ListenableBuilder(
      listenable: syncSvc,
      builder: (context, _) {
        final sync = syncSvc.status;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: MaxWidthContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    const ReadNextLogo(height: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Settings, Security & Subscription',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            'Account: @${user.username} • Role: ${user.role}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Sign Out'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Subscription Card (Free & Pro + Dummy Test Payment Flow)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.workspace_premium_rounded),
                            const SizedBox(width: 8),
                            Text(
                              'Subscription & Plan',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            if (auth.isPro)
                              const ProBadge()
                            else
                              const Chip(label: Text('FREE (Modules 01–35)')),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          auth.isPro
                              ? 'Active Plan: ReadNext Pro — All 50 Free + Pro modules unlocked.'
                              : 'Active Plan: ReadNext Free — Modules 01–35 unlocked. Upgrade via Test Payment Flow to unlock Modules 36–50.',
                        ),
                        if (auth.subscription?.expiresAt != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Valid until: ${df.format(DateTime.fromMillisecondsSinceEpoch(auth.subscription!.expiresAt!))}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        const Divider(height: 22),
                        if (!auth.isPro) ...[
                          Text(
                            'Dummy / Test Payment Simulator (No real money charged)',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 240,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedTestMethod,
                                  decoration: const InputDecoration(
                                    labelText: 'Test Payment Method',
                                    isDense: true,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'TEST_VISA_4242',
                                      child: Text('Test Visa •••• 4242'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'TEST_UPI_SANDBOX',
                                      child: Text('Test UPI Sandbox'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'FAIL_DECLINED_CARD',
                                      child: Text('Simulate Card Decline'),
                                    ),
                                  ],
                                  onChanged: (v) => setState(
                                    () => _selectedTestMethod =
                                        v ?? 'TEST_VISA_4242',
                                  ),
                                ),
                              ),
                              FilterChip(
                                label: const Text('Simulate Payment Failure'),
                                selected: _simulatePaymentFailure,
                                onSelected: (v) =>
                                    setState(() => _simulatePaymentFailure = v),
                              ),
                              ElevatedButton.icon(
                                onPressed: _subBusy ? null : _upgradeToPro,
                                icon: const Icon(Icons.upgrade_rounded),
                                label: const Text(
                                  'Upgrade to Pro (\$9.99 Test)',
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          ElevatedButton.icon(
                            onPressed: _subBusy ? null : _downgradeToFree,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: cs.secondaryContainer,
                              foregroundColor: cs.onSecondaryContainer,
                            ),
                            icon: const Icon(Icons.arrow_downward_rounded),
                            label: const Text(
                              'Downgrade to Free (Data Preserved)',
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text(
                            'Plan Feature Comparison & Subscription History',
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                'Free includes ${ModuleCatalog.allModules.where((m) => !m.isPro).length} modules (01–35). '
                                'Pro adds ${ModuleCatalog.allModules.where((m) => m.isPro).length} modules (36–50): '
                                'Advanced Editor, Digital Signature, Smart OCR (EN/HI/MR), PDF to Office, Compare, Repair, Batch, Forms, Redact Pro, Cloud Workspace, Collaboration, Analytics, Customization, and Enterprise RBAC.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            if (_subHistory.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text('No subscription changes yet.'),
                              )
                            else
                              ..._subHistory.map(
                                (h) => ListTile(
                                  dense: true,
                                  leading: Icon(
                                    h.status == 'PAYMENT_FAILED'
                                        ? Icons.error_outline
                                        : Icons.check_circle_outline,
                                  ),
                                  title: Text(
                                    '${h.fromPlan} → ${h.toPlan} (${h.status})',
                                  ),
                                  subtitle: Text(
                                    '${h.note ?? ''} • ${df.format(DateTime.fromMillisecondsSinceEpoch(h.createdAt))}',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // SQLite & PostgreSQL Synchronization Monitor (Module 32)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              sync.isOnline
                                  ? Icons.cloud_done_outlined
                                  : Icons.cloud_off_outlined,
                              color: sync.isOnline
                                  ? Colors.green
                                  : Colors.orange,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Offline Mode & PostgreSQL Sync',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            FilledButton.tonalIcon(
                              onPressed: sync.isSyncing
                                  ? null
                                  : () => syncSvc.syncNow(),
                              icon: sync.isSyncing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 18),
                              label: const Text('Sync Now'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            Chip(
                              label: Text(
                                'Network: ${sync.isOnline ? 'Online' : 'Offline'}',
                              ),
                            ),
                            Chip(
                              label: Text(
                                'Pending Changes: ${sync.pendingCount}',
                              ),
                            ),
                            Chip(
                              label: Text(
                                sync.lastSyncedAt != null
                                    ? 'Last Sync: ${df.format(DateTime.fromMillisecondsSinceEpoch(sync.lastSyncedAt!))}'
                                    : 'Last Sync: Never',
                              ),
                            ),
                            if (sync.conflictCount > 0)
                              Chip(
                                label: Text(
                                  'Resolved Conflicts: ${sync.conflictCount}',
                                ),
                              ),
                          ],
                        ),
                        if (sync.lastError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            sync.lastError!,
                            style: TextStyle(color: cs.error, fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Profile & Password Security
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile & Security',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _displayNameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Display Name',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: () async {
                                if (_displayNameCtrl.text.trim().isEmpty) {
                                  return;
                                }
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await ref
                                      .read(authProvider.notifier)
                                      .updateDisplayName(_displayNameCtrl.text);
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text('Profile name updated'),
                                      ),
                                    );
                                  }
                                } catch (error) {
                                  if (mounted) {
                                    messenger.showSnackBar(
                                      SnackBar(content: Text(error.toString())),
                                    );
                                  }
                                }
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        if (!user.isDemo) ...[
                          Text(
                            ref.watch(apiClientProvider).hasToken
                                ? 'Change Account Password'
                                : 'Change Local Password',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: 220,
                                child: TextField(
                                  controller: _curPwdCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Current Password',
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 220,
                                child: TextField(
                                  controller: _newPwdCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'New Password (6+ chars)',
                                  ),
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  try {
                                    final ok = await ref
                                        .read(authProvider.notifier)
                                        .changePassword(
                                          currentPassword: _curPwdCtrl.text,
                                          newPassword: _newPwdCtrl.text,
                                        );
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? 'Password updated'
                                                : 'Current password is incorrect',
                                          ),
                                        ),
                                      );
                                    }
                                    if (ok) {
                                      _curPwdCtrl.clear();
                                      _newPwdCtrl.clear();
                                    }
                                  } catch (error) {
                                    if (mounted) {
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(error.toString()),
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: const Text('Update Password'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Appearance, Reading & Storage
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Theme, Reading & Storage',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: AppThemePreset.values
                              .map(
                                (p) => ChoiceChip(
                                  label: Text(p.label),
                                  selected: appearance.preset == p,
                                  onSelected: (_) => ref
                                      .read(appearanceProvider.notifier)
                                      .setPreset(p),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Default to Continuous Scroll in PDF Reader',
                          ),
                          value: appearance.defaultContinuousScroll,
                          onChanged: (v) => ref
                              .read(appearanceProvider.notifier)
                              .setDefaultContinuousScroll(v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Reduce Motion / Animations'),
                          value: appearance.reduceMotion,
                          onChanged: (v) => ref
                              .read(appearanceProvider.notifier)
                              .setReduceMotion(v),
                        ),
                        const Divider(),
                        Text(
                          'Local Library Storage: ${(totalBytes / (1024 * 1024)).toStringAsFixed(2)} MB across ${lib.documents.length} PDFs',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/module_catalog.dart';
import '../../core/widgets/responsive_layout.dart';
import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.onImportPdf,
    required this.onOpenDocument,
    required this.onNavigateTab,
    required this.onOpenModule,
  });

  final VoidCallback onImportPdf;
  final void Function(DocumentModel doc) onOpenDocument;
  final void Function(int navIndex) onNavigateTab;
  final void Function(ReadNextModule module) onOpenModule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final lib = ref.watch(libraryProvider);
    final appearance = ref.watch(appearanceProvider);
    final syncSvc = ref.watch(syncServiceProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final docs = lib.documents;
    final favorites = docs.where((d) => d.isFavorite).toList();
    final pinned = docs.where((d) => d.isPinned).toList();
    final recent = [...docs]..sort((a, b) => (b.lastOpenedAt ?? 0).compareTo(a.lastOpenedAt ?? 0));
    final totalBytes = docs.fold<int>(0, (acc, d) => acc + d.fileSize);
    final totalPages = docs.fold<int>(0, (acc, d) => acc + d.pageCount);
    final cs = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final pad = w < 600 ? 14.0 : 24.0;
        final cols = ResponsiveBreakpoints.gridColumns(w, minItemWidth: 220);

        return RefreshIndicator(
          onRefresh: () => ref.read(libraryProvider.notifier).reload(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(pad),
            child: MaxWidthContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome Banner
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(appearance.compactDashboard ? 16 : 22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          cs.primary.withValues(alpha: 0.14),
                          cs.tertiary.withValues(alpha: 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.primary.withValues(alpha: 0.22)),
                    ),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 14,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Welcome back, ${user.displayName}',
                                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                if (auth.isPro)
                                  const ProBadge()
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text('FREE PLAN', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                                  ),
                                if (user.isDemo) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text('OFFLINE DEMO', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.amber)),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            ListenableBuilder(
                              listenable: syncSvc,
                              builder: (_, _) => Text(
                                'Local-first SQLite active • ${syncSvc.status.isOnline ? 'Online' : 'Offline Mode'} • ${syncSvc.status.pendingCount} pending sync',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: onImportPdf,
                              icon: const Icon(Icons.upload_file_rounded, size: 18),
                              label: const Text('Import PDF'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => onNavigateTab(2),
                              icon: const Icon(Icons.handyman_outlined, size: 18),
                              label: const Text('PDF Tools'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Stats Grid
                  GridView.count(
                    crossAxisCount: cols,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: w < 500 ? 2.1 : 2.35,
                    children: [
                      _StatCard(icon: Icons.description_outlined, label: 'Documents', value: '${docs.length}', subtitle: '$totalPages total pages', color: cs.primary),
                      _StatCard(icon: Icons.folder_outlined, label: 'Folders', value: '${lib.folders.length}', subtitle: '${lib.tags.length} tags', color: Colors.teal),
                      _StatCard(icon: Icons.star_outline_rounded, label: 'Favorites', value: '${favorites.length}', subtitle: '${pinned.length} pinned', color: Colors.amber.shade700),
                      _StatCard(icon: Icons.sd_storage_outlined, label: 'Local Storage', value: _formatBytes(totalBytes), subtitle: '${lib.operations.length} operations logged', color: Colors.deepPurple),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // Quick Actions
                  Text('Quick Actions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _QuickActionChip(icon: Icons.call_merge_rounded, label: 'Merge PDFs', onTap: () => onOpenModule(ModuleCatalog.allModules[19])),
                      _QuickActionChip(icon: Icons.call_split_rounded, label: 'Split PDF', onTap: () => onOpenModule(ModuleCatalog.allModules[20])),
                      _QuickActionChip(icon: Icons.compress_rounded, label: 'Compress', onTap: () => onOpenModule(ModuleCatalog.allModules[21])),
                      _QuickActionChip(icon: Icons.image_outlined, label: 'Images → PDF', onTap: () => onOpenModule(ModuleCatalog.allModules[27])),
                      _QuickActionChip(icon: Icons.document_scanner_outlined, label: 'Smart OCR', isPro: true, onTap: () => onOpenModule(ModuleCatalog.allModules[37])),
                      _QuickActionChip(icon: Icons.transform_rounded, label: 'PDF → Word/Excel', isPro: true, onTap: () => onOpenModule(ModuleCatalog.allModules[38])),
                      _QuickActionChip(icon: Icons.insights_rounded, label: 'Analytics', isPro: true, onTap: () => onOpenModule(ModuleCatalog.allModules[47])),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Pinned & Recent
                  LayoutBuilder(
                    builder: (context, inner) {
                      final sideBySide = inner.maxWidth >= 860;
                      final recentWidget = _RecentSection(docs: recent.take(6).toList(), onOpenDocument: onOpenDocument, onSeeAll: () => onNavigateTab(1));
                      final activityWidget = _ActivitySection(operations: lib.operations.take(6).toList(), pinned: pinned, onOpenDocument: onOpenDocument);
                      if (sideBySide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: recentWidget),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: activityWidget),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          recentWidget,
                          const SizedBox(height: 16),
                          activityWidget,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: Theme.of(context).textTheme.labelMedium, overflow: TextOverflow.ellipsis),
                  Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPro = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPro;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 17),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (isPro) ...[
            const SizedBox(width: 6),
            const ProBadge(compact: true),
          ],
        ],
      ),
      onPressed: onTap,
    );
  }
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({
    required this.docs,
    required this.onOpenDocument,
    required this.onSeeAll,
  });

  final List<DocumentModel> docs;
  final void Function(DocumentModel) onOpenDocument;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Recent Documents', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                TextButton(onPressed: onSeeAll, child: const Text('View Library')),
              ],
            ),
            if (docs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No documents yet. Import a PDF to start reading.'),
              )
            else
              ...docs.map((doc) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFDC2626)),
                    title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      'Page ${doc.lastPage}/${doc.pageCount} • ${(doc.readingProgress * 100).round()}% read',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                    onTap: () => onOpenDocument(doc),
                  )),
          ],
        ),
      ),
    );
  }
}

class _ActivitySection extends StatelessWidget {
  const _ActivitySection({
    required this.operations,
    required this.pinned,
    required this.onOpenDocument,
  });

  final List<OperationHistoryModel> operations;
  final List<DocumentModel> pinned;
  final void Function(DocumentModel) onOpenDocument;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('MMM d, HH:mm');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pinned.isNotEmpty) ...[
              Text('Pinned Shortcuts', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: pinned
                    .map((d) => ActionChip(
                          avatar: const Icon(Icons.push_pin_rounded, size: 15),
                          label: Text(d.title, overflow: TextOverflow.ellipsis),
                          onPressed: () => onOpenDocument(d),
                        ))
                    .toList(),
              ),
              const Divider(height: 24),
            ],
            Text('Daily Activity & History', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (operations.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No operations recorded today yet.'),
              )
            else
              ...operations.map((op) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bolt_rounded, size: 18),
                    title: Text('${op.operationType}: ${op.inputSummary}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(df.format(DateTime.fromMillisecondsSinceEpoch(op.createdAt))),
                  )),
          ],
        ),
      ),
    );
  }
}

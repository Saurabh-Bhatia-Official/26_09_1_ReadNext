import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/errors/app_error.dart';
import '../../../services/activity_log_service.dart';
import '../../../services/file_service.dart';
import '../../../services/pdf/pdf_security_service.dart';
import '../../../state/backend_providers.dart';
import 'tool_common.dart';

class SecurityToolView extends ConsumerStatefulWidget {
  /// 0 = Password Protect & Restrict, 1 = Permissions / Unlock.
  final int initialTab;

  const SecurityToolView({super.key, this.initialTab = 0});

  @override
  ConsumerState<SecurityToolView> createState() => _SecurityToolViewState();
}

class _SecurityToolViewState extends ConsumerState<SecurityToolView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Protect State
  String? _protectFilePath;
  Uint8List? _protectBytes;
  final TextEditingController _userPasswordController = TextEditingController();
  final TextEditingController _ownerPasswordController = TextEditingController();
  bool _allowPrinting = true;
  bool _allowCopying = true;
  bool _allowModifying = false;
  bool _isProtecting = false;

  // Unlock State
  String? _unlockFilePath;
  Uint8List? _unlockBytes;
  String? _inspectedSummary;
  final TextEditingController _unlockPasswordController = TextEditingController();
  bool _isUnlocking = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _userPasswordController.dispose();
    _ownerPasswordController.dispose();
    _unlockPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF Security & Encryption'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Password Protect & Restrict', icon: Icon(Icons.lock_outline)),
            Tab(text: 'Unlock Protected PDF', icon: Icon(Icons.lock_open_outlined)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildProtectTab(theme),
          _buildUnlockTab(theme),
        ],
      ),
    );
  }

  Widget _buildProtectTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [

            // File selection
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.security, color: Colors.red, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _protectFilePath != null ? FileService.getFileName(_protectFilePath!) : 'No PDF selected',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _protectFilePath ?? 'Choose a PDF to encrypt with passwords and restrictions',
                            style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.folder_open),
                      label: Text(_protectFilePath == null ? 'Select PDF' : 'Change'),
                      onPressed: () async {
                        final picked = await FileService.pickPdfFileWithData();
                        if (picked != null && mounted) {
                          setState(() {
                            _protectFilePath = picked.path ?? picked.name;
                            _protectBytes = picked.bytes;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Passwords
            TextField(
              controller: _userPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'User / Document Open Password *',
                hintText: 'Required to open and view the document',
                prefixIcon: Icon(Icons.password),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ownerPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Owner / Permissions Password (Optional)',
                hintText: 'Required to modify security settings or permissions',
                prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 24),

            Text('Permissions & Document Restrictions', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),

            CheckboxListTile(
              title: const Text('Allow Printing'),
              subtitle: const Text('Permit users to print high or low resolution copies'),
              value: _allowPrinting,
              onChanged: (v) => setState(() => _allowPrinting = v ?? true),
            ),
            CheckboxListTile(
              title: const Text('Allow Content Copying'),
              subtitle: const Text('Permit text and image copying to clipboard'),
              value: _allowCopying,
              onChanged: (v) => setState(() => _allowCopying = v ?? true),
            ),
            CheckboxListTile(
              title: const Text('Allow Modifying Contents'),
              subtitle: const Text('Permit page alterations, form filling, and editing'),
              value: _allowModifying,
              onChanged: (v) => setState(() => _allowModifying = v ?? false),
            ),

            const SizedBox(height: 24),

            if (_isProtecting) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],

            FilledButton.icon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              icon: const Icon(Icons.lock),
              label: const Text('Encrypt & Protect PDF', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              onPressed: (_protectFilePath != null && !_isProtecting) ? _handleProtect : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnlockTab(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.lock_open, color: Colors.green, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _unlockFilePath != null ? FileService.getFileName(_unlockFilePath!) : 'No PDF selected',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _unlockFilePath ?? 'Choose a password-protected PDF to permanently remove security',
                            style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.folder_open),
                      label: const Text('Browse'),
                      onPressed: _isUnlocking ? null : _pickUnlockPdf,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_inspectedSummary != null)
              Card(
                color: Colors.blue.withValues(alpha: 0.06),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.policy_outlined, color: Colors.blue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Permission Inspector: $_inspectedSummary',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _unlockPasswordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Document Password *',
                hintText: 'Enter authorized password to remove protection',
                prefixIcon: Icon(Icons.key),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            if (_isUnlocking) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              icon: const Icon(Icons.lock_open),
              label: const Text('Unlock & Save Decrypted PDF', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              onPressed: (_unlockFilePath != null && !_isUnlocking) ? _handleUnlock : null,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickUnlockPdf() async {
    final picked = await FileService.pickPdfFileWithData();
    if (picked != null && mounted) {
      final info = PdfSecurityService.inspectPermissions(picked.bytes);
      setState(() {
        _unlockFilePath = picked.path ?? picked.name;
        _unlockBytes = picked.bytes;
        _inspectedSummary = info.summary;
      });
    }
  }

  Future<void> _handleProtect() async {
    final bytes = _protectBytes;
    if (_protectFilePath == null || bytes == null) return;
    final password = _userPasswordController.text.trim();
    final ownerPwd = _ownerPasswordController.text.trim();
    if (password.isEmpty && ownerPwd.isEmpty) {
      showToolSnack(
        context,
        'Please enter a user or owner password.',
        isError: true,
      );
      return;
    }

    final existing = PdfSecurityService.inspectPermissions(bytes);
    if (existing.encrypted) {
      showToolSnack(
        context,
        'This PDF is already password-protected. Unlock it first before applying new protection.',
        isError: true,
      );
      return;
    }

    setState(() => _isProtecting = true);

    try {
      final fileName = FileService.getFileName(_protectFilePath!);
      final permissions = SecurityPermissions(
        allowPrinting: _allowPrinting,
        allowCopying: _allowCopying,
        allowModifying: _allowModifying,
        allowAnnotating: true,
      );

      Uint8List protectedBytes;
      String modeLabel = '128-bit Standard PDF Encryption (RC4)';
      final engine = ref.read(pdfEngineProvider);
      if (ref.read(apiClientProvider).hasToken) {
        try {
          protectedBytes = await engine.protectPdfOnline(
            pdfBytes: bytes,
            fileName: fileName,
            userPassword: password,
            ownerPassword: ownerPwd.isNotEmpty ? ownerPwd : password,
            allowPrint: _allowPrinting,
            allowCopy: _allowCopying,
            allowModify: _allowModifying,
          );
          modeLabel = '128-bit Standard PDF Encryption (PDFBox)';
        } on TimeoutException {
          protectedBytes = await PdfSecurityService.protectPdf(
            pdfBytes: bytes,
            password: password,
            ownerPassword: ownerPwd.isNotEmpty ? ownerPwd : null,
            permissions: permissions,
          );
        } on AppError {
          rethrow;
        } catch (e) {
          // Offline or transport failure: fall back to local RC4-128 encryption.
          protectedBytes = await PdfSecurityService.protectPdf(
            pdfBytes: bytes,
            password: password,
            ownerPassword: ownerPwd.isNotEmpty ? ownerPwd : null,
            permissions: permissions,
          );
        }
      } else {
        protectedBytes = await PdfSecurityService.protectPdf(
          pdfBytes: bytes,
          password: password,
          ownerPassword: ownerPwd.isNotEmpty ? ownerPwd : null,
          permissions: permissions,
        );
      }

      final baseName = fileName.replaceAll(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      );
      final outName = '${baseName}_protected.pdf';
      final savePath = await FileService.savePdfFile(
        fileName: outName,
        bytes: protectedBytes,
        dialogTitle: 'Save Protected PDF',
      );

      if (savePath != null && mounted) {
        await ActivityLogService.add(
          operation: 'Password Protect & Permissions',
          title: 'Protected $fileName',
          detail: modeLabel,
          outputPath: savePath,
        );
        if (!mounted) return;
        showToolSnack(
          context,
          'Protected PDF saved ($modeLabel) to $savePath',
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => openPdfInViewer(
              context,
              ref,
              path: kIsWeb ? null : savePath,
              bytes: protectedBytes,
              name: outName,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) showToolSnack(context, 'Protect failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isProtecting = false);
    }
  }

  Future<void> _handleUnlock() async {
    final bytes = _unlockBytes;
    if (_unlockFilePath == null || bytes == null) return;
    final pass = _unlockPasswordController.text.trim();
    if (pass.isEmpty) {
      showToolSnack(
        context,
        'Please enter the document password.',
        isError: true,
      );
      return;
    }

    final info = PdfSecurityService.inspectPermissions(bytes);
    if (!info.encrypted) {
      showToolSnack(
        context,
        'This PDF is not password protected.',
        isError: true,
      );
      return;
    }

    setState(() => _isUnlocking = true);

    try {
      final fileName = FileService.getFileName(_unlockFilePath!);
      Uint8List unlockedBytes;
      if (info.standardEncryption && ref.read(apiClientProvider).hasToken) {
        try {
          unlockedBytes = await ref.read(pdfEngineProvider).unlockPdfOnline(
                pdfBytes: bytes,
                fileName: fileName,
                password: pass,
              );
        } on AppError {
          rethrow;
        } catch (_) {
          unlockedBytes = await PdfSecurityService.removePassword(
            protectedBytes: bytes,
            password: pass,
          );
        }
      } else {
        unlockedBytes = await PdfSecurityService.removePassword(
          protectedBytes: bytes,
          password: pass,
        );
      }

      final baseName = fileName.replaceAll(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      );
      final outName = '${baseName}_unlocked.pdf';
      final savePath = await FileService.savePdfFile(
        fileName: outName,
        bytes: unlockedBytes,
        dialogTitle: 'Save Unlocked PDF',
      );

      if (savePath != null && mounted) {
        await ActivityLogService.add(
          operation: 'Unlock Protected PDF',
          title: 'Unlocked $fileName',
          detail: 'Removed password & restrictions',
          outputPath: savePath,
        );
        if (!mounted) return;
        showToolSnack(
          context,
          'Unlocked PDF saved to $savePath',
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => openPdfInViewer(
              context,
              ref,
              path: kIsWeb ? null : savePath,
              bytes: unlockedBytes,
              name: outName,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) showToolSnack(context, 'Unlock failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUnlocking = false);
    }
  }
}

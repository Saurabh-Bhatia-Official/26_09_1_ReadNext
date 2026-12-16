import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/app_models.dart';
import '../../presentation/providers/app_providers.dart';

class NotesDialog extends ConsumerStatefulWidget {
  const NotesDialog({super.key});

  @override
  ConsumerState<NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends ConsumerState<NotesDialog> {
  List<NoteModel> _notes = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadNotes);
  }

  Future<void> _loadNotes() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    try {
      final notes = await ref.read(libraryRepoProvider).listNotes(user.id);
      if (mounted) {
        setState(() {
          _notes = notes;
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to load notes: $error';
        });
      }
    }
  }

  Future<void> _editNote({NoteModel? note}) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final titleController = TextEditingController(text: note?.title ?? '');
    final contentController = TextEditingController(text: note?.content ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(note == null ? 'New Note' : 'Edit Note'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: contentController,
                minLines: 4,
                maxLines: 10,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await ref
            .read(libraryRepoProvider)
            .saveNote(
              userId: user.id,
              id: note?.id,
              title: titleController.text,
              content: contentController.text,
            );
        await _loadNotes();
      } catch (error) {
        if (mounted) setState(() => _error = error.toString());
      }
    }
    titleController.dispose();
    contentController.dispose();
  }

  Future<void> _deleteNote(NoteModel note) async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    await ref.read(libraryRepoProvider).deleteNote(user.id, note.id);
    await _loadNotes();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Offline Notes'),
    content: SizedBox(
      width: 520,
      height: 440,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : _notes.isEmpty
          ? const Center(
              child: Text(
                'No notes yet. Create a note to keep it on this device.',
              ),
            )
          : ListView.separated(
              itemCount: _notes.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final note = _notes[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    note.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _editNote(note: note),
                  trailing: IconButton(
                    tooltip: 'Delete note',
                    onPressed: () => _deleteNote(note),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                );
              },
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton.icon(
        onPressed: () => _editNote(),
        icon: const Icon(Icons.add),
        label: const Text('New Note'),
      ),
    ],
  );
}

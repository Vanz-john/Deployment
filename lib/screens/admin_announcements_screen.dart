import 'package:flutter/material.dart';
import '../models/announcement.dart';
import '../services/api_service.dart';

class AdminAnnouncementsScreen extends StatefulWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  State<AdminAnnouncementsScreen> createState() =>
      _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends State<AdminAnnouncementsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Announcement> _announcements = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final announcements = await ApiService().getAnnouncements();
      if (!mounted) return;
      setState(() {
        _announcements = announcements;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _edit({Announcement? announcement}) async {
    final title = TextEditingController(text: announcement?.title ?? '');
    final body = TextEditingController(text: announcement?.body ?? '');
    final category = TextEditingController(text: announcement?.category ?? '');
    final formKey = GlobalKey<FormState>();
    var priority = announcement?.priority ?? 'medium';
    var isPinned = announcement?.isPinned ?? false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(announcement == null
              ? 'New announcement'
              : 'Edit announcement'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: const InputDecoration(labelText: 'Title'),
                      validator: _required,
                    ),
                    TextFormField(
                      controller: body,
                      minLines: 3,
                      maxLines: 6,
                      decoration: const InputDecoration(labelText: 'Message'),
                      validator: _required,
                    ),
                    TextFormField(
                      controller: category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      validator: _required,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: priority,
                      decoration: const InputDecoration(labelText: 'Priority'),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(
                            value: 'medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => priority = value);
                        }
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pin announcement'),
                      value: isPinned,
                      onChanged: (value) =>
                          setDialogState(() => isPinned = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'title': title.text.trim(),
                  'body': body.text.trim(),
                  'category': category.text.trim(),
                  'priority': priority,
                  'is_pinned': isPinned,
                  'expires_at': null,
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    body.dispose();
    category.dispose();
    if (result == null) return;

    try {
      if (announcement == null) {
        await ApiService().createAnnouncement(result);
      } else {
        await ApiService().updateAnnouncement(announcement.id, result);
      }
      await _load();
      _showMessage(announcement == null
          ? 'Announcement published.'
          : 'Announcement updated.');
    } catch (error) {
      _showMessage('Could not save announcement: $error', isError: true);
    }
  }

  Future<void> _delete(Announcement announcement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text('Delete "${announcement.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService().deleteAnnouncement(announcement.id);
      await _load();
      _showMessage('Announcement deleted.');
    } catch (error) {
      _showMessage('Could not delete announcement: $error', isError: true);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Announcements'),
        actions: [
          IconButton(
            tooltip: 'Add announcement',
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _announcements.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 180),
                            Center(child: Text('No announcements yet.')),
                          ],
                        )
                      : ListView.builder(
                          itemCount: _announcements.length,
                          itemBuilder: (context, index) {
                            final announcement = _announcements[index];
                            return ListTile(
                              title: Text(announcement.title),
                              subtitle: Text(
                                '${announcement.category} · ${announcement.priority}',
                              ),
                              leading: Icon(announcement.isPinned
                                  ? Icons.push_pin
                                  : Icons.campaign_outlined),
                              trailing: Wrap(
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () =>
                                        _edit(announcement: announcement),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    onPressed: () => _delete(announcement),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Add announcement'),
      ),
    );
  }
}

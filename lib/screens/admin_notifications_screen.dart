import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _broadcasts = [];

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
      final broadcasts = await ApiService().getNotificationBroadcasts();
      if (!mounted) return;
      setState(() {
        _broadcasts = broadcasts;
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

  Future<void> _edit({Map<String, dynamic>? broadcast}) async {
    final title = TextEditingController(
      text: broadcast?['title'] as String? ?? '',
    );
    final message = TextEditingController(
      text: broadcast?['message'] as String? ?? '',
    );
    final formKey = GlobalKey<FormState>();
    var type = broadcast?['type'] as String? ?? 'general';
    const types = ['general', 'event', 'academic', 'alert'];
    if (!types.contains(type)) type = 'general';

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(broadcast == null
              ? 'Send notification'
              : 'Edit broadcast'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: _required,
                  ),
                  TextFormField(
                    controller: message,
                    minLines: 3,
                    maxLines: 6,
                    decoration:
                        const InputDecoration(labelText: 'Notification'),
                    validator: _required,
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: types
                        .map((value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => type = value);
                      }
                    },
                  ),
                  if (broadcast == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'This will be sent to every registered account.',
                      ),
                    ),
                ],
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
                  'message': message.text.trim(),
                  'type': type,
                });
              },
              child: Text(broadcast == null ? 'Send' : 'Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    message.dispose();
    if (result == null) return;

    try {
      if (broadcast == null) {
        await ApiService().createNotificationBroadcast(result);
      } else {
        await ApiService().updateNotificationBroadcast(
          broadcast['id'] as String,
          result,
        );
      }
      await _load();
      _showMessage(
        broadcast == null ? 'Notification sent.' : 'Broadcast updated.',
      );
    } catch (error) {
      _showMessage('Could not save notification: $error', isError: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> broadcast) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete broadcast?'),
        content: Text(
          'Delete "${broadcast['title']}" from recipients’ notifications?',
        ),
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
      await ApiService().deleteNotificationBroadcast(
        broadcast['id'] as String,
      );
      await _load();
      _showMessage('Broadcast deleted.');
    } catch (error) {
      _showMessage('Could not delete broadcast: $error', isError: true);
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
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Send notification',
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
                  child: _broadcasts.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 180),
                            Center(child: Text('No notification broadcasts.')),
                          ],
                        )
                      : ListView.builder(
                          itemCount: _broadcasts.length,
                          itemBuilder: (context, index) {
                            final broadcast = _broadcasts[index];
                            return ListTile(
                              title: Text(broadcast['title'] as String),
                              subtitle: Text(
                                '${broadcast['type']} · ${broadcast['created_at']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              leading: const Icon(Icons.notifications_outlined),
                              trailing: Wrap(
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () => _edit(broadcast: broadcast),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    onPressed: () => _delete(broadcast),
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
        icon: const Icon(Icons.send_outlined),
        label: const Text('Send broadcast'),
      ),
    );
  }
}

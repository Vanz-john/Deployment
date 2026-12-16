import 'package:flutter/material.dart';
import '../models/event.dart';
import '../services/api_service.dart';

class AdminEventsScreen extends StatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  State<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends State<AdminEventsScreen> {
  bool _isLoading = true;
  String? _error;
  List<Event> _events = [];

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
      final events = await ApiService().getEvents();
      if (!mounted) return;
      setState(() {
        _events = events;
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

  Future<void> _edit({Event? event}) async {
    final title = TextEditingController(text: event?.title ?? '');
    final description = TextEditingController(text: event?.description ?? '');
    final location = TextEditingController(text: event?.location ?? '');
    final date = TextEditingController(
      text: event?.date ?? DateTime.now().toIso8601String().substring(0, 10),
    );
    final time = TextEditingController(
      text: event?.timeStart.substring(0, 5) ?? '09:00',
    );
    final category = TextEditingController(text: event?.category ?? '');
    final capacity = TextEditingController(
      text: event?.capacity.toString() ?? '100',
    );
    final formKey = GlobalKey<FormState>();
    var isFree = event?.isFree ?? true;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(event == null ? 'New event' : 'Edit event'),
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
                      controller: description,
                      minLines: 2,
                      maxLines: 4,
                      decoration:
                          const InputDecoration(labelText: 'Description'),
                    ),
                    TextFormField(
                      controller: location,
                      decoration: const InputDecoration(labelText: 'Location'),
                      validator: _required,
                    ),
                    TextFormField(
                      controller: date,
                      decoration: const InputDecoration(
                        labelText: 'Date (YYYY-MM-DD)',
                        hintText: '2026-12-31',
                      ),
                      validator: (value) => value != null &&
                              RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
                          ? null
                          : 'Enter a date as YYYY-MM-DD',
                    ),
                    TextFormField(
                      controller: time,
                      decoration: const InputDecoration(
                        labelText: 'Start time (HH:MM)',
                        hintText: '09:00',
                      ),
                      validator: (value) => value != null &&
                              RegExp(r'^\d{2}:\d{2}$').hasMatch(value)
                          ? null
                          : 'Enter a time as HH:MM',
                    ),
                    TextFormField(
                      controller: category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      validator: _required,
                    ),
                    TextFormField(
                      controller: capacity,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Capacity'),
                      validator: (value) {
                        final number = int.tryParse(value ?? '');
                        return number != null && number > 0
                            ? null
                            : 'Enter a positive number';
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Free event'),
                      value: isFree,
                      onChanged: (value) =>
                          setDialogState(() => isFree = value),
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
                  'description': description.text.trim(),
                  'location': location.text.trim(),
                  'date': date.text.trim(),
                  'time_start': time.text.trim(),
                  'category': category.text.trim(),
                  'capacity': int.parse(capacity.text),
                  'is_free': isFree,
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    title.dispose();
    description.dispose();
    location.dispose();
    date.dispose();
    time.dispose();
    category.dispose();
    capacity.dispose();
    if (result == null) return;

    try {
      if (event == null) {
        await ApiService().createEvent(result);
      } else {
        await ApiService().updateEvent(event.id, result);
      }
      await _load();
      _showMessage(event == null ? 'Event created.' : 'Event updated.');
    } catch (error) {
      _showMessage('Could not save event: $error', isError: true);
    }
  }

  Future<void> _delete(Event event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text(
          'Delete "${event.title}"? Existing RSVPs will also be removed.',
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
      await ApiService().deleteEvent(event.id);
      await _load();
      _showMessage('Event deleted.');
    } catch (error) {
      _showMessage('Could not delete event: $error', isError: true);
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
        title: const Text('Events'),
        actions: [
          IconButton(
            tooltip: 'Add event',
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
                  child: _events.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 180),
                            Center(child: Text('No events yet.')),
                          ],
                        )
                      : ListView.builder(
                          itemCount: _events.length,
                          itemBuilder: (context, index) {
                            final event = _events[index];
                            return ListTile(
                              title: Text(event.title),
                              subtitle: Text(
                                '${event.date} · ${event.location} · ${event.category}',
                              ),
                              leading: const Icon(Icons.event_outlined),
                              trailing: Wrap(
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: () => _edit(event: event),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    onPressed: () => _delete(event),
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
        label: const Text('Add event'),
      ),
    );
  }
}

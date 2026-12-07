import 'package:flutter/material.dart';

class ActivityInboxScope extends InheritedWidget {
  const ActivityInboxScope({required this.inbox, required super.child});

  final ActivityInbox inbox;

  static ActivityInbox of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ActivityInboxScope>()!.inbox;

  @override
  bool updateShouldNotify(ActivityInboxScope oldWidget) =>
      inbox != oldWidget.inbox;
}

class ActivityInbox extends ChangeNotifier {
  final _messages = <String, String>{};
  int _unread = 0;

  int get unread => _unread;
  Iterable<String> get newestFirst => _messages.values.toList().reversed;

  void add(String key, String message) {
    if (_messages.containsKey(key)) return;
    _messages[key] = message;
    _unread++;
    notifyListeners();
  }

  void markRead() {
    if (_unread == 0) return;
    _unread = 0;
    notifyListeners();
  }
}

class NotificationBell extends StatelessWidget {
  const NotificationBell(this.inbox, {super.key});

  final ActivityInbox inbox;

  void _openInbox(BuildContext context) {
    inbox.markRead();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Notificações'),
        scrollable: true,
        content: ListenableBuilder(
          listenable: inbox,
          builder: (_, _) {
            final messages = inbox.newestFirst;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                if (messages.isEmpty) const Text('Sem notificações.'),
                for (final message in messages) Text(message),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: inbox,
    builder: (context, _) => IconButton(
      tooltip: 'Notificações',
      icon: Badge.count(
        count: inbox.unread,
        isLabelVisible: inbox.unread > 0,
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => _openInbox(context),
    ),
  );
}

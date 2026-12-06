import 'package:flutter/material.dart';

class CustomerActivity extends ChangeNotifier {
  CustomerActivity() {
    _guest.add('welcome', 'Boas-vindas!');
  }

  final _guest = ActivityInbox();
  final _accounts = <String, ActivityInbox>{};
  String? _id;
  String? name;

  ActivityInbox get inbox => _accounts[_id] ?? _guest;

  void signIn(String id, String customerName) {
    _id = id;
    name = customerName;
    final current = _accounts.putIfAbsent(id, ActivityInbox.new);
    current.add('welcome', 'Boas-vindas, $customerName!');
    notifyListeners();
  }

  void signOut() {
    _id = null;
    name = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _guest.dispose();
    for (final account in _accounts.values) {
      account.dispose();
    }
    super.dispose();
  }
}

class CustomerActivityScope extends InheritedNotifier<CustomerActivity> {
  const CustomerActivityScope({
    required CustomerActivity activity,
    required super.child,
  }) : super(notifier: activity);

  static CustomerActivity of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CustomerActivityScope>()!
      .notifier!;

  static CustomerActivity read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CustomerActivityScope>()!.notifier!;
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

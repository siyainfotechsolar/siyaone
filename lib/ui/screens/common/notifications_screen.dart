import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/platform_models.dart';
import '../../../data/services/platform_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.platformService});

  final PlatformService? platformService;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final PlatformService _service;
  List<PlatformNotification> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.platformService ?? PlatformService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.fetchMyNotifications();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load notifications offline.';
        _loading = false;
      });
    }
  }

  Future<void> _markRead(PlatformNotification n) async {
    if (n.isRead) return;
    try {
      await _service.markNotificationRead(n.id);
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : _items.isEmpty
                  ? const Center(
                      child: Text(
                        'No notifications yet.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = _items[i];
                        return Card(
                          color: n.isRead ? Colors.white : AppColors.surfaceTint,
                          child: ListTile(
                            onTap: () => _markRead(n),
                            leading: Icon(
                              n.isRead
                                  ? Icons.notifications_none_rounded
                                  : Icons.notifications_active_rounded,
                              color: n.isRead
                                  ? AppColors.textSecondary
                                  : AppColors.primaryDarkBlue,
                            ),
                            title: Text(
                              n.title,
                              style: TextStyle(
                                fontWeight:
                                    n.isRead ? FontWeight.w500 : FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${n.message}\n${AppFormatters.dateDisplay(n.createdAt)}',
                            ),
                            isThreeLine: true,
                          ),
                        );
                      },
                    ),
    );
  }
}

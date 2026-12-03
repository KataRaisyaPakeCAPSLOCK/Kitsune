import 'package:flutter/material.dart';

import '../../../core/services/kitsune_preferences.dart';
import '../../../core/services/kitsune_services.dart';

const _background = Color(0xFF0C0A12);
const _surface = Color(0xFF1A1525);
const _muted = Color(0xFFA59AAF);
const _pink = Color(0xFFF178A7);

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = KitsuneScope.maybeOf(context)?.preferences;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        title: const Text('Notifikasi',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: prefs == null
            ? _list(const [])
            : ListenableBuilder(
                listenable: prefs,
                builder: (context, _) => _list(
                  prefs.reminders,
                  onRemove: (key) => prefs.removeReminder(key),
                  onClearAll: prefs.reminders.isEmpty
                      ? null
                      : () => prefs.clearReminders(),
                ),
              ),
      ),
    );
  }

  Widget _list(
    List<ScheduleReminder> reminders, {
    ValueChanged<String>? onRemove,
    VoidCallback? onClearAll,
  }) =>
      ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Row(children: [
            const Expanded(
              child: Text('Pengingat Jadwal',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
            ),
            if (onClearAll != null)
              TextButton(
                onPressed: onClearAll,
                style: TextButton.styleFrom(
                    foregroundColor: _pink,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero),
                child: const Text('Hapus Semua',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ]),
          const SizedBox(height: 14),
          if (reminders.isEmpty)
            const _NotificationTile(
              icon: Icons.event_available_outlined,
              title: 'Belum ada pengingat jadwal',
              message:
                  'Ketuk ikon lonceng di halaman Jadwal untuk menambahkan pengingat episode.',
              time: 'Jadwal',
            )
          else
            for (final reminder in reminders) ...[
              _NotificationTile(
                key: ValueKey('reminder-${reminder.key}'),
                icon: Icons.notifications_active_rounded,
                title: reminder.title,
                message:
                    'Episode ${reminder.episode} dijadwalkan tayang pukul ${reminder.time}.',
                time: '${reminder.date} • ${reminder.time}',
                onDismiss:
                    onRemove == null ? null : () => onRemove(reminder.key),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 14),
          const Text(
            'Pengingat jadwal tersimpan pada akunmu. Push notification sistem belum terhubung.',
            style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
          ),
        ],
      );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.time,
    this.onDismiss,
  });

  final IconData icon;
  final String title;
  final String message;
  final String time;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _pink.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _pink, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(message,
                  style: const TextStyle(
                      color: _muted, fontSize: 12, height: 1.4)),
              const SizedBox(height: 7),
              Text(time,
                  style: const TextStyle(
                      color: _pink, fontSize: 10, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Hapus pengingat',
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, color: _muted, size: 18),
              visualDensity: VisualDensity.compact,
            ),
        ]),
      );
}

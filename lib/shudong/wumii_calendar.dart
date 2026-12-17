// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:matrix/matrix.dart';
import 'package:timezone/timezone.dart' as tz;

/// Wumii: one memo on the personal calendar.
///
/// Memos live in the user's account data, so every device sees the same
/// list. Reminders are plain (inexact) local notifications that each Android
/// device schedules for itself. They are on time when the user allows
/// "Alarms & reminders"; without it Android may delay them to save battery.
class WumiiMemo {
  final String id;
  final String title;
  final String note;

  /// The day, at local midnight.
  final DateTime date;
  final bool allDay;
  final int hour;
  final int minute;

  /// Minutes before the memo to remind, or null for no reminder. All-day
  /// memos remind at 9:00 (0 = that day, 1440 = the day before).
  final int? remind;

  /// Index into [WumiiCalendar.colors].
  final int color;

  const WumiiMemo({
    required this.id,
    required this.title,
    this.note = '',
    required this.date,
    this.allDay = true,
    this.hour = 9,
    this.minute = 0,
    this.remind,
    this.color = 0,
  });

  /// When the memo happens (9:00 for all-day memos).
  DateTime get start => DateTime(
    date.year,
    date.month,
    date.day,
    allDay ? 9 : hour,
    allDay ? 0 : minute,
  );

  DateTime? get remindAt =>
      remind == null ? null : start.subtract(Duration(minutes: remind!));

  bool isOn(DateTime day) =>
      date.year == day.year && date.month == day.month && date.day == day.day;

  WumiiMemo copyWith({
    String? title,
    String? note,
    DateTime? date,
    bool? allDay,
    int? hour,
    int? minute,
    int? Function()? remind,
    int? color,
  }) => WumiiMemo(
    id: id,
    title: title ?? this.title,
    note: note ?? this.note,
    date: date ?? this.date,
    allDay: allDay ?? this.allDay,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    remind: remind == null ? this.remind : remind(),
    color: color ?? this.color,
  );

  static String _two(int n) => n.toString().padLeft(2, '0');

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (note.isNotEmpty) 'note': note,
    'date': '${date.year}-${_two(date.month)}-${_two(date.day)}',
    'all_day': allDay,
    if (!allDay) 'time': '${_two(hour)}:${_two(minute)}',
    if (remind != null) 'remind': remind,
    'color': color,
  };

  static WumiiMemo? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final date = DateTime.tryParse('${json['date']}');
    if (id is! String || title is! String || date == null) return null;
    final time = '${json['time'] ?? ''}'.split(':');
    final remind = json['remind'];
    final color = json['color'];
    return WumiiMemo(
      id: id,
      title: title,
      note: json['note'] is String ? json['note'] as String : '',
      date: DateTime(date.year, date.month, date.day),
      allDay: json['all_day'] != false || time.length != 2,
      hour: time.length == 2 ? int.tryParse(time[0]) ?? 9 : 9,
      minute: time.length == 2 ? int.tryParse(time[1]) ?? 0 : 0,
      remind: remind is int ? remind : null,
      color: color is int && color >= 0 && color < 4 ? color : 0,
    );
  }
}

abstract class WumiiCalendar {
  static const accountDataType = 'app.wumii.calendar';
  static const payloadPrefix = 'wumii_cal:';

  /// Purple, blue, pink, yellow.
  static const colors = [
    Color(0xFF7C4BDA),
    Color(0xFF2F9FD0),
    Color(0xFFDC5A98),
    Color(0xFFE09A2B),
  ];

  /// Memos sorted by day, all-day first, then by time.
  static List<WumiiMemo> load(Client client) {
    final items = client.accountData[accountDataType]?.content['items'];
    if (items is! List) return [];
    return items.map(WumiiMemo.fromJson).whereType<WumiiMemo>().toList()
      ..sort(compare);
  }

  static int compare(WumiiMemo a, WumiiMemo b) {
    final day = a.date.compareTo(b.date);
    if (day != 0) return day;
    if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
    return a.start.compareTo(b.start);
  }

  static List<WumiiMemo> on(List<WumiiMemo> memos, DateTime day) =>
      memos.where((m) => m.isOn(day)).toList();

  static String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(DateTime.now().hashCode & 0xffff).toRadixString(36)}';

  static Future<void> _save(Client client, List<WumiiMemo> memos) async {
    await client.setAccountData(client.userID!, accountDataType, {
      'v': 1,
      'items': [for (final m in memos) m.toJson()],
    });
    unawaited(resync(client, memos: memos));
  }

  static Future<void> put(Client client, WumiiMemo memo) => _save(client, [
    for (final m in load(client))
      if (m.id != memo.id) m,
    memo,
  ]);

  static Future<void> remove(Client client, String id) => _save(client, [
    for (final m in load(client))
      if (m.id != id) m,
  ]);

  // ---- Reminders (Android only) ----

  static bool get remindersSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  /// Whether "Alarms & reminders" is allowed, so reminders fire on time.
  static Future<bool> canBeExact() async {
    if (!remindersSupported) return false;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system page where the user allows "Alarms & reminders".
  static Future<void> requestExact() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e, s) {
      Logs().w('Could not open the exact alarm settings', e, s);
    }
  }

  static final _attached = <String>{};
  static Future<void> _queue = Future.value();

  /// Keeps this device's reminders in step with the memos, also when they
  /// change on another device. Call once per client after the notification
  /// plugin is initialised.
  static void attach(Client client) {
    if (!remindersSupported || !_attached.add(client.clientName)) return;
    (client.accountDataLoading ?? Future.value()).then((_) => resync(client));
    client.onSync.stream
        .where(
          (sync) =>
              sync.accountData?.any((e) => e.type == accountDataType) ?? false,
        )
        .listen((_) => resync(client));
  }

  /// Notification id for a memo, kept away from the chat notifications.
  static int _notificationId(String memoId) {
    var hash = 0x811c9dc5;
    for (final unit in memoId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return 0x3c000000 + (hash & 0x00ffffff);
  }

  static Future<void> resync(Client client, {List<WumiiMemo>? memos}) {
    if (!remindersSupported) return Future.value();
    return _queue = _queue.then((_) async {
      try {
        await _resync(client, memos ?? load(client));
      } catch (e, s) {
        Logs().w('Wumii calendar reminders could not be scheduled', e, s);
      }
    });
  }

  static Future<void> _resync(Client client, List<WumiiMemo> memos) async {
    final plugin = FlutterLocalNotificationsPlugin();
    final now = DateTime.now();
    // Android keeps at most ~500 alarms per app; the next 60 are plenty and
    // the list is rebuilt every time the app starts or a memo changes.
    final upcoming =
        (memos.where((m) => m.remindAt?.isAfter(now) ?? false).toList()
              ..sort((a, b) => a.remindAt!.compareTo(b.remindAt!)))
            .take(60)
            .toList();
    final keep = {for (final m in upcoming) _notificationId(m.id)};
    // Only cancel reminders that are gone. Cancelling one we schedule again
    // can land after the new alarm and remove it, so those are simply
    // overwritten (same id).
    for (final pending in await plugin.pendingNotificationRequests()) {
      if ((pending.payload?.startsWith(payloadPrefix) ?? false) &&
          !keep.contains(pending.id)) {
        await plugin.cancel(id: pending.id);
      }
    }
    final zh = PlatformDispatcher.instance.locale.languageCode == 'zh';
    // On time when "Alarms & reminders" is allowed, otherwise Android may
    // delay the reminder a little to save battery.
    final mode = await canBeExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'wumii_calendar',
        zh ? '行事曆提醒' : 'Calendar reminders',
        channelDescription: zh
            ? '行事曆備忘的提醒通知'
            : 'Reminders for your calendar memos',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        icon: 'notifications_icon',
      ),
    );
    for (final memo in upcoming) {
      final body = [
        describeWhen(memo, zh: zh),
        if (memo.note.isNotEmpty) memo.note.split('\n').first,
      ].join(' · ');
      await plugin.zonedSchedule(
        id: _notificationId(memo.id),
        title: '📅 ${memo.title}',
        body: body,
        scheduledDate: tz.TZDateTime.from(memo.remindAt!.toUtc(), tz.UTC),
        notificationDetails: details,
        androidScheduleMode: mode,
        payload: '$payloadPrefix${memo.id}',
      );
    }
  }

  /// "Today 14:30", "Tomorrow · all day", "12/24 (Thu) 14:30".
  static String describeWhen(
    WumiiMemo memo, {
    required bool zh,
    DateTime? now,
  }) {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = memo.date.difference(today).inDays;
    const zhWeek = ['一', '二', '三', '四', '五', '六', '日'];
    const enWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final day = switch (diff) {
      0 => zh ? '今天' : 'Today',
      1 => zh ? '明天' : 'Tomorrow',
      _ =>
        zh
            ? '${memo.date.month}/${memo.date.day}（${zhWeek[memo.date.weekday - 1]}）'
            : '${enWeek[memo.date.weekday - 1]} ${memo.date.month}/${memo.date.day}',
    };
    final time = memo.allDay
        ? (zh ? '全天' : 'all day')
        : '${WumiiMemo._two(memo.hour)}:${WumiiMemo._two(memo.minute)}';
    return zh ? '$day $time' : '$day, $time';
  }
}

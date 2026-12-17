// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/shudong/chat_theme.dart';
import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_calendar.dart';
import 'package:fluffychat/utils/account_config.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<void> openWumiiCalendar(BuildContext context, {String? focusId}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => WumiiCalendarPage(focusId: focusId)),
    );

/// Opens the calendar at the memo when a calendar reminder is tapped.
/// Returns false when [payload] is not a calendar reminder.
bool wumiiCalendarHandleTap(String? payload, GoRouter? router) {
  if (payload == null || !payload.startsWith(WumiiCalendar.payloadPrefix)) {
    return false;
  }
  final id = payload.substring(WumiiCalendar.payloadPrefix.length);
  () async {
    for (var i = 0; i < 20; i++) {
      final context = router?.routerDelegate.navigatorKey.currentContext;
      if (context != null && context.mounted) {
        await openWumiiCalendar(context, focusId: id);
        return;
      }
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }();
  return true;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

class WumiiCalendarPage extends StatefulWidget {
  final String? focusId;
  const WumiiCalendarPage({super.key, this.focusId});

  @override
  State<WumiiCalendarPage> createState() => _WumiiCalendarPageState();
}

class _WumiiCalendarPageState extends State<WumiiCalendarPage> {
  static const _basePage = 1200;
  late final DateTime _baseMonth;
  late final PageController _pages;
  late DateTime _month;
  late DateTime _selected;
  bool _focused = false;

  /// Ask about "Alarms & reminders" at most once per app run.
  static bool _askedExact = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _baseMonth = DateTime(now.year, now.month);
    _month = _baseMonth;
    _selected = _day(now);
    _pages = PageController(initialPage: _basePage);
    // Picks up a permission change made in system settings.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) WumiiCalendar.resync(Matrix.of(context).client);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  DateTime _monthAt(int page) =>
      DateTime(_baseMonth.year, _baseMonth.month + page - _basePage);

  int _pageOf(DateTime month) =>
      _basePage +
      (month.year - _baseMonth.year) * 12 +
      month.month -
      _baseMonth.month;

  void _select(DateTime day) {
    setState(() => _selected = _day(day));
    final month = DateTime(day.year, day.month);
    if (month != _month) {
      _pages.animateToPage(
        _pageOf(month),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Opened from a reminder: jump to that memo's day and open it.
  void _focusOnce(List<WumiiMemo> memos) {
    if (_focused || widget.focusId == null) return;
    final memo = memos.where((m) => m.id == widget.focusId).firstOrNull;
    if (memo == null) return;
    _focused = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _select(memo.date);
      _edit(memo);
    });
  }

  Future<void> _edit(WumiiMemo? memo) async {
    final client = Matrix.of(context).client;
    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MemoSheet(
        memo:
            memo ??
            WumiiMemo(
              id: WumiiCalendar.newId(),
              title: '',
              date: _selected,
              hour: (DateTime.now().hour + 1) % 24,
            ),
        isNew: memo == null,
      ),
    );
    if (result == null || !mounted) return;
    if (result.memo?.remind != null && WumiiCalendar.remindersSupported) {
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      if (!_askedExact && !await WumiiCalendar.canBeExact() && mounted) {
        _askedExact = true;
        final s = ShudongStrings.of(context);
        final go = await showOkCancelAlertDialog(
          context: context,
          title: s.exactAlarmTitle,
          message: s.exactAlarmMessage,
          okLabel: s.exactAlarmGo,
          cancelLabel: s.exactAlarmLater,
        );
        if (go == OkCancelResult.ok) await WumiiCalendar.requestExact();
      }
    }
    if (!mounted) return;
    await showFutureLoadingDialog(
      context: context,
      future: () => result.delete
          ? WumiiCalendar.remove(client, result.id)
          : WumiiCalendar.put(client, result.memo!),
    );
    if (mounted && result.memo != null) _select(result.memo!.date);
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final client = Matrix.of(context).client;
    return StreamBuilder(
      stream: client.onSync.stream.where(
        (sync) =>
            sync.accountData?.any(
              (e) => e.type == WumiiCalendar.accountDataType,
            ) ??
            false,
      ),
      builder: (context, _) {
        final memos = WumiiCalendar.load(client);
        _focusOnce(memos);
        final dayMemos = WumiiCalendar.on(memos, _selected);
        return Scaffold(
          appBar: AppBar(
            title: Text(s.calendar),
            actions: [
              TextButton(
                onPressed: () => _select(DateTime.now()),
                child: Text(s.calendarTodayButton),
              ),
              const SizedBox(width: 8),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: s.newMemo,
            onPressed: () => _edit(null),
            child: const Icon(Icons.add),
          ),
          body: LayoutBuilder(
            builder: (context, box) {
              // Six week rows; smaller on short screens so the day's list
              // keeps at least a third of the page.
              final cell = (box.maxHeight * 0.5 / 7).clamp(38.0, 52.0);
              return Column(
                children: [
                  _MonthHeader(
                    title: s.monthTitle(_month),
                    onPrev: () => _pages.previousPage(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    ),
                    onNext: () => _pages.nextPage(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Center(
                              child: Text(
                                s.weekdaysShort[i],
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: i == 0
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: cell * 6,
                    child: PageView.builder(
                      controller: _pages,
                      onPageChanged: (page) =>
                          setState(() => _month = _monthAt(page)),
                      itemBuilder: (context, page) => _MonthGrid(
                        month: _monthAt(page),
                        selected: _selected,
                        memos: memos,
                        cellHeight: cell,
                        onTap: _select,
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _DayList(
                      day: _selected,
                      memos: dayMemos,
                      noMemosAtAll: memos.isEmpty,
                      onTap: _edit,
                      onAdd: () => _edit(null),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String title;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  const _MonthHeader({
    required this.title,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
    child: Row(
      children: [
        IconButton(
          onPressed: onPrev,
          icon: const Icon(Icons.chevron_left),
          tooltip: MaterialLocalizations.of(context).previousMonthTooltip,
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
          tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
        ),
      ],
    ),
  );
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final List<WumiiMemo> memos;
  final double cellHeight;
  final void Function(DateTime) onTap;

  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.memos,
    required this.cellHeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = _day(DateTime.now());
    // Weeks start on Sunday.
    final first = month.subtract(Duration(days: month.weekday % 7));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          for (var w = 0; w < 6; w++)
            SizedBox(
              height: cellHeight,
              child: Row(
                children: [
                  for (var d = 0; d < 7; d++)
                    Expanded(
                      child: _DayCell(
                        day: DateTime(
                          first.year,
                          first.month,
                          first.day + w * 7 + d,
                        ),
                        month: month,
                        today: today,
                        selected: selected,
                        memos: memos,
                        theme: theme,
                        onTap: onTap,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final List<WumiiMemo> memos;
  final ThemeData theme;
  final void Function(DateTime) onTap;

  const _DayCell({
    required this.day,
    required this.month,
    required this.today,
    required this.selected,
    required this.memos,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    final inMonth = day.month == month.month;
    final isToday = day == today;
    final isSelected = day == selected;
    final dots = memos.where((m) => m.isOn(day)).take(3).toList();
    final numberColor = isToday
        ? scheme.onPrimary
        : !inMonth
        ? scheme.onSurface.withAlpha(90)
        : day.weekday == DateTime.sunday
        ? scheme.error
        : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        // A light tint, so the selected day never looks like today's circle.
        color: isSelected ? scheme.primary.withAlpha(36) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onTap(day),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: isToday
                    ? BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${day.day}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: numberColor,
                    fontWeight: isToday || isSelected
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final m in dots)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: WumiiCalendar.colors[m.color].withAlpha(
                            inMonth ? 255 : 110,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayList extends StatelessWidget {
  final DateTime day;
  final List<WumiiMemo> memos;
  final bool noMemosAtAll;
  final void Function(WumiiMemo) onTap;
  final VoidCallback onAdd;

  const _DayList({
    required this.day,
    required this.memos,
    required this.noMemosAtAll,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final set = WumiiChatThemes.characterSetFor(
      Matrix.of(context).client.applicationAccountConfig.wallpaperUrl,
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.dayTitle(day),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (memos.isNotEmpty)
                Text(
                  s.memoCount(memos.length),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        if (noMemosAtAll)
          _EmptyState(
            image: 'assets/themes/chars/${set}_2.webp',
            title: s.calendarEmptyTitle,
            subtitle: s.calendarEmptySubtitle,
            action: FilledButton.tonalIcon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(s.calendarFirstMemo),
            ),
          )
        else if (memos.isEmpty)
          _EmptyState(
            image: 'assets/themes/chars/${set}_3.webp',
            title: s.calendarFreeDay,
          )
        else
          for (final memo in memos) _MemoTile(memo: memo, onTap: onTap),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String image;
  final String title;
  final String? subtitle;
  final Widget? action;

  const _EmptyState({
    required this.image,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
        children: [
          ExcludeSemantics(child: Image.asset(image, width: 84, height: 84)),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class _MemoTile extends StatelessWidget {
  final WumiiMemo memo;
  final void Function(WumiiMemo) onTap;
  const _MemoTile({required this.memo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final when = memo.allDay
        ? s.memoAllDay
        : '${memo.hour.toString().padLeft(2, '0')}:'
              '${memo.minute.toString().padLeft(2, '0')}';
    final subtitle = [
      when,
      if (memo.remind != null) s.remindSummary(memo.remind!, memo.allDay),
    ].join(' · ');
    return ListTile(
      onTap: () => onTap(memo),
      leading: Container(
        width: 5,
        height: 38,
        decoration: BoxDecoration(
          color: WumiiCalendar.colors[memo.color],
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      minLeadingWidth: 5,
      title: Text(memo.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        memo.note.isEmpty ? subtitle : '$subtitle\n${memo.note}',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: memo.remind == null
          ? null
          : Icon(
              Icons.notifications_active_outlined,
              size: 20,
              color: theme.colorScheme.primary,
            ),
    );
  }
}

class _SheetResult {
  final String id;
  final WumiiMemo? memo;
  final bool delete;
  const _SheetResult.save(WumiiMemo this.memo) : id = '', delete = false;
  const _SheetResult.delete(this.id) : memo = null, delete = true;
}

class _MemoSheet extends StatefulWidget {
  final WumiiMemo memo;
  final bool isNew;
  const _MemoSheet({required this.memo, required this.isNew});

  @override
  State<_MemoSheet> createState() => _MemoSheetState();
}

class _MemoSheetState extends State<_MemoSheet> {
  late final TextEditingController _title = TextEditingController(
    text: widget.memo.title,
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.memo.note,
  );
  late WumiiMemo _memo = widget.memo;

  static const _timedReminders = [0, 10, 60, 1440];
  static const _allDayReminders = [0, 1440];

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _memo.date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _memo = _memo.copyWith(date: picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _memo.hour, minute: _memo.minute),
    );
    if (picked != null) {
      setState(
        () => _memo = _memo.copyWith(hour: picked.hour, minute: picked.minute),
      );
    }
  }

  void _setAllDay(bool allDay) {
    var remind = _memo.remind;
    // 10 minutes / 1 hour before make no sense for an all-day memo.
    if (allDay && remind != null && !_allDayReminders.contains(remind)) {
      remind = 0;
    }
    setState(
      () => _memo = _memo.copyWith(allDay: allDay, remind: () => remind),
    );
  }

  Future<void> _delete() async {
    final s = ShudongStrings.of(context);
    final ok = await showOkCancelAlertDialog(
      context: context,
      title: s.memoDeleteConfirm,
      okLabel: s.memoDelete,
      isDestructive: true,
    );
    if (ok == OkCancelResult.ok && mounted) {
      Navigator.of(context).pop(_SheetResult.delete(_memo.id));
    }
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    Navigator.of(context).pop(
      _SheetResult.save(_memo.copyWith(title: title, note: _note.text.trim())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final reminders = _memo.allDay ? _allDayReminders : _timedReminders;
    final remindAt = _memo.remindAt;
    final past = remindAt != null && remindAt.isBefore(DateTime.now());
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.isNew ? s.newMemo : s.editMemo,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!widget.isNew)
                        TextButton.icon(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(s.memoDelete),
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _title,
                    autofocus: widget.isNew,
                    maxLength: 100,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: s.memoTitleHint,
                      counterText: '',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _note,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      hintText: s.memoNoteHint,
                      counterText: '',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_outlined),
                    title: Text(s.memoDate),
                    trailing: Text(
                      s.dayTitle(_memo.date),
                      style: theme.textTheme.bodyLarge,
                    ),
                    onTap: _pickDate,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.wb_sunny_outlined),
                    title: Text(s.memoAllDay),
                    value: _memo.allDay,
                    onChanged: _setAllDay,
                  ),
                  if (!_memo.allDay)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule_outlined),
                      title: Text(s.memoTime),
                      trailing: Text(
                        localizations.formatTimeOfDay(
                          TimeOfDay(hour: _memo.hour, minute: _memo.minute),
                          alwaysUse24HourFormat: true,
                        ),
                        style: theme.textTheme.bodyLarge,
                      ),
                      onTap: _pickTime,
                    ),
                  const SizedBox(height: 8),
                  Text(s.memoRemind, style: theme.textTheme.labelLarge),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: Text(s.remindNone),
                        selected: _memo.remind == null,
                        onSelected: (_) => setState(
                          () => _memo = _memo.copyWith(remind: () => null),
                        ),
                      ),
                      for (final minutes in reminders)
                        ChoiceChip(
                          label: Text(s.remindLabel(minutes, _memo.allDay)),
                          selected: _memo.remind == minutes,
                          onSelected: (_) => setState(
                            () => _memo = _memo.copyWith(remind: () => minutes),
                          ),
                        ),
                    ],
                  ),
                  if (_memo.remind != null &&
                      (past || !WumiiCalendar.remindersSupported))
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        past ? s.remindPast : s.remindWebOnly,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: past
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(s.memoColor, style: theme.textTheme.labelLarge),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 0; i < WumiiCalendar.colors.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => setState(
                              () => _memo = _memo.copyWith(color: i),
                            ),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: WumiiCalendar.colors[i],
                                shape: BoxShape.circle,
                                border: _memo.color == i
                                    ? Border.all(
                                        color: theme.colorScheme.onSurface,
                                        width: 3,
                                      )
                                    : null,
                              ),
                              child: _memo.color == i
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // The save button stays visible while the fields scroll.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilledButton(
              onPressed: _title.text.trim().isEmpty ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(s.memoSave),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row for the friends and settings pages: "Calendar · 2 today".
class WumiiCalendarTile extends StatelessWidget {
  final bool avatar;
  const WumiiCalendarTile({super.key, this.avatar = false});

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final client = Matrix.of(context).client;
    final today = WumiiCalendar.on(
      WumiiCalendar.load(client),
      _day(DateTime.now()),
    ).length;
    const icon = Icon(Icons.calendar_month_outlined);
    return ListTile(
      leading: avatar ? const CircleAvatar(child: icon) : icon,
      title: Text(s.calendar),
      subtitle: today > 0
          ? Text(s.calendarToday(today))
          : avatar
          ? null
          : Text(s.calendarSubtitle),
      trailing: const Icon(Icons.chevron_right_outlined),
      onTap: () => openWumiiCalendar(context),
    );
  }
}

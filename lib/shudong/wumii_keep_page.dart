// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:fluffychat/shudong/shudong_strings.dart';
import 'package:fluffychat/shudong/wumii_keep.dart';
import 'package:fluffychat/shudong/wumii_sticker_view.dart';
import 'package:fluffychat/shudong/wumii_stickers.dart';
import 'package:fluffychat/shudong/wumii_usage_tile.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/show_scaffold_dialog.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_modal_action_popup.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_text_input_dialog.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/share_scaffold_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the Keep page (creating Keep the first time).
Future<void> openWumiiKeep(BuildContext context) async {
  final client = Matrix.of(context).client;
  final navigator = Navigator.of(context);
  final result = await showFutureLoadingDialog(
    context: context,
    future: () => WumiiKeep.room(client),
  );
  final room = result.result;
  if (room == null) return;
  await navigator.push(
    MaterialPageRoute(builder: (_) => WumiiKeepPage(keep: room)),
  );
}

enum _Category { all, photo, link, file, text }

enum _ItemAction { edit, pin, collection, forward, share, delete }

/// LINE-Keep-like page: categories, collections, search, pinned items,
/// notes that can be written and edited. Backed by the private Keep room.
class WumiiKeepPage extends StatefulWidget {
  final Room keep;

  const WumiiKeepPage({required this.keep, super.key});

  @override
  State<WumiiKeepPage> createState() => _WumiiKeepPageState();
}

class _WumiiKeepPageState extends State<WumiiKeepPage> {
  Timeline? _timeline;
  Object? _error;
  _Category _category = _Category.all;
  String? _collectionId;
  bool _searching = false;
  final TextEditingController _search = TextEditingController();
  Future<WumiiPlan?>? _plan;

  Room get keep => widget.keep;

  @override
  void initState() {
    super.initState();
    _load();
    _plan = WumiiPlan.fetch(keep.client);
  }

  Future<void> _load() async {
    try {
      final t = await WumiiKeep.timeline(keep, onUpdate: _changed);
      if (!mounted) {
        t.cancelSubscriptions();
        return;
      }
      setState(() => _timeline = t);
    } catch (e, s) {
      Logs().w('Could not load Keep', e, s);
      if (mounted) setState(() => _error = e);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _refreshPlan() => setState(() => _plan = WumiiPlan.fetch(keep.client));

  @override
  void dispose() {
    _timeline?.cancelSubscriptions();
    _search.dispose();
    super.dispose();
  }

  List<Event> _visibleItems(WumiiKeepMeta meta) {
    final timeline = _timeline;
    if (timeline == null) return [];
    var items = WumiiKeep.items(timeline);
    if (_category != _Category.all) {
      final kind = switch (_category) {
        _Category.photo => WumiiKeepKind.photo,
        _Category.link => WumiiKeepKind.link,
        _Category.file => WumiiKeepKind.file,
        _Category.text => WumiiKeepKind.text,
        _Category.all => WumiiKeepKind.other,
      };
      items = items.where((e) => e.keepKind == kind).toList();
    }
    final collectionId = _collectionId;
    if (collectionId != null) {
      final c = meta.collections.where((c) => c.id == collectionId);
      final ids = c.isEmpty ? <String>{} : c.first.items.toSet();
      items = items.where((e) => ids.contains(e.eventId)).toList();
    }
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      items = items
          .where(
            (e) =>
                e.body.toLowerCase().contains(q) ||
                (e.keepFrom?.toLowerCase().contains(q) ?? false),
          )
          .toList();
    }
    final pinned = meta.pinned;
    items.sort((a, b) {
      final pa = pinned.indexOf(a.eventId);
      final pb = pinned.indexOf(b.eventId);
      if (pa >= 0 || pb >= 0) {
        if (pa < 0) return 1;
        if (pb < 0) return -1;
        return pa.compareTo(pb);
      }
      return b.originServerTs.compareTo(a.originServerTs);
    });
    return items;
  }

  // ---------- actions ----------

  Future<void> _newNote() async {
    final collectionId = _collectionId;
    final eventId = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => WumiiKeepNoteEditor(keep: keep)),
    );
    if (eventId != null && collectionId != null) {
      final meta = WumiiKeepMeta.of(keep);
      for (final c in meta.collections) {
        if (c.id == collectionId && !c.items.contains(eventId)) {
          c.items.add(eventId);
        }
      }
      await meta.save(keep);
      _changed();
    }
  }

  Future<void> _open(Event event) async {
    switch (event.keepKind) {
      case WumiiKeepKind.text:
      case WumiiKeepKind.link:
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WumiiKeepNoteEditor(keep: keep, event: event),
          ),
        );
      case WumiiKeepKind.photo:
        if (event.messageType == MessageTypes.Image &&
            WumiiKeep.fileOf(event) != null) {
          final result = await showFutureLoadingDialog(
            context: context,
            future: () => WumiiKeep.download(keep.client, event),
          );
          final bytes = result.result;
          if (bytes == null || !mounted) return;
          await _showImage(bytes, event);
        } else {
          await _save(event);
        }
      case WumiiKeepKind.file:
      case WumiiKeepKind.other:
        await _save(event);
    }
  }

  Future<void> _showImage(Uint8List bytes, Event event) => showDialog(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: Image.memory(bytes)),
            ),
          ),
          SafeArea(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(
                    Icons.download_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () => _save(event),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Future<MatrixFile?> _fileOf(Event event) async {
    final result = await showFutureLoadingDialog(
      context: context,
      future: () async {
        final f = await WumiiKeep.forwardable(keep.client, event);
        if (f is MatrixFile) return f;
        if (event.hasAttachment) {
          return await event.downloadAndDecryptAttachment();
        }
        return null;
      },
    );
    return result.result;
  }

  Future<void> _save(Event event) async {
    final file = await _fileOf(event);
    if (file == null || !mounted) return;
    await file.save(context);
  }

  Future<void> _menu(Event event, WumiiKeepMeta meta) async {
    final s = ShudongStrings.of(context);
    final kind = event.keepKind;
    final pinned = meta.pinned.contains(event.eventId);
    final action = await showModalActionPopup<_ItemAction>(
      context: context,
      title:
          event.keepKind == WumiiKeepKind.photo ||
              event.keepKind == WumiiKeepKind.file
          ? event.body
          : null,
      cancelLabel: s.keepCancel,
      actions: [
        if (kind == WumiiKeepKind.text || kind == WumiiKeepKind.link)
          AdaptiveModalAction(
            value: _ItemAction.edit,
            label: s.keepEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
        AdaptiveModalAction(
          value: _ItemAction.pin,
          label: pinned ? s.keepUnpin : s.keepPin,
          icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
        ),
        AdaptiveModalAction(
          value: _ItemAction.collection,
          label: s.keepAddToCollection,
          icon: const Icon(Icons.folder_outlined),
        ),
        AdaptiveModalAction(
          value: _ItemAction.forward,
          label: s.keepForward,
          icon: const Icon(Icons.forward_outlined),
        ),
        if (PlatformInfos.isMobile)
          AdaptiveModalAction(
            value: _ItemAction.share,
            label: s.keepShare,
            icon: const Icon(Icons.share_outlined),
          ),
        AdaptiveModalAction(
          value: _ItemAction.delete,
          label: s.keepDelete,
          icon: const Icon(Icons.delete_outlined),
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _ItemAction.edit:
        await _open(event);
      case _ItemAction.pin:
        final meta = WumiiKeepMeta.of(keep);
        if (meta.pinned.contains(event.eventId)) {
          meta.pinned.remove(event.eventId);
        } else {
          meta.pinned.insert(0, event.eventId);
        }
        await meta.save(keep);
        _changed();
      case _ItemAction.collection:
        await _addToCollection(event);
      case _ItemAction.forward:
        await _forward(event);
      case _ItemAction.share:
        await _share(event);
      case _ItemAction.delete:
        await _delete(event);
    }
  }

  Future<void> _forward(Event event) async {
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => WumiiKeep.forwardable(keep.client, event),
    );
    final item = result.result;
    if (item == null || !mounted) return;
    await showScaffoldDialog(
      context: context,
      builder: (context) => ShareScaffoldDialog(
        items: [
          if (item is MatrixFile)
            FileShareItem(
              XFile.fromData(
                item.bytes,
                name: item.name,
                mimeType: item.mimeType,
              ),
            )
          else
            ContentShareItem(item as Map<String, Object?>),
        ],
      ),
    );
  }

  Future<void> _share(Event event) async {
    final box = context.findRenderObject() as RenderBox?;
    if (WumiiKeep.fileOf(event) == null && !event.hasAttachment) {
      await SharePlus.instance.share(ShareParams(text: event.body));
      return;
    }
    final file = await _fileOf(event);
    if (file == null) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(file.bytes, name: file.name, mimeType: file.mimeType),
        ],
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _delete(Event event) async {
    final s = ShudongStrings.of(context);
    final ok = await showOkCancelAlertDialog(
      context: context,
      title: s.keepDeleteTitle,
      message: s.keepDeleteMessage,
      okLabel: s.keepDelete,
      cancelLabel: s.keepCancel,
      isDestructive: true,
    );
    if (ok != OkCancelResult.ok || !mounted) return;
    await showFutureLoadingDialog(
      context: context,
      future: () => WumiiKeep.deleteItem(keep, event),
    );
    _refreshPlan();
  }

  Future<void> _addToCollection(Event event) async {
    final s = ShudongStrings.of(context);
    final meta = WumiiKeepMeta.of(keep);
    final choice = await showModalActionPopup<String>(
      context: context,
      title: s.keepAddToCollection,
      cancelLabel: s.keepCancel,
      actions: [
        for (final c in meta.collections)
          AdaptiveModalAction(
            value: c.id,
            label: c.items.contains(event.eventId) ? '✓ ${c.name}' : c.name,
            icon: const Icon(Icons.folder_outlined),
          ),
        AdaptiveModalAction(
          value: '',
          label: s.keepNewCollection,
          icon: const Icon(Icons.create_new_folder_outlined),
        ),
      ],
    );
    if (choice == null || !mounted) return;
    var id = choice;
    if (id.isEmpty) {
      final created = await _createCollection();
      if (created == null) return;
      id = created;
    }
    final fresh = WumiiKeepMeta.of(keep);
    for (final c in fresh.collections) {
      if (c.id != id) continue;
      if (c.items.contains(event.eventId)) {
        c.items.remove(event.eventId);
      } else {
        c.items.add(event.eventId);
      }
    }
    await fresh.save(keep);
    _changed();
  }

  /// Returns the new collection's id.
  Future<String?> _createCollection() async {
    final s = ShudongStrings.of(context);
    final name = await showTextInputDialog(
      context: context,
      title: s.keepNewCollection,
      hintText: s.keepCollectionName,
      okLabel: s.keepOk,
      cancelLabel: s.keepCancel,
      maxLength: 30,
    );
    if (name == null || name.trim().isEmpty) return null;
    final meta = WumiiKeepMeta.of(keep);
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    meta.collections.add(
      WumiiKeepCollection(id: id, name: name.trim(), items: []),
    );
    await meta.save(keep);
    _changed();
    return id;
  }

  Future<void> _collectionMenu(WumiiKeepCollection c) async {
    final s = ShudongStrings.of(context);
    final action = await showModalActionPopup<String>(
      context: context,
      title: c.name,
      cancelLabel: s.keepCancel,
      actions: [
        AdaptiveModalAction(
          value: 'rename',
          label: s.keepRename,
          icon: const Icon(Icons.edit_outlined),
        ),
        AdaptiveModalAction(
          value: 'delete',
          label: s.keepDeleteCollection,
          icon: const Icon(Icons.delete_outlined),
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    final meta = WumiiKeepMeta.of(keep);
    if (action == 'rename') {
      final name = await showTextInputDialog(
        context: context,
        title: s.keepRename,
        initialText: c.name,
        okLabel: s.keepOk,
        cancelLabel: s.keepCancel,
        maxLength: 30,
      );
      if (name == null || name.trim().isEmpty) return;
      for (final x in meta.collections) {
        if (x.id == c.id) x.name = name.trim();
      }
    } else {
      final ok = await showOkCancelAlertDialog(
        context: context,
        title: s.keepDeleteCollection,
        message: s.keepDeleteCollectionMessage,
        okLabel: s.keepDelete,
        cancelLabel: s.keepCancel,
        isDestructive: true,
      );
      if (ok != OkCancelResult.ok) return;
      meta.collections.removeWhere((x) => x.id == c.id);
      if (_collectionId == c.id) _collectionId = null;
    }
    await meta.save(keep);
    _changed();
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final theme = Theme.of(context);
    final meta = WumiiKeepMeta.of(keep);
    final items = _visibleItems(meta);
    final categories = {
      _Category.all: s.keepAll,
      _Category.photo: s.keepPhotos,
      _Category.link: s.keepLinks,
      _Category.file: s.keepFiles,
      _Category.text: s.keepTexts,
    };
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _search,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: s.keepSearch,
                  border: InputBorder.none,
                ),
                onChanged: (_) => _changed(),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Keep'),
                  FutureBuilder<WumiiPlan?>(
                    future: _plan,
                    builder: (context, snap) {
                      final plan = snap.data;
                      if (plan == null) return const SizedBox.shrink();
                      return Text(
                        s.keepCapacity(
                          WumiiUsage.formatBytes(plan.keepUsed),
                          WumiiUsage.formatBytes(plan.keepLimit),
                        ),
                        style: theme.textTheme.bodySmall,
                      );
                    },
                  ),
                ],
              ),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            tooltip: s.keepSearch,
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _search.clear();
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newNote,
        icon: const Icon(Icons.edit_note),
        label: Text(s.keepNewNote),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final entry in categories.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _category == entry.key,
                      onSelected: (_) => setState(() => _category = entry.key),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in meta.collections)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onLongPress: () => _collectionMenu(c),
                      child: FilterChip(
                        avatar: const Icon(Icons.folder_outlined, size: 18),
                        label: Text('${c.name} ${c.items.length}'),
                        selected: _collectionId == c.id,
                        onSelected: (on) =>
                            setState(() => _collectionId = on ? c.id : null),
                      ),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(
                    Icons.create_new_folder_outlined,
                    size: 18,
                  ),
                  label: Text(s.keepNewCollection),
                  onPressed: _createCollection,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _timeline == null
                ? Center(
                    child: _error != null
                        ? Text(s.keepOpenFailed)
                        : const CircularProgressIndicator.adaptive(),
                  )
                : items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        s.keepEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: theme.colorScheme.outline),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final event = items[i];
                      return _KeepItemTile(
                        event: event,
                        pinned: meta.pinned.contains(event.eventId),
                        onTap: () => _open(event),
                        onMore: () => _menu(event, meta),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _KeepItemTile extends StatelessWidget {
  final Event event;
  final bool pinned;
  final VoidCallback onTap;
  final VoidCallback onMore;

  const _KeepItemTile({
    required this.event,
    required this.pinned,
    required this.onTap,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ShudongStrings.of(context);
    final time = event.keepTime;
    final date =
        '${time.year}/${time.month}/${time.day} '
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
    final from = event.keepFrom;
    final kind = event.keepKind;
    final sticker = WumiiStickers.of(event);
    String? named;
    for (final key in ['filename', 'body']) {
      final v = event.content[key];
      // Items saved by 1.0.45 from an image without a name carry the SDK's
      // "Unknown message format" placeholder as their name.
      if (v is String &&
          v.trim().isNotEmpty &&
          !v.startsWith('Unknown message format of type')) {
        named = v.trim();
        break;
      }
    }
    final title = sticker != null
        ? s.keepSticker
        : named ??
              switch (kind) {
                WumiiKeepKind.photo => s.keepPhotos,
                WumiiKeepKind.file => s.keepFiles,
                _ => '…',
              };
    return ListTile(
      onTap: onTap,
      onLongPress: onMore,
      leading: SizedBox(
        width: 56,
        height: 56,
        child: sticker != null
            ? WumiiStickerView(sticker, size: 56, thumb: true)
            : kind == WumiiKeepKind.photo &&
                  event.messageType == MessageTypes.Image &&
                  WumiiKeep.fileOf(event) != null
            ? _KeepThumb(event)
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(switch (kind) {
                  WumiiKeepKind.photo => Icons.movie_outlined,
                  WumiiKeepKind.link => Icons.link,
                  WumiiKeepKind.file => Icons.insert_drive_file_outlined,
                  WumiiKeepKind.text => Icons.notes,
                  WumiiKeepKind.other => Icons.bookmark_outline,
                }, color: theme.colorScheme.onSecondaryContainer),
              ),
      ),
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        from == null ? date : '$date · $from',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pinned)
            Icon(Icons.push_pin, size: 18, color: theme.colorScheme.primary),
          IconButton(icon: const Icon(Icons.more_vert), onPressed: onMore),
        ],
      ),
    );
  }
}

class _KeepThumb extends StatefulWidget {
  final Event event;
  const _KeepThumb(this.event);

  @override
  State<_KeepThumb> createState() => _KeepThumbState();
}

class _KeepThumbState extends State<_KeepThumb> {
  late final Future<Uint8List> _bytes = WumiiKeep.download(
    widget.event.room.client,
    widget.event,
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null) {
          return ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: snap.hasError
                ? const Icon(Icons.broken_image_outlined)
                : const SizedBox.shrink(),
          );
        }
        return Image.memory(bytes, fit: BoxFit.cover, cacheWidth: 168);
      },
    ),
  );
}

/// Write a new note, or edit a text item, in Keep.
class WumiiKeepNoteEditor extends StatefulWidget {
  final Room keep;
  final Event? event;

  const WumiiKeepNoteEditor({required this.keep, this.event, super.key});

  @override
  State<WumiiKeepNoteEditor> createState() => _WumiiKeepNoteEditorState();
}

class _WumiiKeepNoteEditorState extends State<WumiiKeepNoteEditor> {
  late final TextEditingController _text = TextEditingController(
    text: widget.event?.body ?? '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final original = widget.event;
    if (text.isEmpty || (original != null && text == original.body.trim())) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final failed = ShudongStrings.of(context).keepSaveFailed;
    try {
      final eventId = await widget.keep.sendTextEvent(
        text,
        editEventId: original?.eventId,
        parseMarkdown: false,
        parseCommands: false,
        addMentions: false,
      );
      navigator.pop(original?.eventId ?? eventId);
    } catch (e, s) {
      Logs().w('Could not save Keep note', e, s);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ShudongStrings.of(context);
    final from = widget.event?.keepFrom;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event == null ? s.keepNewNote : s.keepEdit),
        actions: [
          _saving
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                  ),
                )
              : TextButton(onPressed: _save, child: Text(s.keepSave)),
        ],
      ),
      body: Column(
        children: [
          if (from != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  s.keepFromLabel(from),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _text,
                autofocus: widget.event == null,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: s.keepNoteHint,
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

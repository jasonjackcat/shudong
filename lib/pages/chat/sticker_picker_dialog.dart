// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/shudong/wumii_sticker_view.dart';
import 'package:fluffychat/shudong/wumii_stickers.dart';
import 'package:fluffychat/widgets/mxc_image.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

import '../../widgets/avatar.dart';

class StickerPickerDialog extends StatefulWidget {
  final Room room;
  final ImagePackUsage usage;
  final void Function(ImagePackImageContent) onSelected;

  /// Wumii: called when a built-in sticker is tapped. Built-in stickers are
  /// only shown when this is set.
  final void Function(WumiiSticker)? onWumiiSticker;

  const StickerPickerDialog({
    required this.onSelected,
    this.onWumiiSticker,
    required this.room,
    this.usage = ImagePackUsage.sticker,
    super.key,
  });

  @override
  StickerPickerDialogState createState() => StickerPickerDialogState();
}

class StickerPickerDialogState extends State<StickerPickerDialog> {
  String? searchFilter;

  /// Wumii: built-in sticker packs (downloaded from wumii.app).
  List<WumiiStickerPack> _wumiiPacks = const [];

  @override
  void initState() {
    super.initState();
    if (widget.onWumiiSticker == null) return;
    WumiiStickers.packs().then((packs) {
      if (mounted) setState(() => _wumiiPacks = packs);
      WumiiStickers.preload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final stickerPacks = widget.room.getImagePacks(widget.usage);
    final packSlugs = stickerPacks.keys.toList();
    // Wumii: built-in animated stickers, shown first.
    final filter = searchFilter ?? '';
    final builtin = widget.onWumiiSticker == null
        ? const <WumiiSticker>[]
        : [
            for (final pack in _wumiiPacks)
              ...pack.stickers.where((s) => s.body.contains(filter)),
          ];

    return Material(
      color: theme.colorScheme.onInverseSurface,
      child: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverAppBar(
              floating: true,
              primary: false,
              toolbarHeight: 72,
              scrolledUnderElevation: 0,
              backgroundColor: Colors.transparent,
              automaticallyImplyLeading: false,
              title: TextField(
                autofocus: false,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: theme.colorScheme.secondaryContainer,
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  contentPadding: EdgeInsets.zero,
                  hintText: L10n.of(context).search,
                  hintStyle: TextStyle(
                    color: theme.colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.normal,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  prefixIcon: const Icon(Icons.search_outlined),
                ),
                onChanged: (s) => setState(() => searchFilter = s),
              ),
            ),
            if (builtin.isNotEmpty)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    const ListTile(title: Text('Wumii')),
                    GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      itemCount: builtin.length,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 96,
                            mainAxisSpacing: 8.0,
                            crossAxisSpacing: 8.0,
                          ),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemBuilder: (context, i) {
                        final sticker = builtin[i];
                        return Tooltip(
                          message: sticker.body,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              AppConfig.borderRadius,
                            ),
                            onTap: () => widget.onWumiiSticker!(sticker),
                            child: WumiiStickerView(sticker, thumb: true),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            if (packSlugs.isEmpty && builtin.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      Text(L10n.of(context).noEmotesFound),
                      const SizedBox(height: 12),
                      // Wumii: open the sticker settings instead of a
                      // tutorial link on GitHub.
                      OutlinedButton.icon(
                        onPressed: () {
                          final router = GoRouter.of(context);
                          // The picker is inline in the chat or inside a
                          // bottom sheet: close only sheets and dialogs.
                          Navigator.of(
                            context,
                            rootNavigator: true,
                          ).popUntil((route) => route is! PopupRoute);
                          router.go('/rooms/settings/chat/emotes');
                        },
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(L10n.of(context).createSticker),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: packSlugs.length,
                itemBuilder: (BuildContext context, int packIndex) {
                  final pack = stickerPacks[packSlugs[packIndex]]!;
                  final filteredImagePackImageEntried = pack.images.entries
                      .toList();
                  if (searchFilter?.isNotEmpty ?? false) {
                    filteredImagePackImageEntried.removeWhere(
                      (e) =>
                          !(e.key.toLowerCase().contains(
                                searchFilter!.toLowerCase(),
                              ) ||
                              (e.value.body?.toLowerCase().contains(
                                    searchFilter!.toLowerCase(),
                                  ) ??
                                  false)),
                    );
                  }
                  final imageKeys = filteredImagePackImageEntried
                      .map((e) => e.key)
                      .toList();
                  if (imageKeys.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final packName =
                      pack.pack.displayName ?? packSlugs[packIndex];
                  return Column(
                    children: <Widget>[
                      if (packIndex != 0) const SizedBox(height: 20),
                      if (packName != 'user')
                        ListTile(
                          leading: Avatar(
                            mxContent: pack.pack.avatarUrl,
                            name: packName,
                            client: widget.room.client,
                          ),
                          title: Text(packName),
                        ),
                      const SizedBox(height: 6),
                      GridView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: imageKeys.length,
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 84,
                              mainAxisSpacing: 8.0,
                              crossAxisSpacing: 8.0,
                            ),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemBuilder: (BuildContext context, int imageIndex) {
                          final image = pack.images[imageKeys[imageIndex]]!;
                          return Tooltip(
                            message: image.body ?? imageKeys[imageIndex],
                            child: InkWell(
                              radius: AppConfig.borderRadius,
                              key: ValueKey(image.url.toString()),
                              onTap: () {
                                // copy the image
                                final imageCopy =
                                    ImagePackImageContent.fromJson(
                                      image.toJson().copy(),
                                    );
                                // set the body, if it doesn't exist, to the key
                                imageCopy.body ??= imageKeys[imageIndex];
                                widget.onSelected(imageCopy);
                              },
                              child: AbsorbPointer(
                                absorbing: true,
                                child: MxcImage(
                                  uri: image.url,
                                  fit: BoxFit.contain,
                                  width: 128,
                                  height: 128,
                                  animated: true,
                                  isThumbnail: false,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../care.dart';
import '../limits.dart';
import 'character_page.dart';
import 'common.dart';

class CharactersPage extends StatelessWidget {
  const CharactersPage({super.key});

  Future<void> _create(BuildContext context) async {
    final store = AppScope.of(context);
    if (!store.canAddCharacter) {
      showNotice(context, '캐릭터는 $charactersMaxCount명까지 만들 수 있어요.');
      return;
    }
    final v = await showNewCharacterDialog(context);
    if (v == null) return;
    final c = await store.createCharacter(name: v.$1, emoji: v.$2);
    if (store.characters.length == 1) await store.setMain(c.id);
    if (!c.notify.enabled && context.mounted) showNotice(context, notifyFullOnCreate);
    if (context.mounted) _open(context, c.id);
  }

  void _open(BuildContext context, String id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CharacterEditPage(characterId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final mainId = store.mainCharacter?.id;
    final active = store.characters.where((c) => c.notify.enabled).length;
    return Scaffold(
      backgroundColor: paper,
      floatingActionButton: AddButton(heroTag: 'add-character', tooltip: '새 캐릭터', onPressed: () => _create(context)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            PageHeader(eyebrow: '알림 $active/$notifyMaxCount · ★ 대표', title: '캐릭터'),
            if (store.characters.isEmpty) const Text('캐릭터를 만들어 방에 데려오면 알림을 보내 줘요.', style: captionStyle),
            if (store.characters.isNotEmpty) const Hairline(),
            for (final c in store.characters)
              Padding(
                padding: EdgeInsets.zero,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _open(context, c.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
                      ),
                      child: Row(
                        children: [
                          CharacterAvatar(character: c, size: 48),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(c.name, overflow: TextOverflow.ellipsis, style: titleStyle),
                                    ),
                                    if (c.id == mainId) ...[
                                      const SizedBox(width: 6),
                                      const Text('★', style: TextStyle(fontSize: 12, color: ink)),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${store.isAsleep(c) ? '자는 중' : careAt(c, DateTime.now()).word}  ·  '
                                  '${_roomsText(store.roomsOf(c.id).map((r) => r.title).toList())}  ·  '
                                  '${c.notify.enabled ? '하루 ${c.notify.fixedTimes.length + c.notify.randomPerDay}번' : '알림 꺼짐'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: captionStyle,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: c.notify.enabled,
                            onChanged: (v) async {
                              if (v && !store.canEnableNotify) {
                                showNotice(context, notifyFullText);
                                return;
                              }
                              c.notify.enabled = v;
                              if (v) await AppScope.notifierOf(context)?.requestPermission();
                              await store.save();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _roomsText(List<String> rooms) => rooms.isEmpty ? '모든 방' : rooms.join(', ');
}

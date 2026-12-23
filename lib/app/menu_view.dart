/// Меню паузы: персонаж, магия, меч, предметы, журнал, языки, расы, отношения, сейвы, разработчик.
library;

import 'package:flutter/material.dart';

import '../content/finds.dart';
import '../content/world.dart' show mapDefs;
import '../content/cast.dart';
import '../content/achievements.dart';
import '../content/chapters.dart';
import '../content/codex.dart';
import '../content/goals.dart';
import '../content/classes.dart';
import '../content/help.dart';
import '../content/legends.dart';
import '../content/collections.dart';
import '../content/personal_quests.dart';
import '../content/pets.dart';
import '../content/story.dart';
import '../core/character.dart';
import '../core/dialogue.dart' show isQuestReady;
import '../core/enemies.dart';
import '../core/items.dart';
import '../core/looks.dart';
import '../core/languages.dart';
import '../core/magic.dart';
import '../core/perks.dart';
import '../core/progression.dart';
import '../core/quests.dart';
import '../core/races.dart';
import '../core/ranks.dart';
import '../core/signatures.dart';
import '../core/sword.dart';
import '../services/game_controller.dart';
import 'bestiary_view.dart';
import 'dev_panel.dart';
import 'formation_view.dart';
import 'gallery_view.dart';
import 'gear_compare.dart';
import 'hero_doll.dart';
import 'hint_art.dart';
import 'perk_tree.dart';
import 'plan_view.dart';
import 'pet_yard.dart';
import 'save_slots.dart';
import 'settings_dialog.dart';
import 'skill_icons.dart';
import 'theme.dart';
import 'world_map_view.dart';

class MenuView extends StatefulWidget {
  const MenuView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends State<MenuView> {
  String _member = 'hero';
  bool _saving = true;
  String _bag = 'all';

  GameController get ctrl => widget.ctrl;

  /// Вкладки по разделам: пустой id — заголовок раздела.
  /// Вкладки: ключ, название, пиксельный значок (спрайт атласа). Пустой ключ — заголовок раздела.
  static const _tabs = [
    ('', 'Отряд', ''),
    ('hero', 'Персонаж', 'face:hero'),
    ('team', 'Состав', 'icon:helmet'),
    ('items', 'Предметы', 'icon:bag'),
    ('magic', 'Магия', 'icon:sp_fire2'),
    ('sword', 'Меч', 'icon:guard'),
    ('perks', 'Таланты', 'icon:sp_luck'),
    ('pet', 'Питомец', 'face:dog'),
    ('', 'Путь', ''),
    ('quests', 'Журнал', 'icon:book'),
    ('map', 'Карта', 'icon:i_map_scrap'),
    ('rel', 'Отношения', 'icon:sp_heal'),
    ('story', 'История', 'icon:scroll'),
    ('', 'Мир', ''),
    ('codex', 'Кто есть кто', 'icon:i_book_races'),
    ('beasts', 'Бестиарий', 'icon:sp_death'),
    ('races', 'Расы', 'icon:sp_vision'),
    ('langs', 'Языки', 'icon:letter'),
    ('', 'Успехи', ''),
    ('ach', 'Достижения', 'icon:cup'),
    ('col', 'Коллекции', 'icon:gem_purple'),
    ('gallery', 'Галерея', 'icon:i_figure_fine'),
    ('', 'Игра', ''),
    ('save', 'Сохранение', 'icon:hourglass'),
    ('dev', 'Разработчик', 'icon:hammer'),
  ];

  /// Золотая точка на вкладке: есть что потратить или надеть.
  bool _dot(String id) {
    final party = ctrl.state.partySheets;
    return switch (id) {
      'hero' => party.any((c) => c.statPoints > 0),
      'perks' => party.any((c) => c.perkPoints > 0),
      'items' => ctrl.hasBetterGear,
      _ => false,
    };
  }

  CharacterSheet get _sheet => ctrl.state.characters[_member] ?? ctrl.state.hero;

  @override
  Widget build(BuildContext context) {
    final tab = ctrl.menuTab;
    return Material(
      color: const Color(0xFF0A0E1A),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 150,
              child: ListView(
                padding: const EdgeInsets.all(6),
                children: [
                  for (final t in _tabs)
                    if (t.$1.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 5, 0, 3),
                        child: Text(t.$2.toUpperCase(),
                            style: const TextStyle(fontSize: 10.5, color: Pal.dim, letterSpacing: 1.2, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                      )
                    else if (t.$1 != 'dev' || ctrl.settings.devMenu)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Material(
                          color: tab == t.$1 ? const Color(0xFF2A3458) : Pal.panel2,
                          borderRadius: BorderRadius.circular(6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () {
                              if (tab != t.$1) ctrl.sound.sfx('page', volume: 0.5);
                              setState(() => ctrl.menuTab = t.$1);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 22,
                                    child: OverflowBox(
                                      maxWidth: t.$3.startsWith('mob') ? 38 : 24,
                                      maxHeight: t.$3.startsWith('mob') ? 38 : 24,
                                      child: SpriteView(sheets: widget.sheets, sprite: t.$3, size: t.$3.startsWith('mob') ? 38 : 24),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(t.$2, maxLines: 1, style: TextStyle(fontSize: 13.5, color: tab == t.$1 ? const Color(0xFFFFE6B0) : Pal.text)),
                                    ),
                                  ),
                                  if (_dot(t.$1))
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(color: Pal.gold, shape: BoxShape.circle),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 6),
                  GoldButton('Настройки', dense: true, icon: Icons.settings, onTap: () => showSettingsDialog(context, ctrl)),
                  const SizedBox(height: 4),
                  if (ctrl.canNewGamePlus) ...[
                    GoldButton('Новая игра+', dense: true, icon: Icons.replay, onTap: () => _confirmNewGamePlus(context, ctrl)),
                    const SizedBox(height: 4),
                  ],
                  GoldButton('В главное меню', dense: true, icon: Icons.home, onTap: () => ctrl.toTitle()),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 6, 0),
                    child: Row(
                      children: [
                        Text(
                          '${ctrl.state.heroName} · ${ctrl.state.ageText} · глава ${ctrl.state.chapter}'
                          '${ctrl.ngPlus > 0 ? ' · круг+${ctrl.ngPlus}' : ''} · ${ctrl.state.moneyText}',
                          style: const TextStyle(color: Pal.dim, fontSize: 13),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const ValueKey('gear'),
                          onPressed: () => showSettingsDialog(context, ctrl),
                          icon: const Icon(Icons.settings, color: Pal.goldDim, size: 21),
                        ),
                        IconButton(onPressed: ctrl.closeMenu, icon: const Icon(Icons.close, color: Pal.gold)),
                      ],
                    ),
                  ),
                  if (const {'hero', 'magic', 'sword', 'perks'}.contains(tab)) _memberPicker(),
                  Expanded(
                    child: tab == 'map'
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 8, 6),
                            child: ctrl.mapHere && ctrl.hasPlan
                                ? PlanView(ctrl: ctrl, sheets: widget.sheets, toggle: _mapToggle())
                                : Stack(children: [
                                    Positioned.fill(child: WorldMapView(ctrl: ctrl, sheets: widget.sheets)),
                                    if (ctrl.hasPlan) Positioned(left: 8, top: 8, child: _mapToggle()),
                                  ]),
                          )
                        : tab == 'beasts'
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(8, 2, 10, 6),
                                child: BestiaryView(ctrl: ctrl, sheets: widget.sheets),
                              )
                        : SingleChildScrollView(
                            key: PageStorageKey('tab_$tab'),
                            padding: const EdgeInsets.fromLTRB(8, 4, 12, 16),
                            child: _content(tab),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _memberPicker() {
    final ids = ctrl.state.characters.keys.where((id) => ctrl.state.party.contains(id) || id == 'hero').toList();
    if (ids.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final id in ids)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(ctrl.state.characters[id]!.name +
                    (switch (ctrl.menuTab) {
                      'hero' => ctrl.state.characters[id]!.statPoints > 0,
                      'perks' => ctrl.state.characters[id]!.perkPoints > 0,
                      _ => false,
                    }
                        ? ' •'
                        : '')),
                selected: _member == id,
                onSelected: (_) => setState(() => _member = id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _content(String tab) => switch (tab) {
        'hero' => _heroTab(),
        'team' => _teamTab(),
        'magic' => _magicTab(),
        'sword' => _swordTab(),
        'items' => _itemsTab(),
        'perks' => _perksTab(),
        'quests' => _questsTab(),
        'story' => _storyTab(),
        'codex' => _codexTab(),
        'ach' => _achTab(),
        'col' => _colTab(),
        'gallery' => GalleryGrid(ctrl: ctrl, sheets: widget.sheets),
        'pet' => _petTab(),
        'langs' => _langsTab(),
        'races' => _racesTab(),
        'rel' => _relTab(),
        'save' => _saveTab(),
        'dev' => DevPanel(ctrl: ctrl),
        _ => const SizedBox.shrink(),
      };

  /// Состав: кто в бою (до четырёх), кто в резерве.
  Widget _teamTab() {
    final s = ctrl.state;
    Widget row(String id, bool active) {
      final c = s.characters[id];
      if (c == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: panelBox(color: const Color(0xFF161C2E), radius: 6),
        child: Row(children: [
          SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(c.sprite), size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c.name} · ур. ${c.level}  ❤ ${c.hp}/${c.maxHp}', style: const TextStyle(fontSize: 14)),
              Text(
                [
                  ctrl.isBack(id) ? 'задний ряд' : 'передний ряд',
                  if (id != 'hero') 'дружба: ${_bondTitle(id, GameController.bondLevel(s.aff(id)))}',
                  if (id == 'hero' && s.characters.containsKey('rudeus')) 'с братом: ${_bondTitle('rudeus', GameController.bondLevel(s.aff('rudeus')))}',
                  if (signatures[id] != null) 'умение: ${signatures[id]!.name}',
                ].join(' · '),
                style: const TextStyle(fontSize: 11.5, color: Pal.dim),
              ),
            ]),
          ),
          if (active)
            GoldButton(ctrl.isBack(id) ? 'Вперёд' : 'В тыл', dense: true, icon: Icons.swap_horiz,
                onTap: () => setState(() => ctrl.setRow(id, !ctrl.isBack(id)))),
          if (id != 'hero') const SizedBox(width: 4),
          if (id != 'hero')
            GoldButton(active ? 'В резерв' : 'В бой', dense: true,
                icon: active ? Icons.south : Icons.north, onTap: () => setState(() => ctrl.swapMember(id))),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FormationView(ctrl: ctrl, sheets: widget.sheets, onChanged: () => setState(() {})),
      const SizedBox(height: 6),
      _section('В бою (${s.party.length} из 4)', [
        for (final id in s.party) row(id, true),
        if (ctrl.partyHurt > 0.02 || ctrl.hasBetterGear)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              if (ctrl.partyHurt > 0.02)
                GoldButton('Подлечить отряд', dense: true, icon: Icons.healing, onTap: () => setState(ctrl.quickHeal)),
              if (ctrl.hasBetterGear)
                GoldButton('Надеть лучшее', dense: true, icon: Icons.checkroom, onTap: () => setState(() => ctrl.equipBest())),
            ]),
          ),
        const Text(
            'Передний ряд принимает удары вблизи. Задний — недоступен для ближнего боя, пока впереди кто-то стоит, '
            'но сам бьёт вблизи на 40% слабее (магии и стрелкам — без разницы).',
            style: TextStyle(fontSize: 11.5, color: Pal.dim)),
      ]),
      _section('Резерв', [
        if (s.reserve.isEmpty)
          const Text('Пока никого. Когда в отряде больше четырёх спутников, лишние ждут здесь и получают опыт вместе со всеми.',
              style: TextStyle(color: Pal.dim, fontSize: 13)),
        for (final id in s.reserve) row(id, false),
      ]),
    ]);
  }

  Widget _section(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: panelBox(color: Pal.panel2, radius: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      );

  // ------------------------------------------------------------------ персонаж

  Widget _heroTab() {
    final c = _sheet;
    final need = CharacterSheet.xpForLevel(c.level);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        SizedBox(
          width: 300,
          child: _section('${c.name} · уровень ${c.level}', [
            HeroDoll(ctrl: ctrl, sheets: widget.sheets, sheet: c, onChanged: () => setState(() {}), onHair: c.id == 'hero' ? _pickHair : null),
            const SizedBox(height: 7),
            Row(children: [
              Expanded(child: Bar(value: c.hp, max: c.maxHp, color: Pal.hp, label: 'Здоровье')),
              const SizedBox(width: 8),
              Expanded(child: Bar(value: c.mp, max: c.maxMp, color: Pal.mp, label: 'Мана')),
            ]),
            const SizedBox(height: 4),
            Bar(value: c.xp, max: need, color: Pal.xp, label: 'Опыт'),
            const SizedBox(height: 7),
            Row(children: [
              for (final (icon, title, v) in [
                (Icons.gavel, 'атака', c.attack),
                (Icons.shield, 'защита', c.defense),
                (Icons.auto_fix_high, 'сила магии', c.magicPower),
                (Icons.blur_on, 'от магии', c.magicDefense),
              ])
                Expanded(
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(icon, size: 13, color: Pal.goldDim),
                      const SizedBox(width: 3),
                      Text('$v', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, fontFamily: pixelFont, height: 1.15)),
                    ]),
                    Text(title, maxLines: 1, style: const TextStyle(fontSize: 10.5, color: Pal.dim, height: 1.15)),
                  ]),
                ),
            ]),
            const SizedBox(height: 5),
            if (c.aura > 0)
              Text('Боевая аура: −${(c.aura * 100).round()}% урона', style: const TextStyle(fontSize: 12, color: Pal.good)),
            if (c.silentTalent) const Text('Чутьё к магии без слов', style: TextStyle(fontSize: 12, color: Pal.good)),
            if (c.heroClass != null)
              Text('Путь: ${classTitle(c.heroClass!, c.classTier2, c.classTier3)} — ${classDesc(c.heroClass!, c.classTier2, c.classTier3)}',
                  style: const TextStyle(fontSize: 12, color: Pal.gold)),
            if (c.id == 'hero' && c.heroClass == null)
              Text(c.level >= 10 ? 'Путь можно выбрать после ближайшего боя.' : 'На 10-м уровне откроется выбор пути.',
                  style: const TextStyle(fontSize: 12, color: Pal.dim)),
            for (final e in c.activeSets.entries)
              Text('Сет «${e.key.name}» (${e.value}/3): ${e.key.bonus2}${e.value >= 3 ? '; ${e.key.bonus3}' : ''}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF9AD8FF))),
            if (traitOf(c.weapon) != null)
              Text('Оружие: ${traitTitles[traitOf(c.weapon)]}', style: const TextStyle(fontSize: 12, color: Color(0xFFE8C870))),
          ]),
        ),
        SizedBox(
          width: 366,
          child: _section('Характеристики${c.statPoints > 0 ? ' (очков: ${c.statPoints})' : ''}', [
            for (final st in Stat.values)
              Row(
                children: [
                  SizedBox(
                    width: 116,
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(st.title, maxLines: 1)),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(width: 30, child: Text('${c.stat(st)}', style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont))),
                  Expanded(child: Text(st.hint, style: const TextStyle(fontSize: 11, color: Pal.dim))),
                  if (c.statPoints > 0)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_circle, color: Pal.gold, size: 20),
                      onPressed: () => setState(() => ctrl.allocate(c.id, st)),
                    ),
                ],
              ),
            if (c.statPoints > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.auto_fix_high, size: 16),
                  label: const Text('Распределить сам'),
                  onPressed: () => setState(() => ctrl.autoAllocate(c.id)),
                ),
              ),
          ]),
        ),
        SizedBox(
          width: 300,
          child: _section('Снаряжение', [
            for (final (slot, title) in gearSlots) _equipRow(title, slot, c),
            if (ctrl.hasBetterGear)
              GoldButton('Надеть лучшее всему отряду', dense: true, icon: Icons.checkroom, onTap: () => setState(() => ctrl.equipBest())),
          ]),
        ),
      ],
    );
  }

  Future<void> _pickHair() => showDialog<void>(
        context: context,
        builder: (d) => StatefulBuilder(
          builder: (d, set) => AlertDialog(
            backgroundColor: Pal.panel2,
            title: const Text('Цвет волос', style: TextStyle(fontFamily: pixelFont, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: 270,
              child: LookPicker(
                sheets: widget.sheets,
                value: heroLook,
                onPick: (v) {
                  ctrl.setLook(v);
                  set(() {});
                },
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Готово'))],
          ),
        ),
      );

  Widget _equipRow(String title, ItemKind slot, CharacterSheet c) {
    final def = itemById[c.wornIn(slot)];
    return InkWell(
      onTap: () async {
        await showGearPicker(context, ctrl, widget.sheets, c, slot, title);
        if (mounted) setState(() {});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          if (def != null)
            ItemIcon(sheets: widget.sheets, item: def, size: 34)
          else
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF10141F),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF3A4058), width: 1.5),
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(def == null ? '$title: пусто' : itemTitle(def.id),
                  style: TextStyle(fontSize: 13.5, color: def == null ? Pal.dim : Color(def.rarity.color))),
              if (def != null) Text(gearStats(def), style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
            ]),
          ),
          const Icon(Icons.swap_horiz, size: 18, color: Pal.gold),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------ магия

  /// Плитка приёма или заклинания: значок, название, цена и ранг, описание, прогресс.
  Widget _skillTile({required String icon, required String name, required String meta, required String desc, required bool on, String note = '', bool good = false}) =>
      Opacity(
        opacity: on ? 1 : 0.5,
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xFF161C2E),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: on ? const Color(0xFF4A5478) : const Color(0xFF262C42)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              IconView(sheets: widget.sheets, icon: icon, size: 48, dim: !on),
              if (!on) const Positioned.fill(child: Icon(Icons.lock, size: 20, color: Color(0xFFB8BCC8))),
            ]),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                Text(meta, style: const TextStyle(fontSize: 11, color: Pal.goldDim)),
                Text(desc, style: const TextStyle(fontSize: 12, height: 1.2)),
                if (note.isNotEmpty) Text(note, style: TextStyle(fontSize: 11, color: good ? Pal.good : const Color(0xFF8AB8E8))),
              ]),
            ),
          ]),
        ),
      );

  /// Плитки в две колонки (на узком экране — в одну).
  Widget _tiles(List<Widget> tiles) => LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 520 ? 2 : 1;
        final w = (box.maxWidth - 6 * (cols - 1)) / cols;
        return Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
      });

  /// Полоска до следующего ранга.
  Widget _rankBar(int xp, Color color) {
    final left = xpToNextRank(xp);
    if (left <= 0) return const SizedBox.shrink();
    final r = rawRankForXp(xp);
    final from = rankXp[r], to = rankXp[r + 1];
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
                value: ((xp - from) / (to - from)).clamp(0.0, 1.0), minHeight: 7, color: color, backgroundColor: const Color(0xFF0A0D18)),
          ),
        ),
        const SizedBox(width: 8),
        Text('до ранга «${rankName(r + 1)}» — $left', style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
      ]),
    );
  }

  static const _elementColors = {
    MagicElement.fire: Color(0xFFE8703A),
    MagicElement.water: Color(0xFF4A98E8),
    MagicElement.wind: Color(0xFF7AD0A8),
    MagicElement.earth: Color(0xFFC09050),
    MagicElement.heal: Color(0xFFE8788A),
  };

  Widget _magicTab() {
    final c = _sheet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.allSilent) const Text('Колдует всё без слов.', style: TextStyle(color: Pal.good)),
        for (final e in MagicElement.values)
          _section(
            '${e.icon} ${e.title}: ${c.knows(e) ? rankName(c.magicRank(e)) : 'не изучено'}',
            c.knows(e)
                ? [
                    _rankBar(c.magicXp[e]!, _elementColors[e] ?? Pal.gold),
                    if (rawRankForXp(c.magicXp[e]!) > c.magicRank(e))
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text('Готов к экзамену на Святой ранг — нужен наставник.', style: TextStyle(fontSize: 12, color: Pal.gold)),
                      ),
                    _tiles([
                      for (final s in spellsOf(e))
                        _skillTile(
                          icon: spellIcon(s.id),
                          name: s.name,
                          meta: '${rankName(s.rank)} · ${s.mp} маны',
                          desc: s.desc,
                          on: s.rank <= c.magicRank(e),
                          note: s.rank <= c.magicRank(e) ? silentProgress(c, s) : '',
                          good: c.canSilent(s),
                        ),
                    ]),
                  ]
                : [const Text('Учителя: Рокси (вода, огонь, ветер, земля), Зенит (исцеление).', style: TextStyle(fontSize: 12, color: Pal.dim))],
          ),
        const Text(
          'Без слов заклинание срабатывает сразу. Чтобы научиться, читай его вслух много раз; нужен ещё и Контроль маны. '
          'Пока тебе меньше 10 лет, каждое заклинание и тренировка маны перед сном растят максимум маны.',
          style: TextStyle(fontSize: 12, color: Pal.dim),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ меч

  Widget _swordTab() {
    final c = _sheet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in SwordSchool.values)
          _section(
            '${s.style}: ${c.swordXp.containsKey(s) ? rankName(c.swordRank(s)) : 'не изучено'}',
            [
              Text(s.desc, style: const TextStyle(fontSize: 12, color: Pal.dim)),
              const SizedBox(height: 6),
              if (c.swordXp.containsKey(s)) _rankBar(c.swordXp[s]!, const Color(0xFFD8B060)),
              _tiles([
                for (final t in techniques.where((t) => t.school == s && t.perk == null))
                  _skillTile(
                    icon: techIcon(t.id),
                    name: t.name,
                    meta: rankName(t.rank),
                    desc: t.desc,
                    on: c.swordXp.containsKey(s) && t.rank <= c.swordRank(s),
                  ),
              ]),
            ],
          ),
        if (techniques.any((t) => t.perk != null && c.hasPerk(t.perk!)))
          _section('Уроки Орстеда', [
            _tiles([
              for (final t in techniques.where((t) => t.perk != null && c.hasPerk(t.perk!)))
                _skillTile(icon: 'sp_weapon', name: t.name, meta: 'особый приём', desc: t.desc, on: true),
            ]),
          ]),
        if (ctrl.state.flag('armor_done') && (c.id == 'hero' || c.id == 'rudeus'))
          _section('Магический доспех', [
            Text(
              'В бою — кнопка «Доспех»: ${2 + ctrl.state.flagValue('armor_q')} раунда удары сильнее в 1,6 раза, урон по тебе — '
              'почти вдвое меньше. Каждый раунд тянет 8 маны. Раз за бой.',
              style: const TextStyle(fontSize: 13),
            ),
          ]),
        Text(
          c.aura > 0
              ? 'Боевая аура гасит ${(c.aura * 100).round()}% урона.'
              : 'Боевая аура появится, когда любая школа дойдёт до Среднего ранга.',
          style: const TextStyle(fontSize: 12, color: Pal.dim),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ предметы

  Widget _itemsTab() {
    final s = ctrl.state;
    bool fits(ItemDef d) => switch (_bag) {
          'use' => d.kind == ItemKind.consumable,
          'gear' => d.equippable,
          'mat' => d.kind == ItemKind.material,
          'key' => d.kind == ItemKind.key || d.kind == ItemKind.book,
          _ => true,
        };
    final entries = s.items.entries.where((e) => e.value > 0 && itemById[e.key] != null && fits(itemById[e.key]!)).toList()
      ..sort((a, b) => (itemById[a.key]?.kind.index ?? 9).compareTo(itemById[b.key]?.kind.index ?? 9));
    const filters = [('all', 'Все'), ('use', 'Еда и зелья'), ('gear', 'Снаряжение'), ('mat', 'Материалы'), ('key', 'Особое')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (ctrl.hasBetterGear)
              GoldButton('Надеть лучшее', dense: true, icon: Icons.checkroom, onTap: () => setState(() => ctrl.equipBest())),
            for (final f in filters)
              ChoiceChip(
                label: Text(f.$2, style: const TextStyle(fontSize: 12.5)),
                selected: _bag == f.$1,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _bag = f.$1),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (entries.isEmpty) const Text('Здесь пусто.', style: TextStyle(color: Pal.dim)),
        for (final e in entries)
          if (itemById[e.key] != null)
            Container(
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: panelBox(color: Pal.panel2, radius: 6),
              child: Row(
                children: [
                  ItemIcon(sheets: widget.sheets, item: itemById[e.key]!),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${itemTitle(e.key)} ×${e.value}',
                            style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Color(itemById[e.key]!.rarity.color))),
                        Text(_itemInfo(itemById[e.key]!), style: const TextStyle(fontSize: 12, color: Pal.dim)),
                        gearHintText(itemById[e.key]!, ctrl.state.partySheets),
                      ],
                    ),
                  ),
                  ..._itemActions(itemById[e.key]!),
                ],
              ),
            ),
      ],
    );
  }

  String _itemInfo(ItemDef d) {
    final parts = <String>[d.desc];
    if (d.equippable) {
      final stats = <String>[
        if (effAtk(d) > 0) 'атака +${effAtk(d)}',
        if (effDef(d) > 0) 'защита +${effDef(d)}',
        if (effMres(d) > 0) 'от магии +${effMres(d)}',
        if (effMagic(d) > 0) 'сила магии +${effMagic(d)}',
        if (d.mp > 0) 'мана +${d.mp}',
        if (d.hp > 0) 'здоровье +${d.hp}',
        if (d.rarity != Rarity.common) d.rarity.title.toLowerCase(),
      ];
      if (stats.isNotEmpty) parts.add(stats.join(', '));
      final trait = traitOf(d.id);
      if (trait != null) parts.add(traitTitles[trait]!);
      for (final g in gearSets.where((g) => g.pieces.contains(d.id))) {
        parts.add('сет «${g.name}»: 2 — ${g.bonus2}; 3 — ${g.bonus3}');
      }
    }
    return parts.join(' · ');
  }

  List<Widget> _itemActions(ItemDef d) {
    final party = ctrl.state.partySheets;
    Widget pickMember(String label, void Function(String id) act) => PopupMenuButton<String>(
          color: Pal.panel2,
          onSelected: (id) => setState(() => act(id)),
          itemBuilder: (_) => [
            for (final m in party)
              PopupMenuItem(
                value: m.id,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(m.name),
                  Text(
                    d.equippable
                        ? compareGear(d, weapon: m.weapon, armor: m.armor, accessory: m.accessory)
                        : '❤ ${m.hp}/${m.maxHp} · мана ${m.mp}/${m.maxMp}',
                    style: TextStyle(fontSize: 11, color: d.equippable && m.betterThanWorn(d) ? Pal.good : Pal.dim),
                  ),
                ]),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(label, style: const TextStyle(color: Pal.gold)),
          ),
        );
    switch (d.kind) {
      case ItemKind.consumable:
        return [pickMember('Использовать', (id) => ctrl.useItem(d.id, id))];
      case ItemKind.weapon:
      case ItemKind.armor:
      case ItemKind.accessory:
        return [pickMember('Надеть', (id) => ctrl.equip(id, d.id))];
      case ItemKind.book:
        return [TextButton(onPressed: () => setState(() => ctrl.useItem(d.id, 'hero')), child: const Text('Читать'))];
      default:
        return const [];
    }
  }

  // ------------------------------------------------------------------ таланты

  Widget _perksTab() {
    final c = _sheet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Очков таланта: ${c.perkPoints}  ·  за каждый уровень — одно очко',
            style: TextStyle(color: c.perkPoints > 0 ? Pal.gold : Pal.dim, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
        const SizedBox(height: 2),
        PerkTree(sheets: widget.sheets, sheet: c, onTake: (p) => setState(() => ctrl.learnPerk(c.id, p.id))),
      ],
    );
  }

  // ------------------------------------------------------------------ журнал

  /// Темы справки, которые видны сразу, ещё до первой встречи.
  static const _helpAlways = {'walk', 'plan', 'combo', 'break', 'rows', 'signature', 'speed', 'gallery', 'choices', 'legend', 'home'};

  Widget _questsTab() {
    final s = ctrl.state;
    final hint = storyHint(s);
    final active = s.quests.entries.where((e) => e.value.status == 'active').toList();
    final done = s.quests.entries.where((e) => e.value.status == 'done').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section('Цель', [
          Text(s.objective.isEmpty ? '—' : s.objective),
          if (hint.isNotEmpty) Text(hint, style: const TextStyle(color: Pal.dim, fontSize: 12)),
          const SizedBox(height: 6),
          for (final g in storyGoals(s)) _goalRow('g:${g.map}/${g.id}', g.text),
          if (ctrl.seeking case (final id, final need)? when s.count(id) < need)
            Row(children: [
              Expanded(child: _goalRow('i:$id', 'Ищем: ${itemById[id]?.name ?? id} ${s.count(id)}/$need')),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(ctrl.stopSeeking),
                child: const Padding(padding: EdgeInsets.fromLTRB(8, 0, 2, 5), child: Icon(Icons.close, size: 16, color: Pal.dim)),
              ),
            ]),
          const Text('Стрелка в мире и метка на мини-карте ведут к выбранной цели.', style: TextStyle(fontSize: 11, color: Pal.dim)),
        ]),
        _section('Задания', [
          if (active.isEmpty) const Text('Нет активных заданий.', style: TextStyle(color: Pal.dim)),
          for (final e in active)
            if (questById[e.key] != null) _questLine(questById[e.key]!, e.value),
        ]),
        if (s.count('map_scrap') > 0 || treasureMapOf(s) != null)
          _section('Клад', [
            Row(children: [
              ItemIcon(sheets: widget.sheets, item: itemById['map_scrap']!, size: 32),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  treasureMapOf(s) != null
                      ? 'Карта сложилась: ${mapDefs[treasureMapOf(s)]?.name ?? ''}. Ищи красный крестик на земле.'
                      : 'Обрывков карты: ${s.count('map_scrap')} из 3. Ищи блёстки на земле — они загораются каждое утро.',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (treasureMapOf(s) != null) _trackButton('t:treasure'),
            ]),
          ]),
        _section('Как играть', [
          for (final h in helpTopics.where((h) => s.flag('hint_${h.id}') || _helpAlways.contains(h.id)))
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 6),
                dense: true,
                title: Text(h.title, style: const TextStyle(fontSize: 13.5)),
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    HintArt(id: h.id, sheets: widget.sheets, hero: s.hero.sprite),
                    const SizedBox(width: 12),
                    Expanded(child: Text(h.text, style: const TextStyle(fontSize: 12.5, color: Pal.dim, height: 1.3))),
                  ]),
                ],
                ),
              ),
            ),
          const Text('Новые темы появляются, когда встречаешь механику впервые.', style: TextStyle(fontSize: 11, color: Pal.dim)),
        ]),
        if (legends.any((l) => heardOf(s, l.id)))
          _section('Слухи о легендах', [
            for (final l in legends.where((l) => heardOf(s, l.id)))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  legendBeaten(s, l.id) ? '✓ ${l.name} — побеждён (${l.reward})' : '${l.name} — ${l.place}',
                  style: TextStyle(fontSize: 13, color: legendBeaten(s, l.id) ? Pal.dim : Pal.text),
                ),
              ),
          ]),
        if (personalQuests.any((q) => pqStage(s, q.who) > 0))
          _section('Личные задания спутников', [
            for (final q in personalQuests.where((q) => pqStage(s, q.who) > 0))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  pqDone(s, q)
                      ? '✓ ${q.name}: «${q.title}» — ${q.rewardText}'
                      : '${q.name}: «${q.title}» — ${q.steps[pqStage(s, q.who) - 1].hint}'
                          '${q.steps[pqStage(s, q.who) - 1].ready(s) ? ' (готово — расскажи перед сном)' : ''}',
                  style: TextStyle(fontSize: 13, color: pqDone(s, q) ? Pal.dim : Pal.text),
                ),
              ),
          ]),
        if (s.flag('guild_member'))
          _section('Гильдия авантюристов', [
            Text('Ранг ${guildRanks[s.guildRank]} · очков: ${s.guildPoints}'
                '${s.guildRank < guildRanks.length - 1 ? ' (до ${guildRanks[s.guildRank + 1]}: ${guildRankPoints[s.guildRank + 1] - s.guildPoints})' : ''}'),
          ]),
        for (final r in const ['roa', 'rik', 'port', 'north'])
          if (ctrl.dailyTaken(r) && !ctrl.dailyDone(r))
            _section('Заказ дня', [
              Text('${ctrl.dailyTask(r).title} — ${ctrl.dailyProgress(r).clamp(0, ctrl.dailyTask(r).count)}/${ctrl.dailyTask(r).count}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont)),
              Text('Сдать до утра у доски: ${const {'roa': 'гильдия Роа', 'rik': 'гильдия Рикариса', 'port': 'таверна Ветряного порта', 'north': 'гильдия Розенберга'}[r]}',
                  style: const TextStyle(fontSize: 11, color: Pal.goldDim)),
            ]),
        if (done.isNotEmpty)
          _section('Выполнено', [
            for (final e in done)
              Text('✓ ${questById[e.key]?.title ?? e.key}${e.value.times > 1 ? ' ×${e.value.times}' : ''}',
                  style: const TextStyle(color: Pal.dim)),
          ]),
      ],
    );
  }

  /// Кнопка «Вести»: куда показывает стрелка.
  Widget _trackButton(String key) {
    final on = ctrl.goalView?.key == key;
    final go = on && ctrl.goalView?.at != null;
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => ctrl.track(on ? null : key)),
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: on ? const Color(0xFF4A3A18) : const Color(0xFF161C2E),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.gold : const Color(0xFF3A4060)),
        ),
        child: Text(on ? '➤ веду' : 'Вести', style: TextStyle(fontSize: 11.5, color: on ? Pal.gold : Pal.text)),
      ),
    );
    if (!go) return button;
    // цель выбрана — можно сразу отправить туда героя
    return Row(mainAxisSize: MainAxisSize.min, children: [
      button,
      const SizedBox(width: 5),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          ctrl.autoGoal.value = true;
          ctrl.closeMenu();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFF2E3A64),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Pal.gold),
          ),
          child: const Text('Идти', style: TextStyle(fontSize: 11.5, color: Color(0xFFFFE6B0))),
        ),
      ),
    ]);
  }

  Widget _goalRow(String key, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(children: [
          const Text('◆ ', style: TextStyle(color: Pal.gold)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5))),
          _trackButton(key),
        ]),
      );

  // ------------------------------------------------------------------ история

  /// Что было раньше: пересказ глав и важные решения.
  Widget _storyTab() {
    final s = ctrl.state;
    final log = chronicle(s);
    final done = [for (final c in chapterInfos) if (c.n <= s.chapter) c].reversed.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (done.isEmpty) const Text('История только начинается.', style: TextStyle(color: Pal.dim)),
      for (final c in done)
        _section('Глава ${chapterNumber(c.n)}. ${c.title}', [
          Text(c.place, style: const TextStyle(fontSize: 11.5, color: Pal.goldDim)),
          const SizedBox(height: 3),
          for (final l in c.recap(s))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(l.trim(), style: const TextStyle(fontSize: 13.5, height: 1.35)),
            ),
          if (log.any((e) => e.$1 == c.n)) const SizedBox(height: 2),
          for (final e in log.where((e) => e.$1 == c.n))
            Text('✎ ${e.$2}', style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFFB8C8F0), fontStyle: FontStyle.italic)),
        ]),
    ]);
  }

  // ------------------------------------------------------------------ справочник

  CodexKind _codexKind = CodexKind.people;

  Widget _codexTab() {
    final s = ctrl.state;
    final open = codexOpen(s);
    final list = open.where((e) => e.kind == _codexKind).toList();
    const names = {CodexKind.people: 'Люди', CodexKind.places: 'Места', CodexKind.words: 'Слова'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, children: [
        for (final k in CodexKind.values)
          ChoiceChip(
            label: Text('${names[k]} (${open.where((e) => e.kind == k).length})'),
            selected: _codexKind == k,
            onSelected: (_) => setState(() => _codexKind = k),
          ),
      ]),
      const SizedBox(height: 8),
      Text('Открыто ${open.length} из ${codex.length}. Статьи появляются и дополняются по мере истории — без забегания вперёд.',
          style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
      const SizedBox(height: 6),
      for (final e in list)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: panelBox(color: Pal.panel2, radius: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: e.sprite.startsWith('place:')
                  ? MapThumb(place: e.sprite.substring(6))
                  : SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(e.sprite), size: 48),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.name, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                const SizedBox(height: 2),
                Text(e.text(s), style: const TextStyle(fontSize: 13.5, height: 1.35)),
              ]),
            ),
          ]),
        ),
    ]);
  }

  /// Портрет того, кто дал задание: по имени — из списка говорящих или среди жителей карт.
  String _giverFace(QuestDef q) {
    if (q.guild) return 'face:${q.id.startsWith('d_') ? 'demon_f' : 'clerk'}';
    final known = speakerSprites[q.giver];
    if (known != null) return widget.sheets.faceFor(known);
    for (final m in mapDefs.values) {
      for (final n in m.npcs) {
        if (n.name == q.giver || (q.giver.isNotEmpty && (q.giver.contains(n.name) || n.name.contains(q.giver)))) return widget.sheets.faceFor(n.sprite);
      }
    }
    return 'icon:scroll';
  }

  Widget _questLine(QuestDef q, QuestState st) {
    final s = ctrl.state;
    final ready = isQuestReady(s, q.id);
    final (have, need) = switch (q.type) {
      QuestType.kill => (st.progress, q.count),
      QuestType.collect => (s.count(q.target).clamp(0, q.count), q.count),
      QuestType.talk => (s.flag('talked_${q.target}') ? 1 : 0, 1),
    };
    final back = q.guild ? 'в гильдии ${q.id.startsWith('d_') ? 'Рикариса' : 'Роа'}' : q.giver;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(7, 7, 8, 7),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFF223A2A) : const Color(0xFF161C2E),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: ready ? const Color(0xFF6AA86A) : const Color(0xFF343C58)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SpriteView(sheets: widget.sheets, sprite: _giverFace(q), size: 38),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.title, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            Text(q.desc, style: const TextStyle(fontSize: 12, color: Pal.dim, height: 1.25)),
            const SizedBox(height: 5),
            Row(children: [
              if (need > 1) ...[
                SizedBox(width: 110, child: Bar(value: have, max: need, color: ready ? Pal.good : Pal.gold, height: 6)),
                const SizedBox(width: 7),
                Text('$have/$need', style: const TextStyle(fontSize: 12, fontFamily: pixelFont)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(ready ? 'Готово! Сдать: $back' : 'Сдать: $back',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: ready ? Pal.good : Pal.goldDim)),
              ),
            ]),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (q.money > 0) Text(formatMoney(q.money), style: const TextStyle(fontSize: 12, color: Pal.gold)),
              if (q.xp > 0) Text('${q.xp} опыта', style: const TextStyle(fontSize: 12, color: Color(0xFF9AD08A))),
              if (q.guildPoints > 0) Text('${q.guildPoints} очк. гильдии', style: const TextStyle(fontSize: 12, color: Color(0xFF9AB8F0))),
              for (final e in q.rewardItems.entries)
                if (itemById[e.key] case final d?)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    IconView(sheets: widget.sheets, icon: 'i_${d.id}', size: 24),
                    Text(' ${d.name}${e.value > 1 ? ' ×${e.value}' : ''}', style: const TextStyle(fontSize: 12)),
                  ]),
            ]),
          ]),
        ),
        if (questGoal(s, q) case final g? when stepTo(s, g) != null) _trackButton('q:${q.id}'),
      ]),
    );
  }

  // ------------------------------------------------------------------ достижения

  Widget _achTab() {
    final s = ctrl.state;
    final n = ctrl.achievementsDone;
    // открытые — сверху, дальше по порядку
    final list = [...achievements.where((a) => s.flag('ach_${a.id}')), ...achievements.where((a) => !s.flag('ach_${a.id}'))];
    Widget card(Achievement a) {
      final on = s.flag('ach_${a.id}');
      return Container(
        padding: const EdgeInsets.fromLTRB(7, 6, 9, 7),
        decoration: BoxDecoration(
          color: on ? const Color(0xFF33301E) : const Color(0xFF141A2A),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.goldDim : const Color(0xFF2A3148)),
        ),
        child: Row(children: [
          IconView(sheets: widget.sheets, icon: 'cup', size: 48, dim: !on),
          const SizedBox(width: 7),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.title, style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13, color: on ? const Color(0xFFFFE2A0) : Pal.text)),
              Text(a.desc, style: const TextStyle(fontSize: 12, color: Pal.dim, height: 1.2)),
              if (a.money > 0) Text(on ? 'получено: ${formatMoney(a.money)}' : 'награда: ${formatMoney(a.money)}', style: const TextStyle(fontSize: 11.5, color: Pal.goldDim)),
            ]),
          ),
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text('Открыто: $n из ${achievements.length}', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(child: Bar(value: n, max: achievements.length, color: Pal.gold, height: 8)),
      ]),
      const SizedBox(height: 8),
      LayoutBuilder(builder: (context, box) {
        final w = ((box.maxWidth - 6) / 2).floorToDouble();
        return Wrap(spacing: 6, runSpacing: 6, children: [for (final a in list) SizedBox(width: w, child: card(a))]);
      }),
    ]);
  }

  // ------------------------------------------------------------------ коллекции

  Widget _colTab() {
    final s = ctrl.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Карточка монстра выпадает после нескольких побед над ним (у боссов — сразу). '
            'Собери набор — получишь награду. Всего карточек: ${totalCards(s)}.',
            style: const TextStyle(color: Pal.dim, fontSize: 12.5)),
        const SizedBox(height: 6),
        for (final c in cardSets)
          _section('${c.title} — ${cardsIn(s, c)}/${c.enemies.length}', [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in c.enemies)
                  Tooltip(
                    message: hasCard(s, e, c.need)
                        ? (enemyById[e]?.name ?? e)
                        : '??? (побед: ${s.bestiary[e] ?? 0}/${c.need})',
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: panelBox(color: const Color(0xFF141A2E), radius: 4, border: const Color(0xFF3A4058)),
                      child: hasCard(s, e, c.need) && enemyById[e] != null
                          ? SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(enemyById[e]!.sprite), size: 40)
                          : const Center(child: Text('?', style: TextStyle(color: Pal.dim, fontSize: 18))),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Награда: ${formatMoney(c.money)}${c.item != null ? ' и ${itemById[c.item!]?.name ?? c.item}' : ''}',
                    style: const TextStyle(fontSize: 12, color: Pal.goldDim),
                  ),
                ),
                if (s.flag('set_${c.id}'))
                  const Text('получено ✓', style: TextStyle(color: Pal.dim, fontSize: 12))
                else
                  GoldButton('Забрать', dense: true, onTap: setComplete(s, c) ? () => setState(() => ctrl.claimSet(c.id)) : null),
              ],
            ),
          ]),
        _section('Сокровища — ${treasuresFound(s)}/${treasureIds.length}', [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in treasureIds)
                if (itemById[t] != null)
                  Tooltip(
                    message: s.flag('treasure_$t') ? itemById[t]!.name : '???',
                    child: Opacity(
                      opacity: s.flag('treasure_$t') ? 1 : 0.25,
                      child: ItemIcon(sheets: widget.sheets, item: itemById[t]!),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text('Награда за все: ${formatMoney(treasureReward)}',
                    style: const TextStyle(fontSize: 12, color: Pal.goldDim)),
              ),
              if (s.flag('set_treasures'))
                const Text('получено ✓', style: TextStyle(color: Pal.dim, fontSize: 12))
              else
                GoldButton('Забрать', dense: true,
                    onTap: treasuresFound(s) >= treasureIds.length ? () => setState(ctrl.claimTreasures) : null),
            ],
          ),
        ]),
      ],
    );
  }

  // ------------------------------------------------------------------ питомец

  Widget _petTab() {
    final s = ctrl.state;
    Widget card(PetDef p) {
      final own = s.pets.contains(p.id), on = s.pet == p.id, lv = petLevel(s.flags, p.id);
      return Container(
        padding: const EdgeInsets.fromLTRB(4, 5, 8, 6),
        decoration: panelBox(color: on ? const Color(0xFF2A3458) : Pal.panel2, radius: 6),
        child: Row(children: [
          SpriteView(sheets: widget.sheets, sprite: p.sprite, size: 64, tint: own ? null : const Color(0xFF05070C)),
          const SizedBox(width: 4),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(own ? p.name : '???', style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13.5)),
              Text(own ? petBonusText(p.id, lv) : p.bonus, style: const TextStyle(fontSize: 12, height: 1.2)),
              if (own) ...[
                const SizedBox(height: 3),
                Row(children: [
                  Text(lv < 5 ? 'Уровень $lv' : 'Уровень 5 — максимум', style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
                  if (lv < 5) ...[
                    const SizedBox(width: 6),
                    Expanded(child: Bar(value: petXpInLevel(s.flags, p.id), max: 20, color: Pal.xp, height: 5)),
                  ],
                ]),
              ] else
                Text(p.where, style: const TextStyle(fontSize: 11.5, color: Pal.dim, height: 1.2)),
            ]),
          ),
          if (own) ...[
            const SizedBox(width: 6),
            on
                ? GoldButton('Оставить', dense: true, onTap: () => setState(() => ctrl.choosePet(null)))
                : GoldButton('Взять', dense: true, onTap: () => setState(() => ctrl.choosePet(p.id))),
          ],
        ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PetYard(ctrl: ctrl, sheets: widget.sheets),
      const SizedBox(height: 4),
      Text(
          s.pets.isEmpty
              ? 'Здесь будут гулять твои питомцы. Подсказки, где их искать, — ниже.'
              : 'Нажми на питомца, чтобы погладить. С собой можно взять одного — он растёт после побед.',
          style: const TextStyle(color: Pal.dim, fontSize: 12.5)),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (context, box) {
        final w = ((box.maxWidth - 6) / 2).floorToDouble();
        return Wrap(spacing: 6, runSpacing: 6, children: [for (final p in pets) SizedBox(width: w, child: card(p))]);
      }),
    ]);
  }

  // ------------------------------------------------------------------ языки, расы, отношения

  Widget _langsTab() {
    final s = ctrl.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final l in languages)
          _section('${l.name}: ${s.lang(l.id)}%${s.lang(l.id) >= fluent ? ' — понимаешь' : ''}', [
            Bar(value: s.lang(l.id), max: 100, color: s.lang(l.id) >= fluent ? Pal.good : Pal.gold),
            const SizedBox(height: 4),
            Text(l.desc, style: const TextStyle(fontSize: 12, color: Pal.dim)),
          ]),
        const Text('Пока язык ниже 70%, речь на нём — частично тарабарщина. Учат книги (меню «Предметы» → «Читать», раз в день) и учителя.',
            style: TextStyle(fontSize: 12, color: Pal.dim)),
      ],
    );
  }

  static const _raceFaces = {
    'human': 'char:father',
    'elf': 'char:kid_quiet',
    'dwarf': 'char:talhand',
    'halfling': 'char:geese',
    'migurd': 'char:tutor',
    'supard': 'char:ruijerd',
    'beastfolk': 'char:gyes',
    'heavenfolk': 'char:priest',
    'seafolk': 'face:kappa',
    'goblin': 'char:goblin',
  };

  /// Карта: план места, где стоит герой, или весь мир.
  Widget _mapToggle() {
    Widget b(String t, bool here) {
      final on = ctrl.mapHere == here;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          if (!on) ctrl.sound.sfx('page', volume: 0.4);
          ctrl.mapHere = here;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: panelBox(color: on ? const Color(0xF04A3A14) : const Color(0xE6141A2E), radius: 5, border: on ? Pal.gold : const Color(0x66D8B25A)),
          child: Text(t,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: pixelFont, color: on ? const Color(0xFFFFE6B0) : Pal.dim)),
        ),
      );
    }

    return Row(mainAxisSize: MainAxisSize.min, children: [b('Здесь', true), const SizedBox(width: 6), b('Весь мир', false)]);
  }

  Widget _racesTab() {
    final known = ctrl.state.knownRaces;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Открыто ${races.where((r) => known.contains(r.id)).length} из ${races.length}',
          style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
      const SizedBox(height: 6),
      for (final r in races)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(8, 7, 10, 8),
          decoration: panelBox(color: known.contains(r.id) ? Pal.panel2 : const Color(0xFF10141F)),
          child: Row(children: [
            SpriteView(
                sheets: widget.sheets,
                sprite: _raceFaces[r.id] ?? 'char:villager_m',
                size: 48,
                tint: known.contains(r.id) ? null : const Color(0xFF05070C)),
            const SizedBox(width: 10),
            Expanded(
              child: known.contains(r.id)
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                      Text('${r.group}${languageById[r.language] == null ? '' : ' · ${languageById[r.language]!.name}'}',
                          style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
                      const SizedBox(height: 2),
                      Text(r.desc, style: const TextStyle(fontSize: 13, height: 1.25)),
                    ])
                  : const Text('??? — ещё не встречались', style: TextStyle(fontSize: 13, color: Pal.dim)),
            ),
          ]),
        ),
    ]);
  }

  Widget _relTab() {
    const people = [
      ('rudeus', 'Рудеус', 'брат-близнец'),
      ('paul', 'Пол', 'отец'),
      ('zenith', 'Зенит', 'мама'),
      ('lilia', 'Лилия', 'служанка, мама Айши'),
      ('roxy', 'Рокси', 'учительница магии'),
      ('norn', 'Норн', 'младшая сестра'),
      ('sylphie', 'Сильфи', 'подруга'),
      ('eris', 'Эрис', 'внучка Сауроса, напарница'),
      ('ghislaine', 'Гислен', 'учительница меча'),
      ('ruijerd', 'Руйерд', 'воин народа супердов'),
      ('gyes', 'Гюэс', 'брат Гислен из Дольдиа'),
      ('sara', 'Сара', 'лучница «Ответной стрелы»'),
      ('fitz', 'Фитц', 'охранник принцессы Ариэль'),
      ('zanoba', 'Заноба', 'принц Широна, любитель фигурок'),
      ('ariel', 'Ариэль', 'принцесса Асуры'),
      ('luke', 'Люк', 'кузен, рыцарь Ариэль'),
      ('nanahoshi', 'Нанахоси', 'девушка в маске'),
      ('linia', 'Линия', 'принцесса Дольдиа'),
      ('pursena', 'Пурсена', 'принцесса Дольдиа'),
      ('cliff', 'Клифф', '«гений» из Миллиса'),
      ('talhand', 'Талханд', 'гном из отряда Пола'),
      ('atofe', 'Атофе', 'Бессмертная Королева Демонов'),
      ('badigadi', 'Бадигади', 'король демонов, брат Атофе'),
      ('aisha', 'Айша', 'сестра, хозяйка дома'),
      ('orsted', 'Орстед', 'Бог Драконов, наставник'),
    ];
    final s = ctrl.state;
    final mood = ctrl.rudeusMood;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.chapter >= 9 && s.party.contains('rudeus'))
          _section('Настрой Рудеуса: $mood / 100', [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: mood / 100,
                minHeight: 10,
                backgroundColor: const Color(0xFF2A2A3A),
                color: mood >= 70 ? const Color(0xFFFFB040) : mood < 30 ? const Color(0xFF6A7A9A) : const Color(0xFF6AC86A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              mood >= 70
                  ? 'В ударе: атака и магия Рудеуса +20%.'
                  : mood < 30
                      ? '«Болото»: атака и магия Рудеуса −25%. Поддержи брата — разговоры у костра, добрые слова, победы.'
                      : 'Ровный настрой. С 70 — Рудеус в ударе (+20%).',
              style: const TextStyle(fontSize: 12, color: Pal.dim),
            ),
          ]),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= 560 ? 2 : 1;
          final w = (box.maxWidth - 6 * (cols - 1)) / cols;
          return Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in people)
              if (s.affinity.containsKey(p.$1) || p.$1 == 'rudeus' || p.$1 == 'paul' || p.$1 == 'zenith')
                SizedBox(width: w, child: _relCard(p.$1, p.$2, p.$3)),
          ]);
        }),
        const SizedBox(height: 6),
        const Text('Отношения открывают новые варианты в разговорах и меняют события.',
            style: TextStyle(fontSize: 12, color: Pal.dim)),
      ],
    );
  }

  /// Родные не бывают «знакомыми».
  static String _bondTitle(String id, int level) {
    if (level == 0 && id == 'rudeus') return 'братья';
    if (level == 0 && const {'paul', 'zenith', 'lilia', 'norn', 'aisha'}.contains(id)) return 'семья';
    return GameController.bondTitles[level];
  }

  Widget _relCard(String id, String name, String who) {
    final v = ctrl.state.aff(id);
    final level = GameController.bondLevel(v);
    final bond = const {'rudeus', 'eris', 'ruijerd', 'sylphie'}.contains(id);
    final perk = !bond
        ? ''
        : switch (level) {
            >= 2 => '+3 к атаке, +2 к защите, «плечом к плечу»${id == 'rudeus' ? ' (и у тебя)' : ''}',
            1 => '+2 к атаке и защите. С 60 — «плечом к плечу»',
            _ => 'с 30 — бонус в бою',
          };
    final s = ctrl.state;
    final spot = s.party.contains(id) || s.reserve.contains(id) ? null : whereIs(s, name);
    final place = s.party.contains(id)
        ? 'в отряде'
        : s.reserve.contains(id)
            ? 'в резерве'
            : spot == null
                ? ''
                : mapDefs[spot.$1.map]!.name.split(' · ').first;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: panelBox(color: Pal.panel2, radius: 6),
      child: Row(children: [
        SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(speakerSprites[name] ?? id), size: 42),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 14))),
              Text(_bondTitle(id, level), style: TextStyle(fontSize: 11.5, color: level > 0 ? Pal.gold : Pal.dim)),
            ]),
            Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
            const SizedBox(height: 2),
            Row(children: [
              if (v < 0)
                const Icon(Icons.heart_broken, size: 15, color: Color(0xFF8A90A4))
              else
                for (var i = 0; i < 5; i++)
                  Icon(i < v ~/ 10 ? Icons.favorite : Icons.favorite_border, size: 15, color: const Color(0xFFE07A8A)),
              const SizedBox(width: 6),
              Text('$v', style: const TextStyle(color: Pal.dim, fontSize: 11.5)),
              if (perk.isNotEmpty) ...[
                const SizedBox(width: 6),
                Expanded(child: Text(perk, maxLines: 2, style: const TextStyle(fontSize: 10.5, height: 1.1, color: Color(0xFFB0E0FF)))),
              ],
            ]),
            if (place.isNotEmpty)
              Row(children: [
                const Icon(Icons.place, size: 12, color: Color(0xFF9AD8FF)),
                const SizedBox(width: 2),
                Expanded(child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Color(0xFFBFD8F0)))),
                if (spot != null && spot.$2)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      ctrl.meet(name);
                      ctrl.closeMenu();
                      ctrl.autoGoal.value = true;
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 6, top: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E3A64),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Pal.gold),
                      ),
                      child: const Text('Идти', style: TextStyle(fontSize: 11.5, color: Color(0xFFFFE6B0))),
                    ),
                  ),
              ]),
          ]),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------------ сейвы

  Widget _saveTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ChoiceChip(label: const Text('Сохранить'), selected: _saving, onSelected: (_) => setState(() => _saving = true)),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Загрузить'), selected: !_saving, onSelected: (_) => setState(() => _saving = false)),
            const SizedBox(width: 6),
            TextButton(onPressed: () => showImportDialog(context, ctrl), child: const Text('Вставить сейв…')),
          ],
        ),
        const SizedBox(height: 8),
        SaveSlotsPanel(
          key: ValueKey(_saving),
          ctrl: ctrl,
          sheets: widget.sheets,
          saving: _saving,
          onLoaded: () {},
        ),
      ],
    );
  }
}

/// «Новая игра+»: спросить и предупредить про сохранение.
Future<void> _confirmNewGamePlus(BuildContext context, GameController ctrl) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Pal.panel2,
      title: const Text('Новая игра+'),
      content: const SizedBox(
        width: 420,
        child: Text(
          'История начнётся с самого начала, но герой сохранит уровень, таланты, путь, магию и меч, все вещи '
          '(кроме сюжетных) и деньги. Достижения и медали останутся.\n\n'
          'Враги станут сильнее — под твой уровень. Спутники и сюжет начнутся заново.\n\n'
          'Автосохранение будет заменено. Чтобы не потерять пройденную игру, сначала сохранись в свободный слот.',
          style: TextStyle(fontSize: 14, height: 1.35),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Начать новый круг')),
      ],
    ),
  );
  if (ok == true) {
    ctrl.closeMenu();
    ctrl.newGamePlus();
  }
}

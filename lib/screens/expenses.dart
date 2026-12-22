import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../ui/ad_banner.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'common.dart';

enum _Range { all, week, month, lastMonth, custom }
enum _Sort { newest, oldest, highest, lowest }
enum _Kind { all, expense, credit }

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key});

  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  final _search = TextEditingController();
  String? _category;
  _Range _range = _Range.all;
  DateTimeRange? _customRange;
  _Sort _sort = _Sort.newest;
  _Kind _kind = _Kind.all;
  int? _member;
  PaymentMode? _mode;
  bool _onlyReceipts = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _sortLabel(_Sort s) => switch (s) {
        _Sort.newest => tr('sort_newest'),
        _Sort.oldest => tr('sort_oldest'),
        _Sort.highest => tr('sort_highest'),
        _Sort.lowest => tr('sort_lowest'),
      };

  String _kindLabel(_Kind k) => switch (k) {
        _Kind.all => tr('all'),
        _Kind.expense => tr('kind_expense'),
        _Kind.credit => tr('kind_credit'),
      };

  String _rangeLabel(_Range r) {
    if (r == _Range.custom && _customRange != null) {
      return '${Fmt.date(_customRange!.start, 'd MMM')} – ${Fmt.date(_customRange!.end, 'd MMM')}';
    }
    return tr('range_${r.name}');
  }

  Future<void> _pickCustomRange() async {
    final today = Days.today();
    final initial = _customRange ?? DateTimeRange(start: DateTime(today.year, today.month, 1), end: today);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(today.year + 2),
      initialDateRange: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = DateTimeRange(start: Days.of(picked.start), end: Days.of(picked.end));
        _range = _Range.custom;
      });
    }
  }

  void _filter() {
    final app = AppScope.read(context);
    showKSheet<void>(
      context,
      title: tr('filters'),
      builder: (sheet) => StatefulBuilder(
        builder: (_, setSheet) {
          void change(VoidCallback update) {
            setState(update);
            setSheet(() {});
          }

          Widget group(String label, List<Widget> chips) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(label, style: sheet.tt.labelMedium)),
                Wrap(spacing: 8, runSpacing: 8, children: chips),
                const SizedBox(height: 18),
              ]);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            group(tr('sort_by'), [for (final s in _Sort.values) KChip(_sortLabel(s), selected: _sort == s, onTap: () => change(() => _sort = s))]),
            group(tr('date'), [
              for (final r in _Range.values)
                KChip(
                  _rangeLabel(r),
                  selected: _range == r,
                  onTap: () async {
                    if (r == _Range.custom) {
                      await _pickCustomRange();
                      if (sheet.mounted) setSheet(() {});
                    } else {
                      change(() => _range = r);
                    }
                  },
                ),
            ]),
            group(tr('filter_type'), [for (final k in _Kind.values) KChip(_kindLabel(k), selected: _kind == k, onTap: () => change(() => _kind = k))]),
            if (app.members.length > 1)
              group(tr('paid_by'), [
                KChip(tr('all'), selected: _member == null, onTap: () => change(() => _member = null)),
                for (final m in app.members) MemberChip(m, selected: _member == m.id, onTap: () => change(() => _member = m.id)),
              ]),
            group(tr('payment_mode'), [
              KChip(tr('all'), selected: _mode == null, onTap: () => change(() => _mode = null)),
              for (final m in PaymentMode.values) KChip(m.label, icon: m.icon, color: m.color, selected: _mode == m, onTap: () => change(() => _mode = m)),
            ]),
            KButton(tr('show_results'), onTap: () => Navigator.of(sheet).pop()),
          ]);
        },
      ),
    );
  }

  Widget _dismissibleRow(BuildContext context, AppState app, Expense e, {bool showDate = false}) => Dismissible(
        key: ValueKey('expense${e.id}'),
        background: const _SwipeAction(Icons.copy_rounded, Color(0xFF039BE5), Alignment.centerLeft),
        secondaryBackground: const _SwipeAction(Icons.delete_outline_rounded, bad, Alignment.centerRight),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) return true;
          await app.duplicateExpense(e);
          if (context.mounted) toast(context, tr('duplicated_msg', [e.title]));
          return false;
        },
        onDismissed: (_) {
          toast(context, tr('deleted_msg', [e.title]), onUndo: () => app.restoreExpense(e));
          app.deleteExpense(e);
          setState(() {});
        },
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4), child: ExpenseTile(e, showDate: showDate)),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final today = Days.today();
    final query = _search.text.trim().toLowerCase();
    final lastMonth = Days.addMonths(today, -1);
    final (from, to) = switch (_range) {
      _Range.all => (0, 99999999),
      _Range.week => (Days.key(DateTime(today.year, today.month, today.day - 6)), Days.key(today)),
      _Range.month => (Days.key(Days.monthStart(today)), Days.key(DateTime(today.year, today.month + 1, 0))),
      _Range.lastMonth => (Days.key(Days.monthStart(lastMonth)), Days.key(DateTime(lastMonth.year, lastMonth.month + 1, 0))),
      _Range.custom => _customRange == null ? (0, 99999999) : (Days.key(_customRange!.start), Days.key(_customRange!.end)),
    };
    final filters = (_range == _Range.all ? 0 : 1) +
        (_member == null ? 0 : 1) +
        (_mode == null ? 0 : 1) +
        (_kind == _Kind.all ? 0 : 1) +
        (_sort == _Sort.newest ? 0 : 1);

    final list = app.expenses
        .where((e) =>
            (_category == null || e.category == _category) &&
            e.day >= from &&
            e.day <= to &&
            (_kind == _Kind.all || (_kind == _Kind.credit ? e.isCredit : !e.isCredit)) &&
            (_member == null || e.paidBy == _member) &&
            (_mode == null || e.mode == _mode) &&
            (!_onlyReceipts || e.photo.isNotEmpty) &&
            (query.isEmpty || e.title.toLowerCase().contains(query) || e.note.toLowerCase().contains(query) || e.amount.abs().toStringAsFixed(2).startsWith(query) || e.amount.abs().round().toString() == query))
        .toList();

    switch (_sort) {
      case _Sort.newest:
        list.sort((a, b) => b.day != a.day ? b.day.compareTo(a.day) : b.createdAt.compareTo(a.createdAt));
      case _Sort.oldest:
        list.sort((a, b) => a.day != b.day ? a.day.compareTo(b.day) : a.createdAt.compareTo(b.createdAt));
      case _Sort.highest:
        list.sort((a, b) {
          final cmp = b.amount.abs().compareTo(a.amount.abs());
          return cmp != 0 ? cmp : b.day.compareTo(a.day);
        });
      case _Sort.lowest:
        list.sort((a, b) {
          final cmp = a.amount.abs().compareTo(b.amount.abs());
          return cmp != 0 ? cmp : b.day.compareTo(a.day);
        });
    }

    final groupByDay = _sort == _Sort.newest || _sort == _Sort.oldest;
    final days = <int, List<Expense>>{};
    if (groupByDay) {
      for (final e in list) {
        days.putIfAbsent(e.day, () => []).add(e);
      }
    }

    final spent = app.spentIn(today), previous = app.spentIn(Days.addMonths(today, -1));
    return KPage(
      title: tr('tab_expenses'),
      subtitle: tr('n_expenses', [list.length]),
      actions: [
        RoundIcon(Icons.calendar_month_rounded, onTap: () => open(context, const CalendarScreen())),
        RoundIcon(Icons.filter_list_rounded, filled: filters > 0, onTap: _filter),
      ],
      children: [
        Row(children: [
          Expanded(child: _Tile(tr('this_month'), Fmt.money(spent), context.cs.primary)),
          const SizedBox(width: 12),
          Expanded(child: _Tile(tr('vs_last_month'), previous <= 0 ? tr('no_data_yet') : '${spent <= previous ? '-' : '+'}${((spent - previous).abs() / previous * 100).round()}%', spent <= previous ? good : bad)),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '${tr('search')} · ${tr('search_hint')}',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                  ),
          ),
        ),
        const SizedBox(height: 10),
        // Quick inline Sort & Filter dropdowns
        SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, children: [
            _DropdownPill<_Sort>(
              icon: Icons.swap_vert_rounded,
              label: _sort == _Sort.newest ? tr('sort_by') : _sortLabel(_sort),
              active: _sort != _Sort.newest,
              value: _sort,
              items: [for (final s in _Sort.values) (s, _sortLabel(s))],
              onSelected: (v) => setState(() => _sort = v),
            ),
            const SizedBox(width: 8),
            _DropdownPill<_Range>(
              icon: Icons.date_range_rounded,
              label: _range == _Range.all ? tr('date') : _rangeLabel(_range),
              active: _range != _Range.all,
              value: _range,
              items: [for (final r in _Range.values) (r, tr('range_${r.name}'))],
              onSelected: (v) {
                if (v == _Range.custom) {
                  _pickCustomRange();
                } else {
                  setState(() => _range = v);
                }
              },
            ),
            const SizedBox(width: 8),
            _DropdownPill<_Kind>(
              icon: Icons.sync_alt_rounded,
              label: _kind == _Kind.all ? tr('filter_type') : _kindLabel(_kind),
              active: _kind != _Kind.all,
              value: _kind,
              items: [for (final k in _Kind.values) (k, _kindLabel(k))],
              onSelected: (v) => setState(() => _kind = v),
            ),
            if (app.members.length > 1) ...[
              const SizedBox(width: 8),
              _DropdownPill<int>(
                icon: Icons.person_rounded,
                label: _member == null ? tr('paid_by') : app.memberName(_member!),
                active: _member != null,
                value: _member ?? -1,
                items: [(-1, tr('all')), for (final m in app.members) (m.id, m.name)],
                onSelected: (v) => setState(() => _member = v == -1 ? null : v),
              ),
            ],
            const SizedBox(width: 8),
            _DropdownPill<int>(
              icon: Icons.account_balance_wallet_rounded,
              label: _mode == null ? tr('payment_mode') : _mode!.label,
              active: _mode != null,
              value: _mode == null ? -1 : _mode!.index,
              items: [(-1, tr('all')), for (final m in PaymentMode.values) (m.index, m.label)],
              onSelected: (v) => setState(() => _mode = v == -1 ? null : PaymentMode.values[v]),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, children: [
            Padding(padding: const EdgeInsets.only(right: 8), child: KChip(tr('all'), selected: _category == null && !_onlyReceipts, onTap: () => setState(() { _category = null; _onlyReceipts = false; }))),
            Padding(padding: const EdgeInsets.only(right: 8), child: KChip(tr('has_receipt'), icon: Icons.receipt_long_rounded, selected: _onlyReceipts, onTap: () => setState(() => _onlyReceipts = !_onlyReceipts))),
            for (final c in app.sortedCategories)
              Padding(padding: const EdgeInsets.only(right: 8), child: KChip(c.name, icon: c.icon, color: c.tint, selected: _category == c.key, onTap: () => setState(() => _category = c.key))),
          ]),
        ),
        if (filters > 0 || _category != null || _onlyReceipts || query.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              radius: 18,
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      [
                        if (_sort != _Sort.newest) _sortLabel(_sort),
                        if (_category != null) app.category(_category!).name,
                        if (_onlyReceipts) tr('has_receipt'),
                        if (_kind != _Kind.all) _kindLabel(_kind),
                        if (query.isNotEmpty) '"${_search.text.trim()}"',
                        if (_range != _Range.all) _rangeLabel(_range),
                        if (_member != null) app.memberName(_member!),
                        if (_mode != null) _mode!.label,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${Fmt.ledger(AppState.net(list))} · ${tr('n_expenses', [list.length])}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall!.copyWith(color: context.cs.primary, fontWeight: FontWeight.w700),
                    ),
                  ]),
                ),
                const SizedBox(width: 8),
                Pressable(
                  onTap: () => setState(() {
                    _search.clear();
                    _category = null;
                    _onlyReceipts = false;
                    _sort = _Sort.newest;
                    _kind = _Kind.all;
                    _range = _Range.all;
                    _customRange = null;
                    _member = null;
                    _mode = null;
                  }),
                  child: Pill(tr('clear_filters'), icon: Icon(Icons.close_rounded, size: 14, color: context.cs.primary)),
                ),
              ]),
            ),
          ),
        if (list.isEmpty) EmptyState(art: 'receipt', title: tr('no_expenses_title'), body: tr('no_expenses_body')),
        if (list.isNotEmpty && !groupByDay) ...[
          const SizedBox(height: 14),
          ...() {
            final items = <Widget>[];
            const chunk = 25;
            for (var i = 0; i < list.length; i += chunk) {
              final slice = list.sublist(i, (i + chunk).clamp(0, list.length));
              items.add(
                KCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Column(children: [
                      for (final e in slice) _dismissibleRow(context, app, e, showDate: true),
                    ]),
                  ),
                ),
              );
              if (i + chunk < list.length) {
                items.add(InlineAdBanner(key: ValueKey('exp_flat_ad_$i')));
              }
            }
            return items;
          }(),
        ],
        if (list.isNotEmpty && groupByDay)
          ...() {
            final items = <Widget>[];
            var seen = 0;
            var nextAdAt = 25;
            for (final day in days.entries) {
              items.add(
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                  child: Row(children: [
                    Expanded(child: Text(Fmt.relativeDay(Days.fromKey(day.key)), style: context.tt.labelMedium)),
                    Text(Fmt.ledger(AppState.net(day.value)), style: context.tt.labelMedium),
                  ]),
                ),
              );
              items.add(
                KCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Column(children: [
                      for (final e in day.value) _dismissibleRow(context, app, e),
                    ]),
                  ),
                ),
              );
              seen += day.value.length;
              if (seen >= nextAdAt) {
                items.add(InlineAdBanner(key: ValueKey('exp_ad_$nextAdAt')));
                while (nextAdAt <= seen) {
                  nextAdAt += 25;
                }
              }
            }
            return items;
          }(),
      ],
    );
  }
}

class _DropdownPill<T> extends StatelessWidget {
  const _DropdownPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.value,
    required this.items,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final bool active;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;

  Future<void> _openSheet(BuildContext context) async {
    final picked = await showKSheet<T>(
      context,
      title: label,
      builder: (sheet) => Column(children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pressable(
              scale: 0.98,
              onTap: () => Navigator.of(sheet).pop(item.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: item.$1 == value ? sheet.cs.primary.withValues(alpha: sheet.isDark ? 0.22 : 0.12) : sheet.cs.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      item.$2,
                      style: sheet.tt.titleSmall!.copyWith(
                        fontWeight: item.$1 == value ? FontWeight.w700 : FontWeight.w600,
                        color: item.$1 == value ? sheet.cs.primary : sheet.cs.onSurface,
                      ),
                    ),
                  ),
                  if (item.$1 == value) Icon(Icons.check_circle_rounded, size: 20, color: sheet.cs.primary),
                ]),
              ),
            ),
          ),
      ]),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final fg = active ? Colors.white : cs.onSurface;
    return Pressable(
      scale: 0.94,
      onTap: () => _openSheet(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? cs.primary : cs.surfaceContainerHighest.withValues(alpha: context.isDark ? 0.72 : 0.85),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: active ? Colors.white : cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
          const SizedBox(width: 3),
          Icon(Icons.expand_more_rounded, size: 16, color: active ? Colors.white.withValues(alpha: 0.9) : cs.onSurfaceVariant),
        ]),
      ),
    );
  }
}

/// The coloured strip revealed while an expense row is swiped.
class _SwipeAction extends StatelessWidget {
  const _SwipeAction(this.icon, this.colour, this.alignment);
  final IconData icon;
  final Color colour;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Container(color: colour, alignment: alignment, padding: const EdgeInsets.symmetric(horizontal: 22), child: Icon(icon, color: Colors.white));
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.colour);
  final String label;
  final String value;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: context.tt.labelSmall),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: context.tt.titleLarge!.copyWith(color: colour))),
      ]),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = Days.monthStart(Days.today());
  DateTime? _picked = Days.today();

  void _shift(int by) {
    final next = Days.addMonths(_month, by);
    if (next.isAfter(Days.today())) return;
    setState(() {
      _month = next;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = context.cs;
    final today = Days.today();
    final budget = app.settings.monthlyBudget;
    final daily = budget > 0 ? budget / Days.inMonth(_month) : 0.0;
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final lead = (_month.weekday % 7 - firstWeekday + 7) % 7;
    final cells = lead + Days.inMonth(_month);
    final picked = _picked == null ? <Expense>[] : app.onDay(_picked!);
    return KPage(
      title: tr('calendar'),
      children: [
        KCard(
          child: Column(children: [
            Row(children: [
              RoundIcon(Icons.chevron_left_rounded, onTap: () => _shift(-1)),
              Expanded(child: Text(Fmt.monthYear(_month), textAlign: TextAlign.center, style: context.tt.titleLarge)),
              RoundIcon(Icons.chevron_right_rounded, onTap: () => _shift(1)),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < 7; i++) Expanded(child: Text(Fmt.date(DateTime(2024, 1, 7 + firstWeekday + i), 'E').substring(0, 1), textAlign: TextAlign.center, style: context.tt.labelSmall)),
            ]),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.82,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              children: [
                for (var i = 0; i < cells; i++)
                  if (i < lead)
                    const SizedBox()
                  else
                    Builder(builder: (_) {
                      final d = DateTime(_month.year, _month.month, i - lead + 1);
                      final future = d.isAfter(today);
                      final total = AppState.net(app.onDay(d));
                      final has = app.onDay(d).isNotEmpty;
                      final over = daily > 0 && total > daily;
                      final tint = !has || daily <= 0 ? cs.surfaceContainerHighest : (over ? bad : good).withValues(alpha: 0.18);
                      final on = _picked == d;
                      return Pressable(
                        scale: 0.88,
                        onTap: future ? null : () => setState(() => _picked = d),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(color: on ? cs.primary : tint, borderRadius: BorderRadius.circular(12), border: d == today && !on ? Border.all(color: cs.primary, width: 1.6) : null),
                          child: Opacity(
                            opacity: future ? 0.35 : 1,
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? Colors.white : cs.onSurface)),
                              if (has) FittedBox(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Text(Fmt.compact(total), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: on ? Colors.white : total < 0 ? good : over ? bad : cs.onSurfaceVariant)))),
                            ]),
                          ),
                        ),
                      );
                    }),
              ],
            ),
            const SizedBox(height: 12),
            Text(budget > 0 ? tr('avg_daily_budget', [Fmt.money(daily)]) : tr('calendar_no_budget'), textAlign: TextAlign.center, style: context.tt.bodySmall),
            if (budget > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Pill(tr('within_budget'), color: good), const SizedBox(width: 8), Pill(tr('over_budget'), color: bad)]),
              ),
          ]),
        ),
        if (_picked != null) ...[
          SectionTitle('${Fmt.relativeDay(_picked!)} · ${Fmt.ledger(AppState.net(picked))}'),
          if (picked.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(tr('calendar_quiet_day'), style: context.tt.bodyMedium)),
          if (picked.isNotEmpty) KCard(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), child: Column(children: [for (final e in picked) ExpenseTile(e)])),
        ],
      ],
    );
  }
}

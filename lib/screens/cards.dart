import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/catalogs.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../ui/avatar.dart';
import '../ui/effects.dart';
import '../ui/glyphs.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

enum CardDeco { none, bubbles, stripes, stars, rings }

/// One way to dress a shared card: its background and pattern, where the header sits, and the panel's shape.
class CardStyle {
  const CardStyle(this.colors, this.deco, {this.centered = false, this.panelRadius = 22, this.panelColor = 0xFFFFFFFF, this.panelBorder});

  /// Background gradient; null follows the app theme.
  final List<int>? colors;
  final CardDeco deco;
  final bool centered;
  final double panelRadius;
  final int panelColor;
  final int? panelBorder;

  Gradient gradient(BuildContext context) {
    final own = colors;
    return own == null ? context.heroGradient : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [for (final c in own) Color(c)]);
  }
}

const cardLooks = <CardStyle>[
  CardStyle(null, CardDeco.none),
  CardStyle([0xFFF97316, 0xFFDB2777], CardDeco.bubbles, centered: true, panelRadius: 34),
  CardStyle([0xFF059669, 0xFF0E7490], CardDeco.stripes, panelRadius: 8),
  CardStyle([0xFF1E1B4B, 0xFF7C3AED], CardDeco.stars, centered: true, panelColor: 0xFFF3EEFF, panelBorder: 0xFFF5C451),
  CardStyle([0xFF111827, 0xFF374151], CardDeco.rings, panelRadius: 14, panelBorder: 0xFF9CA3AF),
];

/// Tells the cards below it which of [cardLooks] to wear.
class CardLook extends InheritedWidget {
  const CardLook({super.key, required this.index, required super.child});
  final int index;

  static CardStyle of(BuildContext context) => cardLooks[context.dependOnInheritedWidgetOfExactType<CardLook>()?.index ?? 0];

  @override
  bool updateShouldNotify(CardLook oldWidget) => oldWidget.index != index;
}

/// A shared card's background: the look's gradient with its pattern painted over it.
class CardBackdrop extends StatelessWidget {
  const CardBackdrop({super.key, required this.padding, required this.child});
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = CardLook.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: style.gradient(context)),
        child: CustomPaint(painter: _DecoPainter(style.deco), child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class _DecoPainter extends CustomPainter {
  const _DecoPainter(this.deco);
  final CardDeco deco;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (deco) {
      case CardDeco.none:
        break;
      case CardDeco.bubbles:
        final fill = Paint()..color = Colors.white.withValues(alpha: 0.12);
        for (final (x, y, r) in const [(0.92, 0.06, 0.30), (0.04, 0.96, 0.36), (0.80, 0.78, 0.12), (0.12, 0.20, 0.07)]) {
          canvas.drawCircle(Offset(w * x, h * y), w * r, fill);
        }
      case CardDeco.stripes:
        final band = Paint()
          ..color = Colors.white.withValues(alpha: 0.07)
          ..strokeWidth = 16;
        for (var x = -h; x < w; x += 44) {
          canvas.drawLine(Offset(x, 0), Offset(x + h, h), band);
        }
      case CardDeco.stars:
        for (var i = 0; i < 46; i++) {
          canvas.drawCircle(Offset(w * (i * 37 % 100) / 100, h * (i * 61 % 100) / 100), 0.9 + i % 3 * 0.7, Paint()..color = Colors.white.withValues(alpha: 0.25 + i % 4 * 0.12));
        }
      case CardDeco.rings:
        final line = Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        for (final r in const [0.22, 0.38, 0.54, 0.70]) {
          canvas.drawCircle(Offset(w, 0), w * r, line);
        }
    }
  }

  @override
  bool shouldRepaint(_DecoPainter oldDelegate) => oldDelegate.deco != deco;
}

/// The frame every shared image uses: the look's backdrop, the mark and name on top, the tagline at the bottom.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = [
      ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/brand/icon.png', width: 30, height: 30)),
      const SizedBox(width: 8),
      const Text('Gharcha', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 17, color: Colors.white)),
    ];
    return AspectRatio(
      aspectRatio: 1080 / 1350,
      child: CardBackdrop(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (CardLook.of(context).centered) ...[
            Row(mainAxisAlignment: MainAxisAlignment.center, children: brand),
            const SizedBox(height: 8),
            Center(child: Pill(label, onDark: true)),
          ] else
            Row(children: [...brand, const SizedBox(width: 10), Expanded(child: Align(alignment: Alignment.centerRight, child: Pill(label, onDark: true)))]),
          const SizedBox(height: 14),
          Expanded(child: child),
          const SizedBox(height: 12),
          Text(tr('tagline'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// The panel most cards put their details on; its shape and edge follow the look.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = CardLook.of(context);
    final border = style.panelBorder;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Color(style.panelColor), borderRadius: BorderRadius.circular(style.panelRadius), border: border == null ? null : Border.all(color: Color(border), width: 2.5), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))]),
      child: _Fit(child: DefaultTextStyle.merge(style: const TextStyle(color: Color(0xFF1D1517)), child: child)),
    );
  }
}

/// Centres [child] at the full width and shrinks it when it is taller than the space, so nothing spills out of a card.
class _Fit extends StatelessWidget {
  const _Fit({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: box.maxWidth, child: child))));
  }
}

const _ink = Color(0xFF1D1517);
const _muted = Color(0xFF6E6064);

/// "A owes B" for one payment of a group's settle-up plan.
class ReminderCard extends StatelessWidget {
  const ReminderCard(this.group, this.transfer, {super.key});
  final Group group;
  final Transfer transfer;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final from = app.member(transfer.fromId), to = app.member(transfer.toId);
    return ShareCard(
      label: tr('settle_up'),
      child: _Panel(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (from != null) AvatarView(from.avatar.copyWith(mood: Mood.worried), size: 78),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.arrow_forward_rounded, color: _muted, size: 26)),
            if (to != null) AvatarView(to.avatar.copyWith(mood: Mood.happy), size: 78),
          ]),
          const SizedBox(height: 16),
          Text(tr('card_owes', [transfer.fromName, transfer.toName]), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w500, fontSize: 16, color: _muted)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(Fmt.money(transfer.amount), style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 46, color: _ink))),
          const SizedBox(height: 12),
          Row(mainAxisSize: MainAxisSize.min, children: [
            groupSticker(group.icon, size: 30),
            const SizedBox(width: 8),
            Flexible(child: Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _ink))),
          ]),
          if ((to?.upiId ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFFF4EEF0), borderRadius: BorderRadius.circular(12)),
              child: Text('UPI · ${to!.upiId}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _ink)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A reminder for money lent to someone outside the groups.
class LoanCard extends StatelessWidget {
  const LoanCard(this.loan, {super.key});
  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final due = loan.dueDay;
    return ShareCard(
      label: tr('remind'),
      child: _Panel(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Sticker('friends', size: 84),
          const SizedBox(height: 16),
          Text(tr('loan_card_title', [loan.person]), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w500, fontSize: 16, color: _ink)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(Fmt.money(loan.amount.abs()), style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 46, color: _ink))),
          const SizedBox(height: 10),
          Text(
            [tr('loan_card_since', [Fmt.date(Days.fromKey(loan.day), 'd MMM yyyy')]), if (due != null) tr('loan_card_due', [Fmt.date(Days.fromKey(due), 'd MMM yyyy')])].join('\n'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _muted),
          ),
        ]),
      ),
    );
  }
}

/// A group's total and where every member stands.
class GroupCard extends StatelessWidget {
  const GroupCard(this.group, {super.key});
  final Group group;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final balances = app.balances(group);
    return ShareCard(
      label: tr('balances'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          groupSticker(group.icon, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 19, color: Colors.white)),
              Text('${tr('total_shared')} · ${Fmt.money(max(AppState.net(app.groupExpenses(group)), 0.0))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Expanded(
          child: _Panel(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final b in balances.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    if (app.member(b.memberId) != null) AvatarView(app.member(b.memberId)!.avatar, size: 32, ring: false),
                    const SizedBox(width: 10),
                    Expanded(child: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _ink))),
                    const SizedBox(width: 10),
                    Text(
                      b.net.abs() < 0.005 ? tr('settled') : b.net > 0 ? tr('gets_amount', [Fmt.money(b.net)]) : tr('owes_amount', [Fmt.money(-b.net)]),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: b.net.abs() < 0.005 ? _muted : b.net > 0 ? good : bad),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// One expense as a receipt.
class ReceiptCard extends StatelessWidget {
  const ReceiptCard(this.expense, {super.key});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cat = app.category(expense.category);
    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Text(label, maxLines: 1, style: const TextStyle(color: _muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 12),
            Expanded(child: Text(value, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w700))),
          ]),
        );
    return ShareCard(
      label: expense.isCredit ? tr('kind_credit') : tr('kind_expense'),
      child: _Panel(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconTile(cat.icon, color: cat.tint, size: 56),
          const SizedBox(height: 12),
          Text(expense.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 18, color: _ink)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(Fmt.ledger(expense.amount), style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 42, color: expense.isCredit ? good : _ink))),
          const SizedBox(height: 8),
          const Divider(color: Color(0x22000000)),
          line(tr('date'), Fmt.date(expense.date, 'd MMM yyyy')),
          line(tr('category'), cat.name),
          line(tr('paid_by'), app.memberName(expense.paidBy)),
          line(tr('payment_mode'), expense.mode.label),
          if (expense.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(expense.note, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 12.5))),
        ]),
      ),
    );
  }
}

/// A badge that was earned, to show off.
class BadgeCard extends StatelessWidget {
  const BadgeCard(this.badge, {super.key});
  final BadgeDef badge;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ShareCard(
      label: tr('toast_streak', [app.streak]),
      child: _Fit(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
        Medal(badge.id, size: 150),
        const SizedBox(height: 14),
        Text(tr('card_badge', [app.me?.name ?? '']), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(badge.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 26, color: Colors.white, height: 1.15)),
        const SizedBox(height: 8),
        Text(badge.description, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13.5, height: 1.35)),
        ]),
      ),
    );
  }
}

/// A finished month at a glance: spent, saved, the biggest category and the change from the month before.
class MonthCard extends StatelessWidget {
  const MonthCard(this.month, {super.key});
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final spent = app.spentIn(month), before = app.spentIn(Days.addMonths(month, -1));
    final income = app.settings.monthlyIncome;
    final top = app.byCategory(app.inMonth(month)).firstOrNull;
    Widget fact(IconData icon, String label, String value, {String? subtitle, Color? colour}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Icon(icon, size: 20, color: _muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w600)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Text(value, maxLines: 1, style: TextStyle(color: colour ?? _ink, fontSize: 14.5, fontWeight: FontWeight.w800)),
          ]),
        );
    return ShareCard(
      label: Fmt.monthYear(month),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('spent_in', [Fmt.monthYear(month)]), style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Fmt.money(spent), style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 44, color: Colors.white))),
        const SizedBox(height: 10),
        Expanded(
          child: _Panel(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              fact(Icons.receipt_long_rounded, tr('recap_entries'), '${app.inMonth(month).length}'),
              if (before > 0) fact(spent <= before ? Icons.trending_down_rounded : Icons.trending_up_rounded, tr('vs_last_month'), '${spent <= before ? '-' : '+'}${((spent - before).abs() / before * 100).round()}%', colour: spent <= before ? good : bad),
              if (top != null) fact(top.key.icon, tr('recap_top'), Fmt.money(top.value), subtitle: top.key.name),
              if (income > 0) fact(Icons.savings_rounded, tr('recap_saved'), spent > income ? '-${Fmt.money(spent - income)}' : Fmt.money(income - spent), colour: spent > income ? bad : good),
              fact(streakIconFor(app.activeFestivalPack), tr('stat_streak'), '${app.streak}'),
            ]),
          ),
        ),
      ]),
    );
  }
}

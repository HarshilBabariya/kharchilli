import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class PoliciesScreen extends StatelessWidget {
  const PoliciesScreen({super.key});

  static const _types = [
    ('term', 'policy_type_term', Icons.shield_rounded, Color(0xFF039BE5)),
    ('life', 'policy_type_life', Icons.favorite_rounded, Color(0xFFE53935)),
    ('health', 'policy_type_health', Icons.local_hospital_rounded, Color(0xFF22A861)),
    ('other', 'policy_type_other', Icons.description_rounded, Color(0xFF7C4DFF)),
  ];

  static const _frequencies = [
    ('yearly', 'policy_freq_yearly'),
    ('halfYearly', 'policy_freq_half_yearly'),
    ('quarterly', 'policy_freq_quarterly'),
    ('monthly', 'policy_freq_monthly'),
  ];

  static (String, IconData, Color) _typeMeta(String key) {
    final m = _types.where((t) => t.$1 == key).firstOrNull ?? _types.first;
    return (tr(m.$2), m.$3, m.$4);
  }

  static String _freqLabel(String key) => tr((_frequencies.where((f) => f.$1 == key).firstOrNull ?? _frequencies.first).$2);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final totalCover = app.policies.fold(0.0, (s, p) => s + p.coverAmount);
    final totalPaid = app.policies.fold(0.0, (s, p) => s + p.totalPaid);
    final totalRemaining = app.policies.fold(0.0, (s, p) => s + p.remainingAmount);

    return KPage(
      title: tr('policies'),
      subtitle: tr('policies_count', [app.policies.length]),
      bottom: KButton(tr('policy_add'), icon: Icons.add_rounded, onTap: () => _editPolicy(context, null)),
      children: [
        KCard(
          gradient: context.heroGradient,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('policy_total_cover'), style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontWeight: FontWeight.w600)),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountUp(totalCover, style: context.tt.displaySmall!.copyWith(color: Colors.white))),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('policy_paid_so_far'), style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 12)),
                  Text(Fmt.money(totalPaid), style: context.tt.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('policy_remaining'), style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 12)),
                  Text(Fmt.money(totalRemaining), style: context.tt.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        if (app.policies.isEmpty)
          EmptyState(art: 'lock', title: tr('policies_empty_title'), body: tr('policies_empty_body'))
        else
          for (final p in app.policies)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PolicyCard(
                policy: p,
                onTap: () => _openDetail(context, p),
              ),
            ),
      ],
    );
  }

  void _openDetail(BuildContext context, Policy policy) {
    showKSheet<void>(
      context,
      title: policy.name,
      builder: (sheet) {
        final app = AppScope.of(sheet);
        final p = app.policies.where((x) => x.id == policy.id).firstOrNull ?? policy;
        final (typeName, typeIcon, typeColor) = _typeMeta(p.type);
        Widget metaRow(String label, String value) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Text(label, style: sheet.tt.bodySmall),
                const SizedBox(width: 12),
                Expanded(child: Text(value, textAlign: TextAlign.end, style: sheet.tt.titleSmall)),
              ]),
            );

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            Pill(typeName, color: typeColor, icon: Icon(typeIcon, size: 13, color: typeColor)),
            if (p.coverAmount > 0) Pill('${tr('policy_cover')}: ${Fmt.money(p.coverAmount)}', color: good),
            if (p.reminderEnabled) Pill(tr('policy_reminder_on'), color: const Color(0xFFFB8C00), icon: const Icon(Icons.notifications_active_rounded, size: 13, color: Color(0xFFFB8C00))),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Text(
                tr('policy_installments_progress', [p.paidCount, p.totalInstallments]),
                style: sheet.tt.titleSmall!.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(tr('policy_installments_left', [p.remainingCount]), style: sheet.tt.labelMedium!.copyWith(color: sheet.cs.primary)),
          ]),
          const SizedBox(height: 8),
          KProgress(p.progress, color: typeColor, height: 9),
          const SizedBox(height: 12),
          if (p.insurer.isNotEmpty) metaRow(tr('policy_insurer'), p.insurer),
          if (p.policyNumber.isNotEmpty) metaRow(tr('policy_number'), p.policyNumber),
          metaRow(tr('policy_premium'), '${Fmt.money(p.premium)} · ${_freqLabel(p.frequency)}'),
          metaRow(tr('policy_start_date'), Fmt.date(Days.fromKey(p.startDay), 'd MMM yyyy')),
          if (p.coverTill.isNotEmpty) metaRow(tr('policy_cover_till'), p.coverTill),
          if (p.nominees.isNotEmpty) metaRow(tr('policy_nominees'), p.nominees),
          metaRow(tr('policy_paid_so_far'), Fmt.money(p.totalPaid)),
          metaRow(tr('policy_total_payable'), Fmt.money(p.totalPayable)),
          metaRow(tr('policy_remaining'), Fmt.money(p.remainingAmount)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: KButton(
                tr('policy_log_payment'),
                icon: Icons.payments_rounded,
                onTap: () => _logPayment(sheet, p),
              ),
            ),
            const SizedBox(width: 10),
            RoundIcon(Icons.edit_rounded, onTap: () {
              Navigator.of(sheet).pop();
              _editPolicy(context, p);
            }),
          ]),
          if (p.payments.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(tr('policy_payment_history'), style: sheet.tt.labelMedium),
            const SizedBox(height: 6),
            for (final pay in p.payments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  const IconTile(Icons.check_circle_rounded, color: good, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(pay.note.isNotEmpty ? pay.note : tr('policy_installment_paid'), maxLines: 1, overflow: TextOverflow.ellipsis, style: sheet.tt.titleSmall),
                      Text(Fmt.date(Days.fromKey(pay.day), 'd MMM yyyy'), style: sheet.tt.bodySmall),
                    ]),
                  ),
                  Text(Fmt.money(pay.amount), style: sheet.tt.titleSmall!.copyWith(color: good, fontWeight: FontWeight.w700)),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => app.deletePolicyPayment(p, pay),
                  ),
                ]),
              ),
          ],
          const SizedBox(height: 10),
          KButton(tr('policy_delete'), tonal: true, danger: true, onTap: () async {
            final nav = Navigator.of(sheet);
            if (await confirm(sheet, title: tr('policy_delete_q', [p.name]), body: tr('policy_delete_body'), action: tr('delete'))) {
              nav.pop();
              await app.deletePolicy(p);
            }
          }),
        ]);
      },
    );
  }

  Future<void> _logPayment(BuildContext context, Policy p) async {
    final app = AppScope.read(context);
    final startAmt = Fmt.number(p.premium).replaceAll(',', '');
    final amtCtrl = TextEditingController(text: startAmt)..selection = TextSelection.collapsed(offset: startAmt.length);
    final amtFocus = FocusNode();
    final noteCtrl = TextEditingController();
    var pickedDay = Days.today();
    var logExpense = true;
    var showKeypad = true;
    try {
      final saved = await showKSheet<bool>(
        context,
        title: tr('policy_log_payment'),
        pinned: true,
        builder: (sheet) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final parsed = double.tryParse(amtCtrl.text) ?? 0;
            return KSheetForm(
              body: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text(Fmt.symbol, style: ctx.tt.displaySmall!.copyWith(fontSize: 32, color: ctx.cs.onSurfaceVariant)),
                    const SizedBox(width: 4),
                    IntrinsicWidth(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 44, maxWidth: 240),
                        child: TextField(
                          controller: amtCtrl,
                          focusNode: amtFocus,
                          readOnly: true,
                          showCursor: true,
                          keyboardType: TextInputType.none,
                          textAlign: TextAlign.center,
                          cursorColor: ctx.cs.primary,
                          onTap: () => setSheet(() => showKeypad = true),
                          style: ctx.tt.displaySmall!.copyWith(color: ctx.cs.onSurface),
                          decoration: const InputDecoration(border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, isDense: true, contentPadding: EdgeInsets.zero),
                        ),
                      ),
                    ),
                  ]),
                ),
                if (showKeypad) ...[
                  AmountKeypad(controller: amtCtrl, focusNode: amtFocus, onChanged: (_) => setSheet(() {})),
                  const SizedBox(height: 10),
                ],
                NavRow(
                  icon: Icons.calendar_month_rounded,
                  color: const Color(0xFF039BE5),
                  title: tr('date'),
                  subtitle: Fmt.relativeDay(pickedDay),
                  onTap: () async {
                    FocusScope.of(ctx).unfocus();
                    final d = await showDatePicker(context: ctx, initialDate: pickedDay, firstDate: DateTime(2000), lastDate: DateTime(Days.today().year + 2));
                    if (d != null) setSheet(() => pickedDay = Days.of(d));
                  },
                ),
                NavRow(
                  icon: Icons.receipt_long_rounded,
                  color: good,
                  title: tr('policy_also_log_expense'),
                  trailing: KSwitch(value: logExpense, onChanged: (v) => setSheet(() => logExpense = v)),
                ),
                const SizedBox(height: 8),
                KField(
                  controller: noteCtrl,
                  label: tr('note'),
                  hint: tr('note_hint'),
                  onTap: () => setSheet(() => showKeypad = false),
                  onChanged: (_) => setSheet(() {}),
                ),
              ],
              actions: [
                KButton(
                  tr('save'),
                  icon: Icons.check_rounded,
                  onTap: parsed > 0
                      ? () async {
                          HapticFeedback.mediumImpact();
                          await app.addPolicyPayment(p, amount: parsed, date: pickedDay, note: noteCtrl.text, logExpense: logExpense);
                          if (sheet.mounted) Navigator.of(sheet).pop(true);
                        }
                      : null,
                ),
              ],
            );
          },
        ),
      );
      if (saved == true && context.mounted) {
        toast(context, tr('policy_payment_saved', [p.name]));
      }
    } finally {
      amtCtrl.dispose();
      amtFocus.dispose();
      noteCtrl.dispose();
    }
  }

  Future<void> _editPolicy(BuildContext context, Policy? existing) async {
    final app = AppScope.read(context);
    final name = TextEditingController(text: existing?.name ?? '');
    final insurer = TextEditingController(text: existing?.insurer ?? '');
    final policyNo = TextEditingController(text: existing?.policyNumber ?? '');
    final cover = TextEditingController(text: existing != null && existing.coverAmount > 0 ? Fmt.number(existing.coverAmount).replaceAll(',', '') : '');
    final premium = TextEditingController(text: existing != null && existing.premium > 0 ? Fmt.number(existing.premium).replaceAll(',', '') : '');
    final installments = TextEditingController(text: existing != null ? '${existing.totalInstallments}' : '15');
    final coverTill = TextEditingController(text: existing?.coverTill ?? '');
    final nominees = TextEditingController(text: existing?.nominees ?? '');
    var type = existing?.type ?? 'term';
    var freq = existing?.frequency ?? 'yearly';
    var startDay = existing != null ? Days.fromKey(existing.startDay) : Days.today();
    var reminderOn = existing?.reminderEnabled ?? true;

    try {
      await showKSheet<void>(
        context,
        title: existing == null ? tr('policy_add') : tr('policy_edit'),
        pinned: true,
        builder: (sheet) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final premVal = double.tryParse(premium.text.trim()) ?? 0;
            final instVal = int.tryParse(installments.text.trim()) ?? 0;
            final canSave = name.text.trim().isNotEmpty && premVal > 0 && instVal > 0;
            return KSheetForm(
              body: [
                Text(tr('policy_type'), style: ctx.tt.labelMedium),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in _types)
                    KChip(tr(t.$2), icon: t.$3, color: t.$4, selected: type == t.$1, onTap: () => setSheet(() => type = t.$1)),
                ]),
                const SizedBox(height: 14),
                KField(controller: name, label: tr('policy_name'), hint: tr('policy_name_hint'), onChanged: (_) => setSheet(() {})),
                const SizedBox(height: 10),
                KField(controller: insurer, label: tr('policy_insurer'), hint: tr('policy_insurer_hint')),
                const SizedBox(height: 10),
                KField(controller: cover, label: tr('policy_cover'), hint: '10000000', number: true),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: KField(controller: premium, label: tr('policy_premium'), hint: '18000', number: true, onChanged: (_) => setSheet(() {}))),
                  const SizedBox(width: 10),
                  Expanded(child: KField(controller: installments, label: tr('policy_total_installments'), hint: '15', number: true, onChanged: (_) => setSheet(() {}))),
                ]),
                const SizedBox(height: 12),
                Text(tr('policy_frequency'), style: ctx.tt.labelMedium),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in _frequencies)
                    KChip(tr(f.$2), selected: freq == f.$1, onTap: () => setSheet(() => freq = f.$1)),
                ]),
                const SizedBox(height: 12),
                NavRow(
                  icon: Icons.calendar_month_rounded,
                  color: const Color(0xFF039BE5),
                  title: tr('policy_start_date'),
                  subtitle: Fmt.date(startDay, 'd MMM yyyy'),
                  onTap: () async {
                    final d = await showDatePicker(context: ctx, initialDate: startDay, firstDate: DateTime(1990), lastDate: DateTime(Days.today().year + 2));
                    if (d != null) setSheet(() => startDay = Days.of(d));
                  },
                ),
                const SizedBox(height: 8),
                KField(controller: coverTill, label: tr('policy_cover_till'), hint: tr('policy_cover_till_hint')),
                const SizedBox(height: 10),
                KField(controller: nominees, label: tr('policy_nominees'), hint: tr('policy_nominees_hint')),
                const SizedBox(height: 10),
                KField(controller: policyNo, label: tr('policy_number'), hint: tr('policy_number_hint')),
                const SizedBox(height: 10),
                NavRow(
                  icon: Icons.notifications_active_rounded,
                  color: const Color(0xFFFB8C00),
                  title: tr('policy_auto_reminder'),
                  subtitle: tr('policy_auto_reminder_sub'),
                  trailing: KSwitch(value: reminderOn, onChanged: (v) => setSheet(() => reminderOn = v)),
                ),
              ],
              actions: [
                KButton(
                  tr('save'),
                  icon: Icons.check_rounded,
                  onTap: canSave
                      ? () async {
                          final nav = Navigator.of(sheet);
                          final p = existing ?? Policy(name: '', premium: 0, startDay: Days.key(startDay));
                          p
                            ..name = name.text
                            ..insurer = insurer.text
                            ..type = type
                            ..policyNumber = policyNo.text
                            ..coverAmount = double.tryParse(cover.text.trim()) ?? 0
                            ..premium = premVal
                            ..frequency = freq
                            ..totalInstallments = instVal
                            ..coverTill = coverTill.text
                            ..startDay = Days.key(startDay)
                            ..nominees = nominees.text
                            ..reminderEnabled = reminderOn;
                          await app.savePolicy(p);
                          nav.pop();
                        }
                      : null,
                ),
              ],
            );
          },
        ),
      );
    } finally {
      name.dispose();
      insurer.dispose();
      policyNo.dispose();
      cover.dispose();
      premium.dispose();
      installments.dispose();
      coverTill.dispose();
      nominees.dispose();
    }
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.policy, required this.onTap});
  final Policy policy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (typeName, typeIcon, typeColor) = PoliciesScreen._typeMeta(policy.type);
    return KCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(typeIcon, color: typeColor, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(policy.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
              Text(
                [if (policy.insurer.isNotEmpty) policy.insurer, typeName, if (policy.coverTill.isNotEmpty) policy.coverTill].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.bodySmall,
              ),
            ]),
          ),
          if (policy.coverAmount > 0) Pill(Fmt.money(policy.coverAmount), color: good),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(tr('policy_installments_progress', [policy.paidCount, policy.totalInstallments]), style: context.tt.labelMedium)),
          Text('${Fmt.money(policy.premium)} / ${PoliciesScreen._freqLabel(policy.frequency)}', style: context.tt.labelMedium!.copyWith(color: context.cs.primary, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        KProgress(policy.progress, color: typeColor, height: 7),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(
              policy.nominees.isNotEmpty ? '${tr('policy_nominees')}: ${policy.nominees}' : tr('policy_remaining_inline', [Fmt.money(policy.remainingAmount)]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.bodySmall,
            ),
          ),
          if (policy.reminderEnabled)
            Icon(Icons.notifications_active_rounded, size: 16, color: const Color(0xFFFB8C00)),
        ]),
      ]),
    );
  }
}

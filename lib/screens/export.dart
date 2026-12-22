import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/parsers.dart';
import '../ui/glyphs.dart';
import '../ui/effects.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'cards.dart';

Future<File> _temp(String name, List<int> bytes) async {
  final file = File('${(await getTemporaryDirectory()).path}/$name');
  return file.writeAsBytes(bytes, flush: true);
}

String _stamp(DateTime? month) => month == null ? 'all' : '${month.year}-${month.month.toString().padLeft(2, '0')}';

Future<void> shareCsv(AppState app, {DateTime? month}) async {
  final file = await _temp('gharcha-${_stamp(month)}.csv', utf8.encode('﻿${app.exportCsv(month: month)}'));
  await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
}

/// A plain PDF written by hand: one Courier table, A4 landscape. Text outside Latin-1 prints as "?" and amounts carry the currency code.
List<int> _pdf(List<String> lines) {
  const perPage = 48;
  String clean(String text) => String.fromCharCodes(text.runes.map((c) => c < 32 || c > 255 ? 63 : c)).replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  final pages = [for (var i = 0; i < lines.length; i += perPage) lines.sublist(i, min(i + perPage, lines.length))];
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${[for (var i = 0; i < pages.length; i++) '${4 + i * 2} 0 R'].join(' ')}] /Count ${pages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>',
  ];
  for (final page in pages) {
    final stream = 'BT /F1 9 Tf 11 TL 30 560 Td\n${page.map((l) => '(${clean(l)}) Tj T*').join('\n')}\nET';
    objects
      ..add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 595] /Resources << /Font << /F1 3 0 R >> >> /Contents ${objects.length + 2} 0 R >>')
      ..add('<< /Length ${stream.length} >>\nstream\n$stream\nendstream');
  }
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return latin1.encode(out.toString());
}

Future<void> sharePdf(AppState app, {DateTime? month}) async {
  final list = (month == null ? [...app.expenses] : app.inMonth(month))..sort((a, b) => a.day.compareTo(b.day));
  String amount(num v) => '${v < 0 ? '+' : ''}${Fmt.currencyCode} ${Fmt.number(v)}';
  String fit(String text, int width) => text.length > width ? '${text.substring(0, width - 1)}~' : text.padRight(width);
  String row(List<String> c) => '${fit(c[0], 11)}${fit(c[1], 42)}${fit(c[2], 20)}${fit(c[3], 7)}${fit(c[4], 18)}${c[5].padLeft(18)}';
  final file = await _temp('gharcha-${_stamp(month)}.pdf', _pdf([
    'Gharcha - ${month == null ? 'All expenses' : Csv.isoDate(month).substring(0, 7)}',
    '${list.length} expenses, total ${amount(AppState.net(list))}',
    '',
    row(['Date', 'Title', 'Category', 'Mode', 'Paid by', 'Amount']),
    '-' * 116,
    for (final e in list) row([Csv.isoDate(e.date), e.title, app.category(e.category).name, e.mode.name.toUpperCase(), app.memberName(e.paidBy), amount(e.amount)]),
  ]));
  await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf')]);
}

Future<void> importCsvFile(BuildContext context) async {
  final app = AppScope.read(context);
  final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv'], withData: true);
  final bytes = picked?.files.single.bytes;
  if (bytes == null || !context.mounted) return;
  final result = await app.importCsv(utf8.decode(bytes, allowMalformed: true));
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(result == null ? tr('import_failed') : tr('import_done')),
      content: Text(result == null ? tr('import_failed_body') : tr('import_summary', [result.added, result.duplicates, result.invalid])),
      actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: Text(tr('ok')))],
    ),
  );
}

/// Previews [card] and shares it as an image named [file], with [text] as the caption.
Future<void> shareCard(BuildContext context, Widget card, {required String file, required String text}) =>
    showDialog<void>(context: context, barrierColor: Colors.black.withValues(alpha: 0.82), builder: (_) => _SharePreview(card: card, file: file, text: text));

/// The card as it will be sent, with a row of backgrounds to pick from; swiping the card steps through them too.
class _SharePreview extends StatefulWidget {
  const _SharePreview({required this.card, required this.file, required this.text});
  final Widget card;
  final String file;
  final String text;

  @override
  State<_SharePreview> createState() => _SharePreviewState();
}

class _SharePreviewState extends State<_SharePreview> {
  final _boundary = GlobalKey();
  late int _look = (AppScope.read(context).settings.cardLooks[widget.file] ?? 0) % cardLooks.length;

  void _pick(int look) {
    setState(() => _look = look % cardLooks.length);
    AppScope.read(context).setCardLook(widget.file, _look);
  }

  Future<void> _share() async {
    final render = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final png = await _temp('${widget.file}.png', data!.buffer.asUint8List());
    await Share.shareXFiles([XFile(png.path, mimeType: 'image/png')], text: widget.text);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: GestureDetector(
            onHorizontalDragEnd: (drag) {
              final speed = drag.primaryVelocity ?? 0;
              if (speed != 0) _pick(_look + (speed < 0 ? 1 : -1));
            },
            child: RepaintBoundary(key: _boundary, child: CardLook(index: _look, child: widget.card)),
          ),
        ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < cardLooks.length; i++)
            Pressable(
              onTap: () => _pick(i),
              child: Container(
                width: 38,
                height: 38,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: cardLooks[i].gradient(context), border: Border.all(color: Colors.white, width: i == _look ? 3.5 : 1.2)),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        KButton(tr('share'), icon: Icons.ios_share_rounded, onTap: _share),
      ]),
    );
  }
}

Future<void> shareWeeklyCard(BuildContext context) => shareCard(context, const _WeeklyCard(), file: 'gharcha-week', text: tr('weekly_card_footer'));

Future<void> shareBackup(AppState app) async {
  final now = DateTime.now();
  final file = await _temp('gharcha-backup-${Csv.isoDate(now)}.json', utf8.encode(await app.exportBackup()));
  await Share.shareXFiles([XFile(file.path, mimeType: 'application/json')]);
  await app.markBackupDone();
}

Future<void> restoreBackupFile(BuildContext context) async {
  final app = AppScope.read(context);
  if (!await confirm(context, title: tr('restore_q'), body: tr('restore_body'), action: tr('restore'))) return;
  final picked = await FilePicker.platform.pickFiles(withData: true);
  final bytes = picked?.files.single.bytes;
  if (bytes == null) return;
  final ok = await app.restoreBackup(utf8.decode(bytes, allowMalformed: true));
  if (context.mounted) toast(context, ok ? tr('restore_done') : tr('restore_failed'));
}

class _WeeklyCard extends StatelessWidget {
  const _WeeklyCard();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final today = Days.today();
    final week = app.between(DateTime(today.year, today.month, today.day - 6), today);
    final before = app.between(DateTime(today.year, today.month, today.day - 13), DateTime(today.year, today.month, today.day - 7));
    final total = max(AppState.net(week), 0.0), last = max(AppState.net(before), 0.0);
    final top = app.byCategory(week).take(3).toList();
    final payers = app.byPayer(week);
    final change = last <= 0 ? null : ((total - last) / last * 100).round();
    const white = Colors.white;
    return AspectRatio(
      aspectRatio: 1080 / 1350,
      child: CardBackdrop(
        padding: const EdgeInsets.all(22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('weekly_card_title'), style: context.tt.titleLarge!.copyWith(color: white)),
          const Spacer(),
          Text(tr('weekly_card_spent'), style: TextStyle(color: white.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
          FittedBox(child: Text(Fmt.money(total), style: context.tt.displaySmall!.copyWith(color: white, fontSize: 48))),
          if (change != null) Pill(tr(change <= 0 ? 'weekly_card_less' : 'weekly_card_more', [change.abs()]), onDark: true),
          const Spacer(),
          if (top.isNotEmpty) Text(tr('weekly_card_top'), style: TextStyle(color: white.withValues(alpha: 0.8), fontWeight: FontWeight.w600, fontSize: 12)),
          for (final c in top)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(children: [
                Row(children: [Expanded(child: Text(c.key.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontWeight: FontWeight.w600))), const SizedBox(width: 10), Text(Fmt.money(c.value), style: const TextStyle(color: white, fontWeight: FontWeight.w700))]),
                const SizedBox(height: 4),
                KProgress(c.value / top.first.value, color: white, track: white.withValues(alpha: 0.2), height: 6),
              ]),
            ),
          if (payers.length > 1) ...[
            const SizedBox(height: 12),
            Text('${tr('weekly_card_who')}: ${payers.map((p) => '${p.key.name} ${Fmt.money(p.value)}').join(' · ')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: white.withValues(alpha: 0.9), fontSize: 12)),
          ],
          const Spacer(),
          Row(children: [
            Pill('${app.streak}', onDark: true, icon: Icon(streakIconFor(app.activeFestivalPack), size: 15, color: Colors.white)),
            const SizedBox(width: 8),
            Pill(Fmt.number(app.settings.points), onDark: true, icon: const Coin(size: 15)),
          ]),
          const SizedBox(height: 8),
          Text(tr('weekly_card_footer'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: white.withValues(alpha: 0.8), fontSize: 11)),
        ]),
      ),
    );
  }
}

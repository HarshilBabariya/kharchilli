import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/catalogs.dart';
import '../core/l10n.dart';
import '../ui/effects.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'capture.dart';

/// Developer & QA test panel included only in the dedicated test build (--dart-define=TEST_TOOLS=true).
class TestLabScreen extends StatelessWidget {
  const TestLabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final active = app.debugFestivalOverride;
    return KPage(
      title: 'Test Lab',
      subtitle: 'Festivals, streak icons & capture',
      children: [
        KCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flame(size: 40, lit: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(active == null ? 'Auto (real calendar)' : active.label, style: context.tt.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                  Text('Toggle any festival below to preview its theme, banner, particles & streak icon.', style: context.tt.bodySmall),
                ]),
              ),
            ]),
            if (active != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: KButton(
                    'Play celebration',
                    icon: Icons.celebration_rounded,
                    onTap: () {
                      app.triggerDebugFestivalCelebration();
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                KButton(
                  'Reset',
                  tonal: true,
                  expand: false,
                  onTap: () => app.setDebugFestival(null),
                ),
              ]),
            ],
          ]),
        ),
        const SectionTitle('Festivals'),
        KCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            for (final pack in FestivalPack.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Flame(size: 38, pack: pack, animate: false),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(pack.label, style: context.tt.titleMedium),
                      Text(pack.themeId, style: context.tt.bodySmall),
                    ]),
                  ),
                  KSwitch(
                    value: active == pack,
                    onChanged: (on) => app.setDebugFestival(on ? pack : null),
                  ),
                ]),
              ),
          ]),
        ),
        const SectionTitle('Notification capture'),
        KCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            NavRow(
              icon: Icons.sms_rounded,
              color: const Color(0xFF26A69A),
              title: tr('capture'),
              subtitle: app.captureOn ? tr('capture_on') : tr('capture_off'),
              onTap: () => open(context, const CaptureScreen()),
            ),
            NavRow(
              icon: Icons.bolt_rounded,
              color: const Color(0xFFFFB300),
              title: 'Simulate UPI payment',
              subtitle: 'Adds a sample ₹245 Swiggy Instamart capture to review',
              onTap: () async {
                await app.simulateCapture();
                if (context.mounted) toast(context, 'Added sample payment to review');
              },
            ),
          ]),
        ),
      ],
    );
  }
}

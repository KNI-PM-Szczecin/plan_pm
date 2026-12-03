// Stopka pod planem — krótkie zastrzeżenie z linkiem do oficjalnego planu
// uczelni (wymóg uczelni, 10.2026). Link prowadzi wprost na plan aktywnej
// roli: studenta (`/Plany/PlanyTokow/{programs.flowId}`) albo wykładowcy
// (`/Plany/PlanyProwadzacych/{teachers.personId}`); bez id (wpis sprzed jego
// zapisywania, błąd, brak sieci) — na stronę główną.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/external_links.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/service/backend_service.dart';

const String kOfficialScheduleUrl = 'https://plany.am.szczecin.pl';

Future<void> openOfficialSchedule(BuildContext context) =>
    openExternalLinkOrNotify(context, kOfficialScheduleUrl);

/// Źródło ścieżki planu — atrapa w testach.
@visibleForTesting
Future<String?> Function() activeOfficialPlanPath = () =>
    BackendService().fetchActiveOfficialPlanPath();

/// Adres oficjalnego planu aktywnej roli, a gdy id nie da się ustalić
/// (brak w bazie, błąd, brak odpowiedzi w [timeout]) — strona główna planów.
Future<String> activeOfficialScheduleUrl({
  Duration timeout = const Duration(seconds: 3),
}) async {
  try {
    final path = await activeOfficialPlanPath().timeout(timeout);
    if (path != null) return '$kOfficialScheduleUrl$path';
  } catch (_) {
    // Bez sieci link i tak prowadzi do przeglądarki — strona główna wystarczy.
  }
  return kOfficialScheduleUrl;
}

Future<void> openActiveOfficialSchedule(BuildContext context) async {
  final url = await activeOfficialScheduleUrl();
  if (context.mounted) await openExternalLinkOrNotify(context, url);
}

class OfficialScheduleNote extends StatelessWidget {
  const OfficialScheduleNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final style = AppTextStyle.footnote.copyWith(
      color: AppColor.labelSecondary,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: AppPressable(
        onTap: () => openActiveOfficialSchedule(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        child: Text.rich(
          TextSpan(
            text: '${l10n.noticeFooter} ',
            children: [
              TextSpan(
                text: '↗',
                style: style.copyWith(color: AppColor.primary),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: style,
        ),
      ),
    );
  }
}

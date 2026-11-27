// Etykiety trybu i stopnia studiów do wyświetlenia — wspólne dla ekranu grup
// (podsumowanie planu) i kart szablonów.
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

String studyModeLabel(StudyMode mode, AppLocalizations l10n) =>
    mode == StudyMode.stationary ? l10n.campusButton : l10n.extramuralButton;

/// Stopień z bazy ("inż", "mgr", "lic") jako etykieta.
String degreeLevelLabel(String degreeLevel, AppLocalizations l10n) =>
    switch (degreeLevel) {
      "mgr" => l10n.degreeLevelMasters,
      "lic" => l10n.degreeLevelBachelor,
      _ => l10n.degreeLevelEngineering,
    };

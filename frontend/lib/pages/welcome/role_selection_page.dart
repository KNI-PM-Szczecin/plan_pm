// Wybór roli — lista Student / Wykładowca i przycisk „Dalej". Pierwszy krok
// onboardingu i dodawania szablonu planu ([PlanFlowTarget]); edycja szablonu
// go pomija (rola szablonu jest znana).
// Ścieżka studenta: (onboarding: ustawia tryb) → [InputPage].
// Ścieżka wykładowcy: pobiera listę → [LecturerSelectionPage] →
// [applyLecturerSelection] albo [finishTemplateFlow].
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/api/models/lecturer_item.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/utils/lecturer_flow.dart';
import 'package:plan_pm/global/utils/plan_template_flow.dart';
import 'package:plan_pm/global/widgets/app_bar.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/global/widgets/app_grouped_section.dart';
import 'package:plan_pm/global/widgets/app_hero_icon.dart';
import 'package:plan_pm/global/widgets/app_icon_badge.dart';
import 'package:plan_pm/global/widgets/app_list_row.dart';
import 'package:plan_pm/global/widgets/app_radio_indicator.dart';
import 'package:plan_pm/global/widgets/app_screen_header.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/lecturer/lecturer_selection_page.dart';
import 'package:plan_pm/pages/welcome/input_page.dart';

/// Wybór wykładowcy dla [target]: z ekranu roli i prosto z „Edytuj"
/// szablonu wykładowcy (edycja nie pyta o rolę — tę zmienia się nowym
/// szablonem).
void pushLecturerSelection(
  BuildContext context,
  PlanFlowTarget target,
  List<LecturerItem> lecturers,
) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => LecturerSelectionPage(
        lecturers: lecturers,
        initialSelectionId: switch (target) {
          TemplateTarget(:final editing?) => editing.lecturer?.id,
          _ => null,
        },
        onContinue: (selected) => switch (target) {
          ActivePlanTarget() => applyLecturerSelection(context, selected),
          TemplateTarget() => finishTemplateFlow(
            context,
            target,
            PlanTemplate.lecturer(
              id: '',
              plan: LecturerPlan(
                id: selected.id,
                name: selected.name,
                title: selected.title,
              ),
            ),
          ),
        },
      ),
    ),
  );
}

class RoleSelectionPage extends StatefulWidget {
  const RoleSelectionPage({
    super.key,
    this.target = const ActivePlanTarget(),
  });

  final PlanFlowTarget target;

  @override
  State<RoleSelectionPage> createState() => _RoleSelectionPageState();
}

class _RoleSelectionPageState extends State<RoleSelectionPage> {
  AppMode _selected = AppMode.student;

  /// Trwa pobieranie listy wykładowców — przycisk pokazuje spinner.
  bool _loading = false;

  IconData _iconFor(AppMode mode) =>
      mode == AppMode.student ? LucideIcons.graduationCap : LucideIcons.monitor;

  Color _colorFor(AppMode mode) =>
      mode == AppMode.student ? AppColor.systemBlue : AppColor.systemIndigo;

  Future<void> _continue() async {
    final target = widget.target;
    if (_selected == AppMode.student) {
      // Szablon nie zmienia trybu — ustawienia planu dostaje dopiero
      // gotowy szablon ([finishTemplateFlow]).
      if (target is ActivePlanTarget) {
        await AppModeManager.setMode(AppMode.student);
        sevenDayModeNotifier.value = false;
      }
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => InputPage(target: target)),
      );
      return;
    }

    if (_loading) return;
    setState(() => _loading = true);
    final List<LecturerItem>? lecturers;
    try {
      lecturers = await loadLecturers(context);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (lecturers == null || !mounted) return;
    pushLecturerSelection(context, target, lecturers);
  }

  Widget _roleRow(AppMode mode, String title, String subtitle) {
    final isSelected = _selected == mode;
    return AppListRow(
      title: title,
      subtitle: subtitle,
      selected: isSelected,
      leading: AppIconBadge(
        icon: _iconFor(mode),
        color: _colorFor(mode),
        size: 36,
      ),
      trailing: AppRadioIndicator(selected: isSelected),
      onTap: _loading ? null : () => setState(() => _selected = mode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColor.groupedBackground,
      // W onboardingu nie ma dokąd wracać; w przepływie szablonu wstecz
      // przerywa go bez zmian.
      appBar: widget.target is TemplateTarget
          ? CustomAppBar(backgroundColor: AppColor.groupedBackground)
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppScreenHeader(
                          leading: AppHeroIcon(
                            icon: _iconFor(_selected),
                            color: _colorFor(_selected),
                          ),
                          title: l10n.roleSelectionTitle,
                          subtitle: l10n.roleSelectionSubtitle,
                        ),
                        const SizedBox(height: 32),
                        AppGroupedSection(
                          children: [
                            _roleRow(
                              AppMode.student,
                              l10n.roleStudentButton,
                              l10n.roleStudentSubtitle,
                            ),
                            _roleRow(
                              AppMode.lecturer,
                              l10n.roleLecturerButton,
                              l10n.roleLecturerSubtitle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AppButton(
                  label: l10n.nextButton,
                  isLoading: _loading,
                  onPressed: _continue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

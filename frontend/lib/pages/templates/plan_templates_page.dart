// „Szablony planów" (makiety 9b, 9c): przełączanie między zapisanymi planami.
// Wejście: przycisk „Szablony" nad listą zajęć ([PlanTemplatesButton]).
//
// Karta szablonu: rola, nazwa i podtytuł liczone z danych, grupy jako
// pastylki, „Aktywny" przy bieżącym planie i „Edytuj"; X usuwa (nie ma go,
// gdy został jeden szablon). Tapnięcie karty ją zaznacza, a „Zatwierdź" na
// dole przełącza na zaznaczony szablon i wraca do planu — jak w innych
// ekranach wyboru, gdzie dolny przycisk zatwierdza. „Dodaj szablon" prowadzi
// przez zwykły wybór roli i planu ([RoleSelectionPage] z [TemplateTarget]),
// „Edytuj" pomija wybór roli: student od razu na grupach (wstecz = kierunek),
// wykładowca od razu na liście prowadzących. Po zakończeniu wracamy tu,
// a przerwanie niczego nie zmienia.
//
// „Dodaj szablon" to „+" w pasku i kafelek na końcu listy, nigdy przycisk
// na dole ekranu: tam jest „Zatwierdź", a z przyzwyczajenia wciska się go,
// żeby zatwierdzić wybór.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/api/models/lecturer_item.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/lecturer_flow.dart';
import 'package:plan_pm/global/utils/plan_template_flow.dart';
import 'package:plan_pm/global/utils/routing.dart';
import 'package:plan_pm/global/utils/study_labels.dart';
import 'package:plan_pm/global/widgets/app_bar.dart';
import 'package:plan_pm/global/widgets/app_bottom_actions.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/global/widgets/app_circle_button.dart';
import 'package:plan_pm/global/widgets/app_dialog.dart';
import 'package:plan_pm/global/widgets/app_group_chip.dart';
import 'package:plan_pm/global/widgets/app_grouped_section.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';
import 'package:plan_pm/global/widgets/app_radio_indicator.dart';
import 'package:plan_pm/global/widgets/app_tap_target.dart';
import 'package:plan_pm/global/widgets/back_button.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/welcome/group_selection_page.dart';
import 'package:plan_pm/pages/welcome/input_page.dart';
import 'package:plan_pm/pages/welcome/role_selection_page.dart';
import 'package:plan_pm/service/group_categories.dart';

/// Nazwa szablonu do wyświetlenia: „{kierunek albo specjalizacja} · {rok}.
/// rok" dla studenta, tytuł i nazwisko dla wykładowcy.
String planTemplateName(PlanTemplate template, AppLocalizations l10n) {
  final lecturer = template.lecturer;
  if (lecturer != null) return lecturer.displayName;
  final student = template.student!;
  return l10n.templateStudentName(student.programName, student.year);
}

/// Podtytuł: „{tryb}, {stopień}" dla studenta; wykładowca go nie ma (aplikacja
/// nie zna jego wydziału).
String? planTemplateSubtitle(PlanTemplate template, AppLocalizations l10n) {
  final student = template.student;
  if (student == null) return null;
  return [
    studyModeLabel(student.studyMode, l10n),
    if (student.degreeLevel.isNotEmpty)
      degreeLevelLabel(student.degreeLevel, l10n),
  ].join(", ");
}

class PlanTemplatesPage extends StatefulWidget {
  const PlanTemplatesPage({super.key});

  /// Trasa z nazwą — przepływ dodawania/edycji wraca na nią przez `popUntil`.
  static Route<void> route() => appRoute(
    (_) => const PlanTemplatesPage(),
    settings: const RouteSettings(name: TemplateTarget.listRoute),
  );

  @override
  State<PlanTemplatesPage> createState() => _PlanTemplatesPageState();
}

class _PlanTemplatesPageState extends State<PlanTemplatesPage> {
  /// Zaznaczony szablon; `null` albo usunięty = aktywny.
  String? _selectedId;

  /// Aktywny przy ostatnim zaznaczeniu. Gdy aktywny zmieni się sam (nowy
  /// szablon jest od razu aktywny, usunięcie aktywnego), zaznaczenie wraca
  /// na niego — inaczej „Zatwierdź" przełączyłby z powrotem na stary.
  String? _selectedFrom;

  String? _selected(PlanTemplatesState state) {
    if (_selectedFrom != state.activeId) _selectedId = null;
    final id = _selectedId;
    if (id != null && state.templates.any((t) => t.id == id)) return id;
    return state.activeId;
  }

  /// Przełącza na zaznaczony szablon i od razu wraca do planu — plan
  /// szablonu jest już w bazie, a świeży dociąga się w tle.
  void _confirm(PlanTemplatesState state) {
    final selectedId = _selected(state);
    if (selectedId != null && selectedId != state.activeId) {
      final template = state.templates.firstWhere((t) => t.id == selectedId);
      activatePlanTemplate(context, template);
    }
    Navigator.of(context).pop();
  }

  void _startFlow(BuildContext context, TemplateTarget target) {
    Navigator.push(context, appRoute((_) => RoleSelectionPage(target: target)));
  }

  /// Szablon, dla którego „Edytuj" pobiera listę wykładowców (spinner).
  String? _loadingEditId;

  /// Edycja pomija wybór roli — rola szablonu jest znana. Student ląduje
  /// od razu na grupach, a pod nimi leży wybór kierunku (wstecz = zmiana
  /// kierunku/roku); wykładowca — na liście prowadzących.
  Future<void> _edit(BuildContext context, PlanTemplate template) async {
    final target = TemplateTarget(editing: template);
    final student = template.student;
    if (template.role == AppMode.student && student != null) {
      final navigator = Navigator.of(context);
      navigator.push(appRoute((_) => InputPage(target: target)));
      navigator.push(
        appRoute((_) => GroupSelectionPage(target: target, plan: student)),
      );
      return;
    }
    if (_loadingEditId != null) return;
    setState(() => _loadingEditId = template.id);
    final List<LecturerItem>? lecturers;
    try {
      lecturers = await loadLecturers(context);
    } finally {
      if (mounted) setState(() => _loadingEditId = null);
    }
    if (lecturers == null || !context.mounted) return;
    pushLecturerSelection(context, target, lecturers);
  }

  Future<void> _delete(BuildContext context, PlanTemplate template) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showAppConfirmDialog(
      context: context,
      icon: LucideIcons.trash2,
      iconColor: AppColor.systemRed,
      title: l10n.templateDeleteTitle,
      message: l10n.templateDeleteMessage(planTemplateName(template, l10n)),
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
    );
    if (!confirmed || !context.mounted) return;
    await deletePlanTemplate(context, template);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColor.groupedBackground,
      appBar: CustomAppBar(
        title: l10n.templatesTitle,
        backgroundColor: AppColor.groupedBackground,
        actions: [
          AppNavButton(
            icon: LucideIcons.plus,
            symbol: 'plus',
            label: l10n.templateAdd,
            onPressed: () => _startFlow(context, const TemplateTarget()),
          ),
        ],
      ),
      body: ValueListenableBuilder<PlanTemplatesState>(
        valueListenable: planTemplatesNotifier,
        builder: (context, state, _) {
          final canDelete = state.templates.length > 1;
          final selectedId = _selected(state);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text(
                        l10n.templatesIntro,
                        style: AppTextStyle.subheadline.copyWith(
                          color: AppColor.labelSecondary,
                        ),
                      ),
                    ),
                    for (final template in state.templates)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _TemplateCard(
                          template: template,
                          active: template.id == state.activeId,
                          selected: template.id == selectedId,
                          onSelect: () => setState(() {
                            _selectedId = template.id;
                            _selectedFrom = state.activeId;
                          }),
                          editLoading: template.id == _loadingEditId,
                          onEdit: () => _edit(context, template),
                          onDelete: canDelete
                              ? () => _delete(context, template)
                              : null,
                        ),
                      ),
                    _AddTemplateTile(
                      label: l10n.templateAdd,
                      onTap: () => _startFlow(context, const TemplateTarget()),
                    ),
                  ],
                ),
              ),
              AppBottomActions(
                showDivider: true,
                primary: AppButton(
                  label: l10n.templateConfirm,
                  onPressed: () => _confirm(state),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.active,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
    this.editLoading = false,
  });

  final PlanTemplate template;

  /// Bieżący plan aplikacji — odznaka „Aktywny".
  final bool active;

  /// Zaznaczony do zatwierdzenia — kółko wyboru i obramowanie w akcencie.
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;

  /// „Edytuj" szablonu wykładowcy pobiera listę prowadzących — spinner.
  final bool editLoading;

  /// `null` = ostatni szablon, X nie jest pokazywany.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final subtitle = planTemplateSubtitle(template, l10n);
    final groups = template.student?.groups ?? const [];
    final role = template.role == AppMode.lecturer
        ? l10n.templateRoleLecturer
        : l10n.templateRoleStudent;

    return Semantics(
      selected: selected,
      button: true,
      child: AppPressable(
        color: AppColor.groupedSurface,
        feedback: AppPressFeedback.highlight,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppGroupedSection.radius),
          side: selected
              ? BorderSide(color: AppColor.primary, width: 1.5)
              : BorderSide(color: Colors.transparent, width: 1.5),
        ),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: AppRadioIndicator(selected: selected),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          role.toUpperCase(),
                          style: AppTextStyle.caption1Emphasized.copyWith(
                            color: AppColor.labelSecondary,
                            letterSpacing: 12 * 0.04,
                          ),
                        ),
                        Text(
                          planTemplateName(template, l10n),
                          style: AppTextStyle.headline.copyWith(
                            color: AppColor.onSurface,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle,
                            style: AppTextStyle.subheadline.copyWith(
                              color: AppColor.labelSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (onDelete != null)
                    AppCircleButton(
                      icon: LucideIcons.x,
                      label: l10n.templateDelete,
                      size: 28,
                      iconSize: 14,
                      iconColor: AppColor.labelSecondary,
                      onTap: onDelete,
                    ),
                ],
              ),
              // Te same pastylki co „Wybrane grupy" w Ustawieniach; zawijają się,
              // więc i 18 grup się mieści.
              if (groups.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final group in groups)
                      AppGroupChip(label: groupCodeOf(group)),
                  ],
                ),
              Row(
                children: [
                  if (active) _ActiveBadge(label: l10n.templateActive),
                  const Spacer(),
                  AppButton(
                    label: l10n.editButton,
                    icon: LucideIcons.pencil,
                    size: AppButtonSize.small,
                    variant: AppButtonVariant.gray,
                    expand: false,
                    isLoading: editLoading,
                    onPressed: onEdit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kafelek „Dodaj szablon" na końcu listy: wygląda jak kolejna karta, a nie
/// jak przycisk zatwierdzający ekran.
class _AddTemplateTile extends StatelessWidget {
  const _AddTemplateTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColor.primary;
    return Semantics(
      button: true,
      child: AppPressable(
        color: AppColor.groupedSurface,
        feedback: AppPressFeedback.highlight,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(AppGroupedSection.radius),
        ),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Icon(LucideIcons.plus, size: 20, color: accent),
              Flexible(
                child: Text(
                  label,
                  style: AppTextStyle.bodyEmphasized.copyWith(color: accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Odznaka aktywnego szablonu: akcent na tle akcentu 18%. Stan, nie przycisk.
class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = AppColor.primary;
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: 0.18),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(LucideIcons.check, size: 16, color: accent),
          Text(
            label,
            style: AppTextStyle.subheadlineEmphasized.copyWith(color: accent),
          ),
        ],
      ),
    );
  }
}

/// Pigułka „Szablony" nad listą zajęć (makieta 2c): 30 pt (rośnie z
/// powiększonym tekstem systemu), pole dotyku 44 pt.
/// Tekst i ikona w akcencie w ciemnym motywie, w kolorze tekstu w jasnym —
/// niebieski na jasnoszarym nie trzyma kontrastu 4,5:1.
class PlanTemplatesButton extends StatelessWidget {
  const PlanTemplatesButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? AppColor.primary : AppColor.onBackground;
    void open() => Navigator.push(context, PlanTemplatesPage.route());
    return AppTapTarget(
      onTap: open,
      child: Semantics(
        button: true,
        child: AppPressable(
          color: AppColor.fillTertiary,
          shape: const StadiumBorder(),
          onTap: open,
          child: Container(
            constraints: const BoxConstraints(minHeight: 30),
            padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Icon(LucideIcons.copy, size: 14, color: color),
                Text(
                  l10n.templatesButton,
                  style: AppTextStyle.footnoteEmphasized.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

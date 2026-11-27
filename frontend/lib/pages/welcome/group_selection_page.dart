// Wybór grup zajęciowych studenta, pogrupowanych w sekcje przez
// [buildGroupSections] (audytorium, ćwiczenia, laboratoria, projekt,
// symulator, inne, obieralne). Każdy rodzaj zajęć to osobna sekcja z
// pastylkami ([AppGroupChip]) WIELOKROTNEGO wyboru i akcją „Zaznacz
// wszystkie" w nagłówku: uczelnia dzieli grupy per przedmiot, więc student
// bywa w kilku grupach jednego rodzaju (wcześniej jeden slot = niepełny plan),
// a obieralnych i tak ma się kilka. Pastylki zastąpiły menu z redesignu —
// przy kilku zaznaczonych kodach menu chowało wybór i wymagało wielu tapnięć.
// Po zapisaniu persystuje wybór i synchronizuje dane przez [CacheService].
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/utils/plan_template_flow.dart';
import 'package:plan_pm/global/utils/study_labels.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/widgets/app_bar.dart';
import 'package:plan_pm/global/widgets/app_bottom_actions.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/global/widgets/app_group_chip.dart';
import 'package:plan_pm/global/widgets/app_section.dart';
import 'package:plan_pm/global/widgets/app_state_card.dart';
import 'package:plan_pm/pages/home/home_shell.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/service/backend_service.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:plan_pm/service/group_categories.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

String groupKindLabel(GroupKind kind, AppLocalizations l10n) => switch (kind) {
  GroupKind.auditorium => l10n.groupTypeAuditorium,
  GroupKind.classes => l10n.groupTypeClasses,
  GroupKind.labs => l10n.groupTypeLabs,
  GroupKind.project => l10n.groupTypeProject,
  GroupKind.simulator => l10n.groupTypeSimulator,
  GroupKind.elective => l10n.groupTypeElective,
  GroupKind.other => l10n.groupTypeOther,
};

class GroupSelectionPage extends StatefulWidget {
  const GroupSelectionPage({
    super.key,
    this.isRoleSwitch = false,
    this.loadGroups,
    this.target = const ActivePlanTarget(),
    this.plan,
  });

  final bool isRoleSwitch;

  /// Dokąd trafia wybór — ustawienia planu albo szablon.
  final PlanFlowTarget target;

  /// Plan studenta z przepływu szablonu (z [InputPage]) — po nim idzie lista
  /// grup, a jego grupy są wybrane na starcie (edycja szablonu). `null` =
  /// bieżący plan i pusty wybór na starcie.
  final StudentPlan? plan;

  /// Źródło listy grup; domyślnie [BackendService.fetchGroups]. Do testów.
  final Future<List<String>> Function()? loadGroups;

  @override
  State<GroupSelectionPage> createState() => _GroupSelectionPageState();
}

class _GroupSelectionPageState extends State<GroupSelectionPage> {
  final BackendService _backendService = BackendService();
  late Future<List<String>> _futureGroups;
  bool _isSubmitting = false;

  static const int _chipsPerRow = 4;
  static const double _chipSpacing = 8;

  /// Pełne kody wybranych grup (`KOD/PULA/ROCZNIK`) — to trafia do zapytania.
  late final List<String> _selected = List.of(widget.plan?.groups ?? []);

  // Wybór startuje od zera (celowo: pusta lista grup = plan całego rocznika),
  // ale do [Student.selectedGroups] trafia dopiero w [_finish]. Wcześniej
  // każde tapnięcie (i samo wejście, które czyściło listę) od razu nadpisywało
  // stan w pamięci, więc po wyjściu „wstecz" bez zapisu ustawienia pokazywały
  // niezapisane grupy, a pull-to-refresh pobierał plan pod nie, choć w prefs
  // zostały stare — do restartu aplikacji.
  @override
  void initState() {
    super.initState();
    _futureGroups = _loadGroups();
  }

  Future<List<String>> _loadGroups() =>
      widget.loadGroups?.call() ??
      _backendService.fetchGroups(plan: widget.plan);

  void _retry() {
    HapticFeedback.lightImpact();
    setState(() => _futureGroups = _loadGroups());
  }

  void _toggle(GroupEntry entry) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selected.remove(entry.full)) _selected.add(entry.full);
    });
  }

  bool _isSectionFullySelected(GroupSection section) =>
      section.entries.every((e) => _selected.contains(e.full));

  /// „Zaznacz wszystkie" / „Odznacz wszystkie" — gdy cała sekcja jest już
  /// zaznaczona, czyści ją; w przeciwnym razie dobiera brakujące grupy.
  void _toggleSection(GroupSection section) {
    HapticFeedback.selectionClick();
    final selectAll = !_isSectionFullySelected(section);
    setState(() {
      for (final entry in section.entries) {
        _selected.remove(entry.full);
        if (selectAll) _selected.add(entry.full);
      }
    });
  }

  /// Zapis i przejście do home. „Pomiń" i „Zapisz" różnią się tylko tym, czy
  /// student coś zaznaczył — przy pominięciu lista jest pusta.
  Future<void> _finish() async {
    setState(() => _isSubmitting = true);
    try {
      HapticFeedback.lightImpact();
      final target = widget.target;
      if (target is TemplateTarget) {
        await finishTemplateFlow(
          context,
          target,
          PlanTemplate.student(
            id: '',
            plan: widget.plan!.withGroups(_selected),
          ),
        );
        return;
      }
      if (widget.isRoleSwitch) {
        await AppModeManager.setMode(AppMode.student);
        sevenDayModeNotifier.value = false;
        await DatabaseService.instance.clearLectures();
      }
      Student.selectedGroups = List.of(_selected);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList("groups", Student.selectedGroups!);
      // Zmiana danych, grup albo roli nadpisuje aktywny szablon.
      await planTemplatesNotifier.captureActivePlan();
      await CacheService().syncNews();
      await CacheService().syncLectures();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const MyHomePage(title: "Plan PM"),
        ),
        (r) => false,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Ustawienia, dla których odpytaliśmy backend — pokazywane w pustym stanie,
  /// żeby student od razu zobaczył, która z nich nie pasuje (najczęściej brak
  /// specjalizacji przy roku > 1, bo od 2. roku plany są wystawiane pod nią).
  String _studySummary(AppLocalizations l10n) {
    final plan = widget.plan;
    final program =
        plan?.programName ??
        (Student.specialisation?.isNotEmpty == true
            ? Student.specialisation!
            : (Student.degreeCourse ?? ""));
    final year = plan?.year ?? Student.year;
    final studyMode = plan?.studyMode ?? Student.studyMode;
    final degreeLevel = plan?.degreeLevel ?? Student.degreeLevel;
    return [
      if (program.isNotEmpty) program,
      if (year != null) "${l10n.yearText} $year",
      if (studyMode != null) studyModeLabel(studyMode, l10n),
      if (degreeLevel != null && degreeLevel.isNotEmpty)
        degreeLevelLabel(degreeLevel, l10n),
    ].join(" · ");
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColor.groupedBackground,
      appBar: CustomAppBar(title: l10n.groupSettings),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 24,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      l10n.groupSelectionIntro,
                      style: AppTextStyle.subheadline.copyWith(
                        color: AppColor.labelSecondary,
                      ),
                    ),
                  ),
                  FutureBuilder(
                    future: _futureGroups,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return AppStateCard.loading(title: l10n.groupLoading);
                      }
                      if (snapshot.hasError || !snapshot.hasData) {
                        return AppStateCard(
                          icon: LucideIcons.wifiOff,
                          title: l10n.unexpectedError,
                          message: l10n.networkErrorDescription,
                          actionLabel: l10n.retryButton,
                          onAction: _retry,
                        );
                      }
                      final data = snapshot.data!;
                      if (data.isEmpty) {
                        return AppStateCard(
                          icon: LucideIcons.calendarX,
                          title: l10n.noGroupsAvailable,
                          message:
                              "${l10n.noGroupsAvailableSettings(_studySummary(l10n))}"
                              "\n\n${l10n.noGroupsAvailableDescription}",
                          actionLabel: Navigator.canPop(context)
                              ? l10n.changeStudyDetails
                              : null,
                          onAction: () => Navigator.pop(context),
                        );
                      }
                      // Podział na sekcje siedzi w [buildGroupSections], żeby dało
                      // się go przetestować na realnych kodach bez widżetu.
                      final sections = buildGroupSections(
                        data.map((g) => g.toString()).toList(),
                      );
                      return _buildSections(sections, l10n);
                    },
                  ),
                ],
              ),
            ),
          ),
          AppBottomActions(
            secondary: AppButton(
              label: l10n.skipButton,
              variant: AppButtonVariant.gray,
              onPressed: _isSubmitting ? null : _finish,
            ),
            primary: AppButton(
              label: l10n.save,
              isLoading: _isSubmitting,
              onPressed: _finish,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSections(List<GroupSection> sections, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSection.spacing,
      children: [
        for (final section in sections)
          AppSection(
            header: groupKindLabel(section.kind, l10n),
            // Przy jednej grupie „Zaznacz wszystkie" = tapnięcie pastylki.
            actionLabel: section.entries.length < 2
                ? null
                : _isSectionFullySelected(section)
                ? l10n.deselectAllButton
                : l10n.selectAllButton,
            onAction: () => _toggleSection(section),
            // Pastylki leżą wprost na tle, wyrównane do nagłówka sekcji, w
            // siatce po [_chipsPerRow] w rzędzie — równe szerokości, kolumny
            // trzymają się między sekcjami.
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final chipWidth =
                      (constraints.maxWidth -
                          _chipSpacing * (_chipsPerRow - 1)) /
                      _chipsPerRow;
                  return Wrap(
                    spacing: _chipSpacing,
                    runSpacing: _chipSpacing,
                    children: [
                      for (final entry in section.entries)
                        SizedBox(
                          width: chipWidth,
                          child: AppGroupChip(
                            label: entry.code,
                            selected: _selected.contains(entry.full),
                            onTap: () => _toggle(entry),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

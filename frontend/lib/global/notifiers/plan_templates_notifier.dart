// Szablony planów ([PlanTemplate]) i identyfikator aktywnego. Zapis lokalny
// w SharedPreferences, bez serwera.
//
// Źródłem prawdy o AKTYWNYM planie zostają ustawienia planu (prefs +
// [Student]/[Lecturer]/[AppModeManager]) — z nich czyta cała aplikacja
// (zapytania, Ustawienia, widżety). Aktywny szablon jest ich kopią:
//   * [captureActivePlan] przepisuje bieżące ustawienia do aktywnego
//     szablonu — przy starcie aplikacji (migracja: pierwszy szablon powstaje
//     z ustawień, które user już ma) i po każdej zmianie planu w Ustawieniach
//     albo w onboardingu,
//   * przełączenie szablonu wpisuje jego dane do ustawień planu
//     ([activatePlanTemplate] w `plan_template_flow.dart`).
// Kto nie otwiera ekranu szablonów, ma jeden szablon i nie widzi różnicy.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class PlanTemplatesState {
  const PlanTemplatesState({this.templates = const [], this.activeId});

  final List<PlanTemplate> templates;
  final String? activeId;

  PlanTemplate? get active =>
      templates.where((t) => t.id == activeId).firstOrNull;
}

class PlanTemplatesNotifier extends ValueNotifier<PlanTemplatesState> {
  static const String _templatesKey = 'plan_templates';
  static const String _activeKey = 'active_plan_template';

  PlanTemplatesNotifier() : super(const PlanTemplatesState());

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_templatesKey);
    final templates = <PlanTemplate>[];
    if (raw != null) {
      try {
        for (final entry in (jsonDecode(raw) as List)) {
          final template = PlanTemplate.fromJson(entry);
          if (template != null) templates.add(template);
        }
      } on FormatException {
        templates.clear();
      } on TypeError {
        templates.clear();
      }
    }
    var activeId = prefs.getString(_activeKey);
    if (!templates.any((t) => t.id == activeId)) {
      activeId = templates.firstOrNull?.id;
    }
    value = PlanTemplatesState(
      templates: List.unmodifiable(templates),
      activeId: activeId,
    );
  }

  /// Nowy, unikalny identyfikator szablonu.
  String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// Przepisuje bieżące ustawienia planu do aktywnego szablonu. Bez szablonów
  /// (pierwsze uruchomienie po aktualizacji) tworzy pierwszy i ustawia go
  /// jako aktywny. Przy niekompletnych danych (pominięty onboarding) nic nie
  /// robi.
  Future<void> captureActivePlan() async {
    final active = value.active;
    final current = PlanTemplate.fromCurrent(active?.id ?? newId());
    if (current == null) return;
    if (active == null) {
      await _write([...value.templates, current], current.id);
    } else {
      await update(current);
    }
  }

  /// Dodaje szablon (z nowym id) na koniec listy i zwraca go.
  Future<PlanTemplate> add(PlanTemplate draft, {bool activate = false}) async {
    final template = draft.withId(newId());
    await _write(
      [...value.templates, template],
      activate ? template.id : value.activeId,
    );
    return template;
  }

  /// Nadpisuje szablon o tym samym id (kolejność na liście zostaje).
  Future<void> update(PlanTemplate template) async {
    await _write([
      for (final t in value.templates) t.id == template.id ? template : t,
    ], value.activeId);
  }

  Future<void> setActive(String id) async {
    if (!value.templates.any((t) => t.id == id)) return;
    await _write(value.templates, id);
  }

  /// Usuwa szablon. Ostatniego usunąć się nie da. Gdy usunięty był aktywny,
  /// aktywny zostaje pierwszy z pozostałych — zwraca go, żeby wołający wpisał
  /// jego dane do ustawień planu; w przeciwnym razie zwraca `null`.
  Future<PlanTemplate?> remove(String id) async {
    if (value.templates.length <= 1) return null;
    final remaining = [
      for (final t in value.templates)
        if (t.id != id) t,
    ];
    if (remaining.length == value.templates.length) return null;
    final wasActive = value.activeId == id;
    await _write(remaining, wasActive ? remaining.first.id : value.activeId);
    return wasActive ? remaining.first : null;
  }

  Future<void> _write(List<PlanTemplate> templates, String? activeId) async {
    value = PlanTemplatesState(
      templates: List.unmodifiable(templates),
      activeId: activeId,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _templatesKey,
      jsonEncode([for (final t in templates) t.toJson()]),
    );
    if (activeId == null) {
      await prefs.remove(_activeKey);
    } else {
      await prefs.setString(_activeKey, activeId);
    }
  }
}

/// Gotowy od razu, wczytywany w `main.dart`.
final PlanTemplatesNotifier planTemplatesNotifier = PlanTemplatesNotifier();

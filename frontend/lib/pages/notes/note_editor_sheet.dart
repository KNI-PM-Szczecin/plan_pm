// Edytor notatki do zajęć (makiety 10f, 10g, 10i) — arkusz od dołu, ten sam
// do dodawania i edycji. Otwierają go karta zajęć („Dodaj notatkę", pole
// „Moja notatka") i ekran „Moje notatki".
//
// Zamknięcie ze zmienioną treścią — X, ściągnięcie w dół, tap poza arkuszem,
// gest/przycisk wstecz — pyta o odrzucenie zmian. X, tap poza arkuszem i
// wstecz idą przez `maybePop`, więc łapie je [PopScope]. Ściągnięcie arkusza
// [showModalBottomSheet] zamyka trasę wprost (`Navigator.pop`) z pominięciem
// PopScope — dlatego przy zmienionej treści arkusz sam przejmuje pionowe
// przeciągnięcie i zamienia je na `maybePop`.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/global/notifiers/lecture_notes_notifier.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/global/widgets/app_circle_button.dart';
import 'package:plan_pm/global/widgets/app_dialog.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart';
import 'package:plan_pm/service/group_categories.dart';

/// Otwiera edytor notatki do pary [subject] + [classType]. [dot] to kolor
/// kropki przy nazwie przedmiotu — gradient karty, z której otwarto edytor.
Future<void> showNoteEditor(
  BuildContext context, {
  required String subject,
  required GroupKind classType,
  required Gradient dot,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColor.surfaceSecondary,
    barrierColor: AppColor.overlay,
    shape: const RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(38)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) =>
        NoteEditorSheet(subject: subject, classType: classType, dot: dot),
  );
}

class NoteEditorSheet extends StatefulWidget {
  const NoteEditorSheet({
    super.key,
    required this.subject,
    required this.classType,
    required this.dot,
  });

  final String subject;
  final GroupKind classType;
  final Gradient dot;

  @override
  State<NoteEditorSheet> createState() => _NoteEditorSheetState();
}

class _NoteEditorSheetState extends State<NoteEditorSheet> {
  late final String _key = lectureNoteKey(widget.subject, widget.classType);
  late final LectureNote? _existing = lectureNotesNotifier.noteFor(_key);
  late final TextEditingController _controller = TextEditingController(
    text: _existing?.text ?? '',
  )..addListener(() => setState(() {}));

  /// Przeciągnięcie w dół przy zmienionej treści (patrz komentarz pliku).
  double _drag = 0;

  bool get _dirty => _controller.text != (_existing?.text ?? '');
  bool get _canSave => _controller.text.trim().isNotEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await lectureNotesNotifier.save(
      LectureNote(
        subject: widget.subject,
        classType: widget.classType,
        text: _controller.text,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete(AppLocalizations l10n) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      icon: LucideIcons.trash2,
      iconColor: AppColor.systemRed,
      title: l10n.noteDeleteTitle,
      message: l10n.noteDeleteMessage(
        widget.subject,
        classTypeLabel(widget.classType, l10n),
      ),
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
    );
    if (!confirmed) return;
    await lectureNotesNotifier.delete(_key);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDiscard(AppLocalizations l10n) async {
    final discard = await showAppConfirmDialog(
      context: context,
      icon: LucideIcons.triangleAlert,
      iconColor: AppColor.systemOrange,
      title: l10n.noteDiscardTitle,
      message: l10n.noteDiscardMessage,
      confirmLabel: l10n.noteDiscardConfirm,
      cancelLabel: l10n.noteKeepEditing,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final Widget sheet = Padding(
      // Arkusz jedzie nad klawiaturą.
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                margin: const EdgeInsets.only(top: 6),
                decoration: ShapeDecoration(
                  color: AppColor.labelTertiary,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(
                  children: [
                    AppCircleButton(
                      icon: LucideIcons.x,
                      label: l10n.cancelAction,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Text(
                        l10n.noteEditorTitle,
                        textAlign: TextAlign.center,
                        style: AppTextStyle.headline.copyWith(
                          color: AppColor.onBackground,
                        ),
                      ),
                    ),
                    AppCircleButton(
                      icon: LucideIcons.check,
                      label: l10n.save,
                      color: AppColor.primary,
                      iconColor: Colors.white,
                      onTap: _canSave ? _save : null,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      gradient: widget.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.subject,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.subheadlineEmphasized.copyWith(
                            color: AppColor.onBackground,
                          ),
                        ),
                        Text(
                          classTypeLabel(widget.classType, l10n),
                          style: AppTextStyle.footnote.copyWith(
                            color: AppColor.labelSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                constraints: const BoxConstraints(minHeight: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColor.fillTertiary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Semantics(
                  label: l10n.noteEditorFieldLabel,
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(LectureNote.maxLength),
                    ],
                    style: AppTextStyle.body.copyWith(
                      color: AppColor.onBackground,
                    ),
                    cursorColor: AppColor.primary,
                    decoration: InputDecoration.collapsed(
                      hintText: l10n.noteEditorHint,
                      hintStyle: AppTextStyle.body.copyWith(
                        color: AppColor.labelSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Text(
                l10n.noteEditorCounter(
                  _controller.text.characters.length,
                  LectureNote.maxLength,
                ),
                textAlign: TextAlign.end,
                style: AppTextStyle.footnote.copyWith(
                  color: AppColor.labelSecondary,
                ),
              ),
            ),
            if (_existing != null) ...[
              const SizedBox(height: 8),
              Center(
                child: AppButton(
                  label: l10n.noteDelete,
                  icon: LucideIcons.trash2,
                  variant: AppButtonVariant.plainDestructive,
                  expand: false,
                  onPressed: () => _delete(l10n),
                ),
              ),
            ],
          ],
        ),
      ),
    );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard(l10n);
      },
      // Zawsze ten sam GestureDetector (bez zmian w drzewie — pole tekstowe
      // nie traci fokusu); bez zmian w treści nie ma callbacków, więc
      // przeciągnięcie obsługuje sam arkusz.
      child: GestureDetector(
        onVerticalDragStart: _dirty ? (_) => _drag = 0 : null,
        onVerticalDragUpdate: _dirty
            ? (details) => _drag += details.delta.dy
            : null,
        onVerticalDragEnd: _dirty
            ? (details) {
                final fling = (details.primaryVelocity ?? 0) > 700;
                if (fling || _drag > 80) Navigator.of(context).maybePop();
              }
            : null,
        child: sheet,
      ),
    );
  }
}

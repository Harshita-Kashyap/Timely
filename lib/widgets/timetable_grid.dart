import 'package:flutter/material.dart';
import 'package:linked_scroll_controller/linked_scroll_controller.dart';

import '../models/lecture.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/cell_key.dart';

/// Renders the timetable grid in one of two modes:
///
/// - Normal mode (`selectedCells == null`): shows whatever subject occupies
///   each cell (via provider.getSubjectAt) and reports taps for the caller
///   to open an action sheet.
/// - Selection mode (`selectedCells != null`): used by AddSubjectScreen's
///   cell-picker step. Cells already selected are highlighted; cells
///   occupied by a *different* subject are shown as unavailable; taps
///   toggle membership in the set (the caller owns and mutates the set).
class TimetableGrid extends StatefulWidget {
  final TimetableProvider provider;
  final ScrollController verticalController;
  final void Function(WeekDay day, TimeSlot slot) onCellTap;

  /// Non-null puts the grid into selection mode. Maps a `cellKey()` to the
  /// occurrence type (theory/lab) selected for that cell — callers using a
  /// simple on/off selection (theory-only or practical-only subjects) just
  /// use the same [LectureType] for every entry.
  final Map<String, LectureType>? selectedCells;

  /// When in selection mode, cells already assigned to this subject id are
  /// treated as available/selectable (rather than "occupied by someone
  /// else") — needed when editing an existing subject's cells.
  final String? editingSubjectId;

  const TimetableGrid({
    super.key,
    required this.provider,
    required this.verticalController,
    required this.onCellTap,
    this.selectedCells,
    this.editingSubjectId,
  });

  @override
  State<TimetableGrid> createState() => _TimetableGridState();
}

class _TimetableGridState extends State<TimetableGrid> {
  late LinkedScrollControllerGroup _horizontalGroup;
  late ScrollController _headerController;
  late ScrollController _bodyController;

  static const double timeColumnWidth = 100;
  static const double dayColumnWidth = 132;
  static const double rowHeight = 84;

  @override
  void initState() {
    super.initState();
    _horizontalGroup = LinkedScrollControllerGroup();
    _headerController = _horizontalGroup.addAndGet();
    _bodyController = _horizontalGroup.addAndGet();
  }

  bool get _selectionMode => widget.selectedCells != null;

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          /// ---------------- HEADER ----------------
          Container(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            child: Row(
              children: [
                const SizedBox(
                  width: timeColumnWidth,
                  height: 44,
                  child: Center(
                    child: Icon(Icons.schedule, size: 16),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _headerController,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: provider.days.map((day) {
                        final isToday = day == provider.today;
                        return SizedBox(
                          width: dayColumnWidth,
                          height: 44,
                          child: Center(
                            child: Text(
                              _shortDay(day),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                letterSpacing: 0.3,
                                color: isToday ? scheme.primary : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),

          /// ---------------- BODY ----------------
          Expanded(
            child: SingleChildScrollView(
              controller: widget.verticalController,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: provider.slots.map((slot) {
                      return SizedBox(
                        width: timeColumnWidth,
                        height: rowHeight,
                        child: Center(
                          child: Text(
                            slot.formattedStartTime.replaceAll(' ', '\n'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                              height: 1.3,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _bodyController,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: provider.days.map((day) {
                          return Column(
                            children: provider.slots
                                .map((slot) => _buildCell(context, day, slot))
                                .toList(),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCell(BuildContext context, WeekDay day, TimeSlot slot) {
    final scheme = Theme.of(context).colorScheme;

    if (slot.isBreak) {
      return SizedBox(
        width: dayColumnWidth,
        height: rowHeight,
        child: Container(
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: AppTheme.breakColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Icon(
              Icons.free_breakfast_outlined,
              size: 16,
              color: AppTheme.breakColor,
            ),
          ),
        ),
      );
    }

    final key = cellKey(day, slot.id);
    final subject = widget.provider.getSubjectAt(day, slot.id);

    if (_selectionMode) {
      final selectedType = widget.selectedCells![key];
      final selected = selectedType != null;
      final occupiedByOther =
          subject != null && subject.id != widget.editingSubjectId;

      final selectedLabel = selectedType == LectureType.lab
          ? "lab selected"
          : "theory selected";

      return SizedBox(
        width: dayColumnWidth,
        height: rowHeight,
        child: Semantics(
          button: true,
          label: occupiedByOther
              ? '${_shortDay(day)} ${slot.formattedTime}, taken by ${subject.name}'
              : '${_shortDay(day)} ${slot.formattedTime}${selected ? ", $selectedLabel" : ""}',
          child: GestureDetector(
            onTap: occupiedByOther
                ? () => _showOccupiedSnack(context, subject.name)
                : () => widget.onCellTap(day, slot),
            child: Container(
              margin: const EdgeInsets.all(5),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: selected
                    ? scheme.primary
                    : occupiedByOther
                        ? scheme.surfaceContainerHighest.withValues(alpha: 0.5)
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? scheme.primary : Colors.transparent,
                ),
              ),
              child: Center(
                child: occupiedByOther
                    ? Text(
                        subject.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                        ),
                      )
                    : selected
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                selectedType == LectureType.lab
                                    ? Icons.science
                                    : Icons.check_circle,
                                size: 18,
                                color: scheme.onPrimary,
                              ),
                              if (selectedType == LectureType.lab) ...[
                                const SizedBox(height: 2),
                                Text(
                                  "Lab",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                              ],
                            ],
                          )
                        : Icon(
                            Icons.circle_outlined,
                            size: 20,
                            color: scheme.outlineVariant,
                          ),
              ),
            ),
          ),
        ),
      );
    }

    // Normal mode.
    final occurrenceType = widget.provider.getOccurrenceTypeAt(day, slot.id);
    final showTypeTag =
        subject != null && subject.subjectType == SubjectType.both;
    final label = subject != null
        ? "${subject.name}"
            "${showTypeTag ? (occurrenceType == LectureType.lab ? ', lab' : ', theory') : ''}"
            ", ${_shortDay(day)} ${slot.formattedTime}"
        : "Empty slot, ${_shortDay(day)} ${slot.formattedTime}. Tap to add a subject.";

    final color =
        subject != null ? AppTheme.subjectColor(subject.colorIndex) : null;

    return SizedBox(
      width: dayColumnWidth,
      height: rowHeight,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: () => widget.onCellTap(day, slot),
          child: Container(
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color?.withValues(alpha: 0.14) ??
                  scheme.surfaceContainerHighest.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border: subject == null
                  ? Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                    )
                  : Border(left: BorderSide(color: color!, width: 3)),
            ),
            child: subject != null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                subject.name,
                                textAlign: TextAlign.left,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                  height: 1.15,
                                ),
                              ),
                            ),
                            if (showTypeTag && occurrenceType == LectureType.lab) ...[
                              const SizedBox(width: 3),
                              Icon(Icons.science, size: 11, color: color!),
                            ],
                          ],
                        ),
                      ),
                      if (subject.roomOrLabNo != null) ...[
                        const SizedBox(height: 2),
                        Flexible(
                          child: Text(
                            subject.roomOrLabNo!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.1,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Center(
                    child: Icon(
                      Icons.add,
                      size: 16,
                      color: scheme.outlineVariant,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _showOccupiedSnack(BuildContext context, String subjectName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('This slot is already taken by $subjectName')),
    );
  }

  String _shortDay(WeekDay day) => day.name.substring(0, 3).toUpperCase();
}

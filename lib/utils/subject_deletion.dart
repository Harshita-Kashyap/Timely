import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../providers/erp_check_provider.dart';
import '../providers/exam_provider.dart';
import '../providers/lecture_log_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/override_provider.dart';
import '../providers/syllabus_provider.dart';
import '../providers/timetable_provider.dart';

/// Deletes a subject and everything that belongs to it. Exams are kept
/// (the exam schedule is still valid) but unlinked from the subject.
void deleteSubjectEverywhere(
  BuildContext context,
  TimetableProvider provider,
  String subjectId,
) {
  provider.deleteSubject(subjectId);
  Provider.of<AttendanceProvider>(context, listen: false).purgeSubject(subjectId);
  Provider.of<NotesProvider>(context, listen: false).purgeSubject(subjectId);
  Provider.of<SyllabusProvider>(context, listen: false).purgeSubject(subjectId);
  Provider.of<LectureLogProvider>(context, listen: false).purgeSubject(subjectId);
  Provider.of<ExamProvider>(context, listen: false).unlinkSubject(subjectId);
  Provider.of<OverrideProvider>(context, listen: false).purgeSubject(subjectId);
  Provider.of<ErpCheckProvider>(context, listen: false).clear(subjectId);
}

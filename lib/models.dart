import 'package:intl/intl.dart';

String fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class Todo {
  final int? id; final String title; final String? description;
  final String date; final String? endDate; final String recurrence;
  final List<int> weekdays; final int priority; final int sortOrder; final String? dueTime;
  Todo({this.id, required this.title, this.description, required this.date,
    this.endDate, required this.recurrence, this.weekdays = const [],
    this.priority = 2, this.sortOrder = 0, this.dueTime});
  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id, 'title': title, 'description': description,
    'date': date, 'end_date': endDate, 'recurrence': recurrence,
    'weekdays': weekdays.isEmpty ? null : weekdays.join(','),
    'priority': priority, 'sort_order': sortOrder, 'due_time': dueTime};
  factory Todo.fromMap(Map<String, dynamic> m) {
    final wd = m['weekdays'] as String?;
    return Todo(id: m['id'] as int?, title: m['title'] as String,
      description: m['description'] as String?, date: m['date'] as String,
      endDate: m['end_date'] as String?, recurrence: m['recurrence'] as String,
      weekdays: (wd == null || wd.isEmpty) ? const [] : wd.split(',').map(int.parse).toList(),
      priority: (m['priority'] as int?) ?? 2, sortOrder: (m['sort_order'] as int?) ?? 0,
      dueTime: m['due_time'] as String?);
  }
}

class Quote {
  final int? id; final String text; final String? author;
  Quote({this.id, required this.text, this.author});
  Map<String, dynamic> toMap() => {if (id != null) 'id': id, 'text': text, 'author': author};
  factory Quote.fromMap(Map<String, dynamic> m) => Quote(id: m['id'] as int?, text: m['text'] as String, author: m['author'] as String?);
}

class NoteEntry {
  final int id; final String subject; final String topic; final String subtopic;
  final String filePath; final String fileName; final String createdAt;
  NoteEntry({required this.id, required this.subject, required this.topic,
    required this.subtopic, required this.filePath, required this.fileName, required this.createdAt});
  factory NoteEntry.fromMap(Map<String, dynamic> m) => NoteEntry(
    id: m['id'] as int, subject: m['subject'] as String, topic: m['topic'] as String,
    subtopic: m['subtopic'] as String, filePath: m['file_path'] as String,
    fileName: m['file_name'] as String, createdAt: m['created_at'] as String);
}

class MockTest {
  final int id; final String testDate; final String testName;
  final String testType;
  final String? subject; final String? topic;
  final double marksObtained; final double totalMarks;
  final int? timeMinutes; final String? notes;
  MockTest({required this.id, required this.testDate, required this.testName,
    required this.testType, this.subject, this.topic,
    required this.marksObtained, required this.totalMarks,
    this.timeMinutes, this.notes});
  double get percentage => totalMarks == 0 ? 0 : marksObtained / totalMarks;
  factory MockTest.fromMap(Map<String, dynamic> m) => MockTest(
    id: m['id'] as int, testDate: m['test_date'] as String, testName: m['test_name'] as String,
    testType: m['test_type'] as String, subject: m['subject'] as String?,
    topic: m['topic'] as String?, marksObtained: (m['marks_obtained'] as num).toDouble(),
    totalMarks: (m['total_marks'] as num).toDouble(),
    timeMinutes: m['time_minutes'] as int?, notes: m['notes'] as String?);
  String get typeLabel => testType == 'full' ? 'Full Mock' : testType == 'subject' ? 'Subject Test' : 'Topic Test';
  String get scopeLabel {
    if (testType == 'topic') return '$subject › $topic';
    if (testType == 'subject') return subject ?? '';
    return 'Whole syllabus';
  }
}

class DayTask {
  final Todo todo; final bool done; final bool skipped;
  final String? ovTitle; final String? ovDesc; final String? ovTime;
  final DateTime? carriedOverFrom;
  DayTask(this.todo, {this.done = false, this.skipped = false,
    this.ovTitle, this.ovDesc, this.ovTime, this.carriedOverFrom});
  String get displayTitle => ovTitle ?? todo.title;
  String? get displayDesc => ovDesc ?? todo.description;
  String? get displayTime => ovTime ?? todo.dueTime;
  bool get overridden => ovTitle != null || ovDesc != null || ovTime != null;
  bool get carriedOver => carriedOverFrom != null;
}

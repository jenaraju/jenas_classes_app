import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class StudentAttendanceCalendarScreen extends StatefulWidget {
  final Map<String, dynamic> student;

  const StudentAttendanceCalendarScreen({super.key, required this.student});

  @override
  State<StudentAttendanceCalendarScreen> createState() =>
      _StudentAttendanceCalendarScreenState();
}

class _StudentAttendanceCalendarScreenState
    extends State<StudentAttendanceCalendarScreen> {
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  String selectedPeriod = 'Monthly'; // 'Monthly', 'Quarterly', 'Half-Yearly', 'Yearly'
  bool isLoading = true;

  // Maps 'YYYY-MM-DD' -> 'Present', 'Absent', or 'Holiday: <Reason>'
  Map<String, String> dateStatusMap = {};

  final List<String> monthNames = const [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  final List<String> periodOptions = const [
    'Monthly',
    'Quarterly',
    'Half-Yearly',
    'Yearly',
  ];

  @override
  void initState() {
    super.initState();
    fetchStudentAttendance();
  }

  Future<void> fetchStudentAttendance() async {
    setState(() => isLoading = true);
    final int studentId = widget.student['student_id'] ?? widget.student['id'];

    try {
      final res = await http.get(Uri.parse('http://localhost:8000/api/attendance/'));
      if (res.statusCode == 200) {
        final List allRecords = jsonDecode(res.body);
        final Map<String, String> temp = {};

        for (var rec in allRecords) {
          if (rec['student'] == studentId) {
            final String dateStr = (rec['attendance_date'] ?? '').toString();
            final String status = (rec['attendance_status'] ?? 'Present').toString();
            if (dateStr.isNotEmpty) {
              temp[dateStr] = status;
            }
          }
        }

        setState(() {
          dateStatusMap = temp;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Error fetching attendance: $e');
      setState(() => isLoading = false);
    }
  }

  void changeMonth(int delta) {
    setState(() {
      selectedMonth = DateTime(selectedMonth.year, selectedMonth.month + delta, 1);
    });
  }

  String _formatDateKey(int year, int month, int day) {
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$year-$m-$d';
  }

  /// Built-in Indian & Maharashtra National/Festival Holidays (Auto-works every year + 2026-2030 festivals)
  String? _getBuiltInHoliday(int year, int month, int day) {
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    final mmDd = '$m-$d';
    final yyyyMmDd = '$year-$m-$d';

    // 1. Fixed annual National & Maharashtra holidays (work automatically for all future years)
    const fixedHolidays = {
      '01-26': 'Republic Day',
      '02-19': 'Chhatrapati Shivaji Maharaj Jayanti',
      '05-01': 'Maharashtra Day',
      '08-15': 'Independence Day',
      '10-02': 'Gandhi Jayanti',
      '12-25': 'Christmas',
    };
    if (fixedHolidays.containsKey(mmDd)) {
      return fixedHolidays[mmDd];
    }

    // 2. Major Maharashtra / Indian Lunar Festivals (2026 - 2030)
    const festivalDates = {
      // 2026
      '2026-03-04': 'Holi / Dhulivandan',
      '2026-03-19': 'Gudi Padwa',
      '2026-03-21': 'Eid-ul-Fitr',
      '2026-08-28': 'Raksha Bandhan',
      '2026-09-04': 'Janmashtami',
      '2026-09-14': 'Ganesh Chaturthi',
      '2026-09-25': 'Anant Chaturdashi',
      '2026-10-20': 'Dussehra',
      '2026-11-08': 'Diwali (Laxmi Pujan)',
      '2026-11-09': 'Diwali (Balipratipada)',
      // 2027
      '2027-03-22': 'Holi / Dhulivandan',
      '2027-04-07': 'Gudi Padwa',
      '2027-08-17': 'Raksha Bandhan',
      '2027-08-25': 'Janmashtami',
      '2027-09-04': 'Ganesh Chaturthi',
      '2027-09-15': 'Anant Chaturdashi',
      '2027-10-10': 'Dussehra',
      '2027-10-29': 'Diwali (Laxmi Pujan)',
      '2027-10-30': 'Diwali (Balipratipada)',
      // 2028
      '2028-03-11': 'Holi / Dhulivandan',
      '2028-03-27': 'Gudi Padwa',
      '2028-08-23': 'Ganesh Chaturthi',
      '2028-09-28': 'Dussehra',
      '2028-10-17': 'Diwali (Laxmi Pujan)',
      '2028-10-18': 'Diwali (Balipratipada)',
      // 2029
      '2029-03-01': 'Holi / Dhulivandan',
      '2029-04-14': 'Gudi Padwa',
      '2029-09-11': 'Ganesh Chaturthi',
      '2029-10-17': 'Dussehra',
      '2029-11-05': 'Diwali (Laxmi Pujan)',
      '2029-11-06': 'Diwali (Balipratipada)',
      // 2030
      '2030-03-20': 'Holi / Dhulivandan',
      '2030-04-03': 'Gudi Padwa',
      '2030-09-01': 'Ganesh Chaturthi',
      '2030-10-06': 'Dussehra',
      '2030-10-26': 'Diwali (Laxmi Pujan)',
      '2030-10-27': 'Diwali (Balipratipada)',
    };
    return festivalDates[yyyyMmDd];
  }

  /// Calculates Present, Absent, Holiday, and % for Monthly, Quarterly, Half-Yearly, or Yearly
  Map<String, dynamic> _calculatePeriodStats() {
    final int y = selectedMonth.year;
    final int m = selectedMonth.month;

    DateTime rangeStart;
    DateTime rangeEnd;
    String periodSubtitle;

    if (selectedPeriod == 'Quarterly') {
      if (m >= 4 && m <= 6) {
        rangeStart = DateTime(y, 4, 1);
        rangeEnd = DateTime(y, 6, 30);
        periodSubtitle = 'Q1 (Apr - Jun $y)';
      } else if (m >= 7 && m <= 9) {
        rangeStart = DateTime(y, 7, 1);
        rangeEnd = DateTime(y, 9, 30);
        periodSubtitle = 'Q2 (Jul - Sep $y)';
      } else if (m >= 10 && m <= 12) {
        rangeStart = DateTime(y, 10, 1);
        rangeEnd = DateTime(y, 12, 31);
        periodSubtitle = 'Q3 (Oct - Dec $y)';
      } else {
        rangeStart = DateTime(y, 1, 1);
        rangeEnd = DateTime(y, 3, 31);
        periodSubtitle = 'Q4 (Jan - Mar $y)';
      }
    } else if (selectedPeriod == 'Half-Yearly') {
      if (m >= 4 && m <= 9) {
        rangeStart = DateTime(y, 4, 1);
        rangeEnd = DateTime(y, 9, 30);
        periodSubtitle = 'Term 1 (Apr - Sep $y)';
      } else if (m >= 10) {
        rangeStart = DateTime(y, 10, 1);
        rangeEnd = DateTime(y + 1, 3, 31);
        periodSubtitle = 'Term 2 (Oct $y - Mar ${y + 1})';
      } else {
        rangeStart = DateTime(y - 1, 10, 1);
        rangeEnd = DateTime(y, 3, 31);
        periodSubtitle = 'Term 2 (Oct ${y - 1} - Mar $y)';
      }
    } else if (selectedPeriod == 'Yearly') {
      final int startYear = m >= 4 ? y : y - 1;
      rangeStart = DateTime(startYear, 4, 1);
      rangeEnd = DateTime(startYear + 1, 3, 31);
      periodSubtitle =
          'Academic Year ($startYear-${(startYear + 1).toString().substring(2)})';
    } else {
      rangeStart = DateTime(y, m, 1);
      rangeEnd = DateTime(y, m + 1, 0);
      periodSubtitle = '${monthNames[m - 1]} $y';
    }

    int presentCount = 0;
    int absentCount = 0;
    int holidayCount = 0;

    DateTime cursor = rangeStart;
    while (!cursor.isAfter(rangeEnd)) {
      final key = _formatDateKey(cursor.year, cursor.month, cursor.day);
      final savedStatus = dateStatusMap[key];

      if (savedStatus != null) {
        if (savedStatus == 'Present') {
          presentCount++;
        } else if (savedStatus == 'Absent') {
          absentCount++;
        } else if (savedStatus.startsWith('Holiday')) {
          holidayCount++;
        }
      } else if (cursor.weekday == DateTime.sunday ||
          _getBuiltInHoliday(cursor.year, cursor.month, cursor.day) != null) {
        holidayCount++;
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    final int workingDays = presentCount + absentCount;
    final String percentage = workingDays > 0
        ? '${((presentCount / workingDays) * 100).toStringAsFixed(1)}%'
        : '100%';

    return {
      'present': presentCount,
      'absent': absentCount,
      'holiday': holidayCount,
      'percentage': percentage,
      'subtitle': periodSubtitle,
    };
  }

  @override
  Widget build(BuildContext context) {
    final String name = (widget.student['student_name'] ?? 'Student').toString();
    final String std = (widget.student['student_standard'] ?? '-').toString();
    final String batch = (widget.student['batch_time'] ?? 'Morning').toString();

    final int year = selectedMonth.year;
    final int month = selectedMonth.month;
    final int daysInMonth = DateTime(year, month + 1, 0).day;
    final int firstWeekdayOffset = DateTime(year, month, 1).weekday % 7;

    final stats = _calculatePeriodStats();

    final List<Map<String, String>> monthEvents = [];
    final List<int> sundayDays = [];

    for (int day = 1; day <= daysInMonth; day++) {
      final dateObj = DateTime(year, month, day);
      final key = _formatDateKey(year, month, day);
      final savedStatus = dateStatusMap[key];
      final builtIn = _getBuiltInHoliday(year, month, day);

      if (savedStatus != null && savedStatus.startsWith('Holiday')) {
        final reason = savedStatus.contains(':')
            ? savedStatus.split(':').sublist(1).join(':').trim()
            : 'Class Holiday';
        monthEvents.add({
          'date': '${monthNames[month - 1].substring(0, 3)} $day, $year',
          'title': reason,
          'tag': 'Marked Holiday',
        });
      } else if (savedStatus == null && builtIn != null) {
        monthEvents.add({
          'date': '${monthNames[month - 1].substring(0, 3)} $day, $year',
          'title': builtIn,
          'tag': 'National / Festival Holiday',
        });
      } else if (savedStatus == null && dateObj.weekday == DateTime.sunday) {
        sundayDays.add(day);
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Student Attendance Report'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
actions: [
Row(
children: [
IconButton(
icon: const Icon(Icons.chevron_left),
onPressed: () => changeMonth(-1),
),
Text(
'${monthNames[month - 1]} $year',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
),
IconButton(
icon: const Icon(Icons.chevron_right),
onPressed: () => changeMonth(1),
),
const SizedBox(width: 8),
],
),
],
),
body: isLoading
? const Center(child: CircularProgressIndicator())
: SingleChildScrollView(
padding: const EdgeInsets.all(16),
child: LayoutBuilder(
builder: (context, constraints) {
final bool isWide = constraints.maxWidth >= 820;
final leftCalendarCard = Card(
elevation: 1,
color: Colors.white,
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Row(
children: [
Icon(Icons.calendar_month,
color: Colors.indigo.shade700, size: 20),
const SizedBox(width: 8),
Text(
'${monthNames[month - 1]} $year',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 16),
),
],
),
Row(
children: [
IconButton(
visualDensity: VisualDensity.compact,
icon: const Icon(Icons.chevron_left),
onPressed: () => changeMonth(-1),
),
IconButton(
visualDensity: VisualDensity.compact,
icon: const Icon(Icons.chevron_right),
onPressed: () => changeMonth(1),
),
],
),
],
),
const SizedBox(height: 8),
Row(
children: const ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT']
.map((d) => Expanded(
child: Center(
child: Text(
d,
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 11.5,
color: d == 'SUN'
? Colors.deepPurple
: Colors.grey.shade600,
),
),
),
))
.toList(),
),
const Divider(height: 14),
GridView.builder(
shrinkWrap: true,
physics: const NeverScrollableScrollPhysics(),
gridDelegate:
const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 7,
childAspectRatio: 1.05,
crossAxisSpacing: 6,
mainAxisSpacing: 6,
),
itemCount: firstWeekdayOffset + daysInMonth,
itemBuilder: (context, index) {
if (index < firstWeekdayOffset) {
return const SizedBox.shrink();
}
final int day = index - firstWeekdayOffset + 1;
final dateObj = DateTime(year, month, day);
final key = _formatDateKey(year, month, day);
final savedStatus = dateStatusMap[key];
final builtIn = _getBuiltInHoliday(year, month, day);
Color cellBg = const Color(0xFFF8FAFC);
Color borderCol = Colors.grey.shade200;
Color pillColor = Colors.transparent;
String pillText = '';
String tooltipMsg = '$day ${monthNames[month - 1]}: No Record';
if (savedStatus != null) {
if (savedStatus == 'Present') {
cellBg = Colors.green.shade50;
borderCol = Colors.green.shade200;
pillColor = Colors.green.shade600;
pillText = 'P';
tooltipMsg = 'Present';
} else if (savedStatus == 'Absent') {
cellBg = Colors.red.shade50;
borderCol = Colors.red.shade200;
pillColor = Colors.red.shade600;
pillText = 'A';
tooltipMsg = 'Absent';
} else if (savedStatus.startsWith('Holiday')) {
cellBg = Colors.amber.shade50;
borderCol = Colors.amber.shade300;
pillColor = Colors.amber.shade700;
pillText = 'H';
tooltipMsg = savedStatus;
}
} else if (builtIn != null) {
cellBg = Colors.amber.shade50;
borderCol = Colors.amber.shade300;
pillColor = Colors.amber.shade700;
pillText = 'H';
tooltipMsg = 'Holiday: $builtIn';
} else if (dateObj.weekday == DateTime.sunday) {
cellBg = Colors.deepPurple.shade50;
borderCol = Colors.deepPurple.shade200;
pillColor = Colors.deepPurple.shade500;
pillText = 'OFF';
tooltipMsg = 'Sunday Off';
}
return Tooltip(
message: tooltipMsg,
child: Container(
decoration: BoxDecoration(
color: cellBg,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: borderCol),
),
child: Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Text(
'$day',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13,
color: Colors.black87,
),
),
const SizedBox(height: 3),
if (pillText.isNotEmpty)
Container(
padding: const EdgeInsets.symmetric(
horizontal: 6, vertical: 1),
decoration: BoxDecoration(
color: pillColor,
borderRadius:
BorderRadius.circular(10),
),
child: Text(
pillText,
style: const TextStyle(
color: Colors.white,
fontSize: 9.5,
fontWeight: FontWeight.bold,
),
),
)
else
const SizedBox(height: 13),
],
),
),
);
},
),
const Divider(height: 20),
Wrap(
spacing: 10,
runSpacing: 6,
children: [
_buildLegendChip('P: Present', Colors.green.shade600),
_buildLegendChip('A: Absent', Colors.red.shade600),
_buildLegendChip('H: Holiday', Colors.amber.shade700),
_buildLegendChip('OFF: Sunday', Colors.deepPurple.shade500),
],
),
],
),
),
);
final rightDetailsPanel = Card(
elevation: 1,
color: Colors.white,
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(18),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
CircleAvatar(
radius: 22,
backgroundColor: Colors.indigo,
child: Text(
name.isNotEmpty ? name[0].toUpperCase() : '?',
style: const TextStyle(
color: Colors.white,
fontWeight: FontWeight.bold,
fontSize: 18),
),
),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
name,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 17),
),
Text(
'Std: $std  |  $batch',
style: TextStyle(
color: Colors.grey.shade600,
fontSize: 13),
),
],
),
),
OutlinedButton.icon(
onPressed: () {
final summaryText =
"Jena's Classes - Attendance Summary\n"
'Student: $name (Std: $std)\n'
'Period: ${stats['subtitle']} ($selectedPeriod)\n'
'Present: ${stats['present']} days | Absent: ${stats['absent']} days | Holidays: ${stats['holiday']} days\n'
'Overall Attendance: ${stats['percentage']}';
Clipboard.setData(
ClipboardData(text: summaryText));
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'Attendance summary copied! Paste in WhatsApp to share.'),
backgroundColor: Colors.green,
),
);
},
icon: const Icon(Icons.copy, size: 16),
label: const Text('Copy Summary'),
),
],
),
const SizedBox(height: 14),
Wrap(
spacing: 8,
runSpacing: 6,
children: periodOptions.map((p) {
final bool isSel = selectedPeriod == p;
return ChoiceChip(
label: Text(p),
selected: isSel,
selectedColor: Colors.indigo,
labelStyle: TextStyle(
color: isSel ? Colors.white : Colors.black87,
fontWeight: FontWeight.bold,
fontSize: 12.5,
),
onSelected: (_) {
setState(() => selectedPeriod = p);
},
);
}).toList(),
),
const SizedBox(height: 8),
Text(
'Summary Period: ${stats['subtitle']}',
style: TextStyle(
fontSize: 12.5,
fontWeight: FontWeight.w600,
color: Colors.indigo.shade700),
),
const SizedBox(height: 12),
Row(
children: [
_buildKpiBox('Present', '${stats['present']} days',
Colors.green),
const SizedBox(width: 8),
_buildKpiBox('Absent', '${stats['absent']} days',
Colors.red),
const SizedBox(width: 8),
_buildKpiBox('Holidays', '${stats['holiday']} days',
Colors.amber.shade800),
const SizedBox(width: 8),
_buildKpiBox('Attendance', '${stats['percentage']}',
Colors.indigo),
],
),
const Divider(height: 26),
Text(
'${monthNames[month - 1]} $year — Holidays & Weekly Offs',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 14.5),
),
const SizedBox(height: 10),
if (monthEvents.isEmpty && sundayDays.isEmpty)
const Text('No holidays this month.',
style: TextStyle(color: Colors.grey)),
...monthEvents.map((ev) => Container(
margin: const EdgeInsets.only(bottom: 8),
padding: const EdgeInsets.symmetric(
horizontal: 12, vertical: 10),
decoration: BoxDecoration(
color: Colors.amber.shade50,
borderRadius: BorderRadius.circular(10),
border:
Border.all(color: Colors.amber.shade200),
),
child: Row(
children: [
Icon(Icons.celebration,
color: Colors.amber.shade800, size: 20),
const SizedBox(width: 10),
Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(
ev['date']!,
style: TextStyle(
fontSize: 11.5,
color: Colors.grey.shade700),
),
Text(
ev['title']!,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13.5),
),
],
),
),
Container(
padding: const EdgeInsets.symmetric(
horizontal: 8, vertical: 3),
decoration: BoxDecoration(
color: Colors.amber.shade700,
borderRadius: BorderRadius.circular(12),
),
child: Text(
ev['tag']!,
style: const TextStyle(
color: Colors.white,
fontSize: 10.5,
fontWeight: FontWeight.bold),
),
),
],
),
)),
if (sundayDays.isNotEmpty)
Container(
padding: const EdgeInsets.symmetric(
horizontal: 12, vertical: 10),
decoration: BoxDecoration(
color: Colors.deepPurple.shade50,
borderRadius: BorderRadius.circular(10),
border: Border.all(
color: Colors.deepPurple.shade200),
),
child: Row(
children: [
Icon(Icons.event_busy,
color: Colors.deepPurple.shade600,
size: 20),
const SizedBox(width: 10),
Expanded(
child: Text(
'Sundays (${sundayDays.length} days): ${monthNames[month - 1].substring(0, 3)} ${sundayDays.join(', ')}',
style: TextStyle(
fontWeight: FontWeight.w600,
fontSize: 13,
color: Colors.deepPurple.shade900),
),
),
],
),
),
],
),
),
);
if (isWide) {
return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Expanded(flex: 5, child: leftCalendarCard),
const SizedBox(width: 16),
Expanded(flex: 6, child: rightDetailsPanel),
],
);
} else {
return Column(
children: [
leftCalendarCard,
const SizedBox(height: 12),
rightDetailsPanel,
],
);
}
},
),
),
);
}
Widget _buildKpiBox(String title, String value, Color color) {
return Expanded(
child: Container(
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
decoration: BoxDecoration(
color: color.withOpacity(0.08),
borderRadius: BorderRadius.circular(10),
border: Border.all(color: color.withOpacity(0.3)),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
title,
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w600,
color: Colors.grey.shade700),
),
const SizedBox(height: 4),
Text(
value,
style: TextStyle(
fontSize: 15, fontWeight: FontWeight.bold, color: color),
),
],
),
),
);
}
Widget _buildLegendChip(String text, Color color) {
return Container(
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
decoration: BoxDecoration(
color: color,
borderRadius: BorderRadius.circular(14),
),
child: Text(
text,
style: const TextStyle(
color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
),
);
}
}
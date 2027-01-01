import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class TeacherAttendanceCalendarScreen extends StatefulWidget {
  final Map<String, dynamic> teacher;

  const TeacherAttendanceCalendarScreen({
    super.key,
    required this.teacher,
  });

  @override
  State<TeacherAttendanceCalendarScreen> createState() =>
      _TeacherAttendanceCalendarScreenState();
}

class _TeacherAttendanceCalendarScreenState
    extends State<TeacherAttendanceCalendarScreen> {
  DateTime focusedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  String selectedPeriod = 'Monthly';
  bool isLoading = true;
  List teacherRecords = [];
  Map<String, String> tuitionHolidayDates = {};

  final List<String> monthNames = const [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  final List<String> weekDays = const [
    'SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'
  ];

  @override
  void initState() {
    super.initState();
    loadCalendarData();
  }

  Future<void> loadCalendarData() async {
    setState(() => isLoading = true);
    try {
      final int teacherId = widget.teacher['admin_id'];
      final attRes = await http
          .get(Uri.parse('http://localhost:8000/api/teacher-attendance/'));
      final stuAttRes =
          await http.get(Uri.parse('http://localhost:8000/api/attendance/'));

      if (attRes.statusCode == 200) {
        final List allTeacherAtt = jsonDecode(attRes.body);
        final myRecords =
            allTeacherAtt.where((r) => r['teacher'] == teacherId).toList();

        final Map<String, String> holidays = {};
        if (stuAttRes.statusCode == 200) {
          final List allStuAtt = jsonDecode(stuAttRes.body);
          for (var a in allStuAtt) {
            final status = (a['attendance_status'] ?? '').toString();
            final dateStr = (a['attendance_date'] ?? '').toString();
            if (status.startsWith('Holiday') && dateStr.isNotEmpty) {
              final reason = status.contains(':')
                  ? status.split(':').sublist(1).join(':').trim()
                  : 'Tuition Holiday';
              holidays[dateStr] = reason;
            }
          }
        }

        setState(() {
          teacherRecords = myRecords;
          tuitionHolidayDates = holidays;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Teacher calendar load error: $e');
      setState(() => isLoading = false);
    }
  }

  String _formatDate(DateTime d) {
    final y = d.year.toString();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Map<String, dynamic>? _getRecordForDate(String dateStr) {
    final found = teacherRecords
        .where((r) => (r['attendance_date'] ?? '').toString() == dateStr)
        .toList();
    if (found.isNotEmpty) return Map<String, dynamic>.from(found.first);
    return null;
  }

  Future<void> _openDateRequestDialog(DateTime date) async {
    final String dateStr = _formatDate(date);
    final existing = _getRecordForDate(dateStr);
    final String existingStatus =
        existing != null ? (existing['attendance_status'] ?? '').toString() : '';
    final String existingReason =
        existing != null ? (existing['remarks'] ?? '').toString() : '';

    String selectedType = 'Half-Day';
    if (existingStatus.contains('Outdoor')) {
      selectedType = 'Outdoor Duty';
    } else if (existingStatus.contains('Leave')) {
      selectedType = 'Full Leave';
    }

    final TextEditingController reasonCtrl =
        TextEditingController(text: existingReason);
    final String teacherName =
        (widget.teacher['admin_name'] ?? 'Teacher').toString();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.event_available, color: Colors.indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Request / Mark Status — $dateStr',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teacher: $teacherName (${widget.teacher['assigned_batch'] ?? 'Morning'})',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Select Request Type:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Half-Day (0.5)'),
                      selected: selectedType == 'Half-Day',
                      selectedColor: Colors.amber.shade700,
                      labelStyle: TextStyle(
                        color: selectedType == 'Half-Day'
                            ? Colors.white
                            : Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) =>
                          setDialogState(() => selectedType = 'Half-Day'),
                    ),
                    ChoiceChip(
                      label: const Text('Full Day Leave'),
                      selected: selectedType == 'Full Leave',
                      selectedColor: Colors.red.shade600,
                      labelStyle: TextStyle(
                        color: selectedType == 'Full Leave'
                            ? Colors.white
                            : Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) =>
                          setDialogState(() => selectedType = 'Full Leave'),
                    ),
                    ChoiceChip(
                      label: const Text('Outdoor / Exam Duty'),
                      selected: selectedType == 'Outdoor Duty',
                      selectedColor: Colors.blue.shade700,
                      labelStyle: TextStyle(
                        color: selectedType == 'Outdoor Duty'
                            ? Colors.white
                            : Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (val) =>
                          setDialogState(() => selectedType = 'Outdoor Duty'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Reason / Note (e.g. Doctor visit, Exam duty)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.send, size: 16),
              label: const Text('Submit for Approval'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final int teacherId = widget.teacher['admin_id'];
                final String batch =
                    (widget.teacher['assigned_batch'] ?? 'Morning').toString();
                final String pendingStatus = 'Pending: $selectedType';
                final String reasonText = reasonCtrl.text.trim().isEmpty
                    ? selectedType
                    : reasonCtrl.text.trim();

                final bodyData = jsonEncode({
                  'teacher': teacherId,
                  'attendance_date': dateStr,
                  'batch_time': batch,
                  'attendance_status': pendingStatus,
                  'remarks': reasonText,
                });

                if (existing != null) {
                  final int attId = existing['teacher_attendance_id'];
                  await http.patch(
                    Uri.parse(
                        'http://localhost:8000/api/teacher-attendance/$attId/'),
                    headers: {'Content-Type': 'application/json'},
                    body: bodyData,
                  );
                } else {
                  await http.post(
                    Uri.parse('http://localhost:8000/api/teacher-attendance/'),
                    headers: {'Content-Type': 'application/json'},
                    body: bodyData,
                  );
                }

                if (ctx.mounted) Navigator.pop(ctx);
                await loadCalendarData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Request submitted ($pendingStatus) for $dateStr!'),
                      backgroundColor: Colors.green,
                    ),
                    );
}
},
),
],
),
),
);
}
DateTimeRange _getPeriodRange() {
final int y = focusedMonth.year;
final int m = focusedMonth.month;
if (selectedPeriod == 'Quarterly') {
final int qStartMonth = ((m - 1) ~/ 3) * 3 + 1;
return DateTimeRange(
start: DateTime(y, qStartMonth, 1),
end: DateTime(y, qStartMonth + 3, 0),
);
} else if (selectedPeriod == 'Half-Yearly') {
final int hStartMonth = m <= 6 ? 1 : 7;
return DateTimeRange(
start: DateTime(y, hStartMonth, 1),
end: DateTime(y, hStartMonth + 6, 0),
);
} else if (selectedPeriod == 'Yearly') {
final int startYear = m >= 6 ? y : y - 1;
return DateTimeRange(
start: DateTime(startYear, 6, 1),
end: DateTime(startYear + 1, 5, 31),
);
}
return DateTimeRange(
start: DateTime(y, m, 1),
end: DateTime(y, m + 1, 0),
);
}
@override
Widget build(BuildContext context) {
final String name =
(widget.teacher['admin_name'] ?? 'Teacher').toString();
final String batch =
(widget.teacher['assigned_batch'] ?? 'Morning').toString();
final double baseSalary =
double.tryParse((widget.teacher['monthly_salary'] ?? '0').toString()) ??
0.0;
final DateTimeRange range = _getPeriodRange();
int presentCount = 0;
int halfDayCount = 0;
int leaveCount = 0;
int absentCount = 0;
int pendingCount = 0;
for (var r in teacherRecords) {
final d = DateTime.tryParse((r['attendance_date'] ?? '').toString());
if (d != null && !d.isBefore(range.start) && !d.isAfter(range.end)) {
final st = (r['attendance_status'] ?? '').toString();
if (st == 'Present') presentCount++;
if (st == 'Half-Day') halfDayCount++;
if (st == 'Leave') leaveCount++;
if (st == 'Absent') absentCount++;
if (st.startsWith('Pending')) pendingCount++;
}
}
final double payableDays = presentCount + (halfDayCount * 0.5);
final double estSalary =
payableDays > 0 ? (baseSalary / 26.0) * payableDays : 0.0;
final DateTime firstDayOfMonth =
DateTime(focusedMonth.year, focusedMonth.month, 1);
final int leadingEmptyCells = firstDayOfMonth.weekday % 7;
final int daysInMonth =
DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
return Scaffold(
backgroundColor: const Color(0xFFF4F6FA),
appBar: AppBar(
title: Text('$name — Teacher Attendance Calendar'),
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
),
body: isLoading
? const Center(child: CircularProgressIndicator())
: Padding(
padding: const EdgeInsets.all(14),
child: Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Expanded(
flex: 5,
child: Card(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(14),
child: Column(
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Row(
children: [
const Icon(Icons.calendar_month,
color: Colors.indigo),
const SizedBox(width: 8),
Text(
'${monthNames[focusedMonth.month - 1]} ${focusedMonth.year}',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 16),
),
],
),
Row(
children: [
IconButton(
icon: const Icon(Icons.chevron_left),
onPressed: () {
setState(() {
focusedMonth = DateTime(
focusedMonth.year,
focusedMonth.month - 1,
1);
});
},
),
IconButton(
icon: const Icon(Icons.chevron_right),
onPressed: () {
setState(() {
focusedMonth = DateTime(
focusedMonth.year,
focusedMonth.month + 1,
1);
});
},
),
],
),
],
),
Container(
width: double.infinity,
padding: const EdgeInsets.symmetric(
horizontal: 10, vertical: 6),
margin: const EdgeInsets.only(bottom: 8),
decoration: BoxDecoration(
color: Colors.indigo.shade50,
borderRadius: BorderRadius.circular(8),
),
child: const Text(
'Tip: Click any date to apply for Half-Day, Leave, or Outdoor Duty.',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w600,
color: Colors.indigo),
),
),
Row(
children: weekDays
.map(
(w) => Expanded(
child: Center(
child: Text(
w,
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 11.5,
color: w == 'SUN'
? Colors.purple.shade700
: Colors.grey.shade700,
),
),
),
),
)
.toList(),
),
const SizedBox(height: 6),
Expanded(
child: GridView.builder(
gridDelegate:
const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 7,
mainAxisSpacing: 6,
crossAxisSpacing: 6,
childAspectRatio: 1.05,
),
itemCount: leadingEmptyCells + daysInMonth,
itemBuilder: (ctx, index) {
if (index < leadingEmptyCells) {
return const SizedBox.shrink();
}
final int dayNum =
index - leadingEmptyCells + 1;
final DateTime cellDate = DateTime(
focusedMonth.year,
focusedMonth.month,
dayNum);
final String dateStr = _formatDate(cellDate);
final bool isSunday =
cellDate.weekday == DateTime.sunday;
final rec = _getRecordForDate(dateStr);
final String st = rec != null
? (rec['attendance_status'] ?? '')
.toString()
: '';
final bool isHoliday =
tuitionHolidayDates.containsKey(dateStr);
Color bgColor = Colors.grey.shade50;
Color borderColor = Colors.grey.shade200;
String badgeText = '';
Color badgeColor = Colors.transparent;
if (st == 'Present') {
bgColor = Colors.green.shade50;
borderColor = Colors.green.shade300;
badgeText = 'P';
badgeColor = Colors.green.shade700;
} else if (st == 'Half-Day') {
bgColor = Colors.amber.shade50;
borderColor = Colors.amber.shade400;
badgeText = 'HD';
badgeColor = Colors.amber.shade800;
} else if (st == 'Leave') {
bgColor = Colors.blue.shade50;
borderColor = Colors.blue.shade300;
badgeText = 'L';
badgeColor = Colors.blue.shade700;
} else if (st == 'Absent') {
bgColor = Colors.red.shade50;
borderColor = Colors.red.shade300;
badgeText = 'A';
badgeColor = Colors.red.shade700;
} else if (st.startsWith('Pending')) {
bgColor = Colors.orange.shade50;
borderColor = Colors.orange.shade400;
badgeText = 'REQ';
badgeColor = Colors.orange.shade800;
} else if (isHoliday) {
bgColor = Colors.yellow.shade50;
borderColor = Colors.amber.shade300;
badgeText = 'H';
badgeColor = Colors.amber.shade800;
} else if (isSunday) {
bgColor = Colors.purple.shade50;
borderColor = Colors.purple.shade200;
badgeText = 'OFF';
badgeColor = Colors.purple.shade700;
}
return InkWell(
onTap: () =>
_openDateRequestDialog(cellDate),
borderRadius: BorderRadius.circular(10),
child: Container(
decoration: BoxDecoration(
color: bgColor,
borderRadius: BorderRadius.circular(10),
border: Border.all(color: borderColor),
),
child: Column(
mainAxisAlignment:
MainAxisAlignment.center,
children: [
Text(
'$dayNum',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13),
),
if (badgeText.isNotEmpty) ...[
const SizedBox(height: 3),
Container(
padding:
const EdgeInsets.symmetric(
horizontal: 6,
vertical: 1.5),
decoration: BoxDecoration(
color: badgeColor,
borderRadius:
BorderRadius.circular(8),
),
child: Text(
badgeText,
style: const TextStyle(
color: Colors.white,
fontSize: 9.5,
fontWeight: FontWeight.bold,
),
),
),
],
],
),
),
);
},
),
),
const SizedBox(height: 8),
Wrap(
spacing: 8,
runSpacing: 4,
children: [
_legendChip('P: Present', Colors.green.shade700),
_legendChip(
'HD: Half-Day', Colors.amber.shade800),
_legendChip('L: Leave', Colors.blue.shade700),
_legendChip(
'REQ: Pending', Colors.orange.shade800),
_legendChip('A: Absent', Colors.red.shade700),
_legendChip(
'OFF: Sunday', Colors.purple.shade700),
],
),
],
),
),
),
),
const SizedBox(width: 14),
Expanded(
flex: 5,
child: Card(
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
CircleAvatar(
radius: 22,
backgroundColor: Colors.indigo,
child: Text(
name.isNotEmpty
? name.substring(0, 1).toUpperCase()
: 'T',
style: const TextStyle(
color: Colors.white,
fontWeight: FontWeight.bold,
fontSize: 18),
),
),
const SizedBox(width: 12),
Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(name,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 16)),
Text(
'Batch: $batch  •  Base Salary: ₹${baseSalary.toStringAsFixed(0)}',
style: TextStyle(
fontSize: 12.5,
color: Colors.grey.shade700)),
],
),
],
),
OutlinedButton.icon(
onPressed: () {
final summary =
'$name ($batch) — ${monthNames[focusedMonth.month - 1]} ${focusedMonth.year}\nPresent: $presentCount | Half-Day: $halfDayCount | Leave: $leaveCount | Absent: $absentCount\nPayable Days: ${payableDays.toStringAsFixed(1)} | Est. Salary: ₹${estSalary.toStringAsFixed(0)}';
Clipboard.setData(
ClipboardData(text: summary));
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Summary copied!'),
backgroundColor: Colors.green),
);
},
icon: const Icon(Icons.copy, size: 15),
label: const Text('Copy Summary'),
),
],
),
const SizedBox(height: 14),
Wrap(
spacing: 8,
children: [
'Monthly',
'Quarterly',
'Half-Yearly',
'Yearly'
]
.map(
(p) => ChoiceChip(
label: Text(p),
selected: selectedPeriod == p,
selectedColor: Colors.indigo,
labelStyle: TextStyle(
color: selectedPeriod == p
? Colors.white
: Colors.black87,
fontWeight: FontWeight.bold,
),
onSelected: (val) =>
setState(() => selectedPeriod = p),
),
)
.toList(),
),
const SizedBox(height: 14),
Row(
children: [
_statBox('Present', '$presentCount days',
Colors.green),
const SizedBox(width: 8),
_statBox('Half-Day (0.5)', '$halfDayCount days',
Colors.amber),
const SizedBox(width: 8),
_statBox('Leave / Absent',
'${leaveCount + absentCount} days', Colors.red),
const SizedBox(width: 8),
_statBox(
'Payable Days',
'${payableDays.toStringAsFixed(1)} days',
Colors.indigo),
],
),
const SizedBox(height: 14),
Container(
width: double.infinity,
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: Colors.green.shade50,
borderRadius: BorderRadius.circular(10),
border:
Border.all(color: Colors.green.shade300),
),
child: Row(
mainAxisAlignment:
MainAxisAlignment.spaceBetween,
children: [
const Text(
'Estimated Net Salary (Period):',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13.5),
),
Text(
'₹${estSalary.toStringAsFixed(0)}',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 18,
color: Colors.green.shade900,
),
),
],
),
),
const SizedBox(height: 14),
Text(
'Leave & Duty Requests ($pendingCount Pending)',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 13.5),
),
const Divider(height: 16),
Expanded(
child: teacherRecords.isEmpty
? const Center(
child: Text(
'Click any date on the left calendar to apply for Half-Day, Leave, or Outdoor Duty.',
style: TextStyle(color: Colors.grey),
),
)
: ListView.builder(
itemCount: teacherRecords.length,
itemBuilder: (ctx, i) {
final r = teacherRecords[i];
final st =
(r['attendance_status'] ?? '')
.toString();
return ListTile(
dense: true,
contentPadding: EdgeInsets.zero,
leading: Icon(
st.startsWith('Pending')
? Icons.hourglass_top
: Icons.check_circle,
color: st.startsWith('Pending')
? Colors.orange
: Colors.green,
size: 20,
),
title: Text(
'${r['attendance_date']} — $st',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13),
),
subtitle: Text(
'Reason: ${r['remarks'] ?? '-'}',
style:
const TextStyle(fontSize: 12),
),
);
},
),
),
],
),
),
),
),
],
),
),
);
}
Widget _legendChip(String text, Color color) {
return Container(
padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
decoration: BoxDecoration(
color: color,
borderRadius: BorderRadius.circular(10),
),
child: Text(
text,
style: const TextStyle(
color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
),
);
}
Widget _statBox(String label, String val, MaterialColor color) {
return Expanded(
child: Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: color.shade50,
borderRadius: BorderRadius.circular(10),
border: Border.all(color: color.shade200),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(label,
style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
const SizedBox(height: 4),
Text(val,
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13.5,
color: color.shade900)),
],
),
),
);
}
}

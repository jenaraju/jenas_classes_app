import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'student_attendance_calendar_screen.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  List allStudents = [];
  List existingAttendance = [];
  Map<int, String> attendanceMap = {};
  String holidayReason = '';
  bool isLoading = true;
  bool isSaving = false;

  String selectedDate = DateTime.now().toString().split(' ')[0];
  String selectedBatch = 'Morning';
  String selectedStandard = 'All';
  String searchQuery = '';

  final List<String> standards = [
    'All', 'JR KG', 'SR KG', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10',
    '11', '12', 'BCom', 'BSc', 'BA'
  ];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() => isLoading = true);

    try {
      final studentsRes =
          await http.get(Uri.parse('http://localhost:8000/api/students/'));
      final attRes =
          await http.get(Uri.parse('http://localhost:8000/api/attendance/'));

      if (studentsRes.statusCode == 200 && attRes.statusCode == 200) {
        final List studentsData = jsonDecode(studentsRes.body);
        final List attData = jsonDecode(attRes.body);

        final activeStudents =
            studentsData.where((s) => s['status'] == 'Active').toList();

        final Map<int, String> tempMap = {};
        String detectedHoliday = '';

        for (var s in activeStudents) {
          final int id = s['student_id'] ?? s['id'];
          final saved = attData
              .where(
                (a) =>
                    a['student'] == id && a['attendance_date'] == selectedDate,
              )
              .toList();

          if (saved.isNotEmpty) {
            final status =
                (saved.first['attendance_status'] ?? 'Present').toString();
            tempMap[id] = status;
            if (status.startsWith('Holiday')) {
              detectedHoliday = status.contains(':')
                  ? status.split(':').sublist(1).join(':').trim()
                  : 'Class Holiday';
            }
          } else {
            tempMap[id] = 'Present';
          }
        }

        setState(() {
          allStudents = activeStudents;
          existingAttendance = attData;
          attendanceMap = tempMap;
          holidayReason = detectedHoliday;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Load error: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(selectedDate) ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        selectedDate = picked.toString().split(' ')[0];
      });
      await loadData();
    }
  }

  int getBatchCount(String shiftPrefix) {
    return allStudents.where((s) {
      final b = (s['batch_time'] ?? 'Morning').toString();
      return b.startsWith(shiftPrefix);
    }).length;
  }

  Future<void> openMarkHolidayDialog() async {
    final TextEditingController reasonCtrl = TextEditingController();
    final List<String> quickReasons = [
      'Diwali',
      'Ganpati',
      'Holi',
      'Christmas',
      'Exam Break',
      'Heavy Rain',
    ];

    final String? chosenReason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.celebration, color: Colors.amber, size: 26),
            SizedBox(width: 8),
            Text('Mark Holiday / Class Off'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select or type the holiday reason for $selectedDate:',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: quickReasons.map((r) {
                return ActionChip(
                  label: Text(r),
                  onPressed: () => reasonCtrl.text = r,
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Holiday / Festival Name',
                hintText: 'e.g. Personal Work, Diwali, Exam Break',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final text = reasonCtrl.text.trim().isEmpty
                  ? 'Class Holiday'
                  : reasonCtrl.text.trim();
              Navigator.pop(ctx, text);
            },
            child: const Text('Apply Holiday'),
          ),
        ],
      ),
    );

    if (chosenReason != null) {
      setState(() {
        holidayReason = chosenReason;
        for (var s in allStudents) {
          final int id = s['student_id'] ?? s['id'];
          attendanceMap[id] = 'Holiday: $chosenReason';
        }
      });
      await saveAttendance(allStudents, isHolidaySave: true);
    }
  }

  Future<void> saveAttendance(List targetStudents,
      {bool isHolidaySave = false}) async {
    setState(() => isSaving = true);

    for (var student in targetStudents) {
      final int studentId = student['student_id'] ?? student['id'];
      final String status = attendanceMap[studentId] ?? 'Present';
      final String studentBatch =
          (student['batch_time'] ?? 'Morning').toString();

      final existing = existingAttendance
          .where(
            (a) =>
                a['student'] == studentId &&
                a['attendance_date'] == selectedDate,
          )
          .toList();

      final bodyData = jsonEncode({
        'student': studentId,
        'attendance_date': selectedDate,
        'batch_time': studentBatch,
        'attendance_status': status,
        'academic_year': student['academic_year'] ?? '26-27',
      });

      if (existing.isNotEmpty) {
        final int attId = existing.first['attendance_id'];
        await http.patch(
          Uri.parse('http://localhost:8000/api/attendance/$attId/'),
          headers: {'Content-Type': 'application/json'},
          body: bodyData,
        );
      } else {
        await http.post(
          Uri.parse('http://localhost:8000/api/attendance/'),
          headers: {'Content-Type': 'application/json'},
          body: bodyData,
        );
      }
    }

    setState(() => isSaving = false);
    await loadData();

    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isHolidaySave
              ? 'Holiday ($holidayReason) saved for $selectedDate!'
              : 'Saved $selectedBatch attendance for $selectedDate!',
        ),
        backgroundColor: isHolidaySave ? Colors.amber.shade800 : Colors.green,
      ),
    );

    if (isHolidaySave) {
      final String holidayMsg =
          "Namaste Parents, please note that Jena's Classes will remain CLOSED on $selectedDate due to $holidayReason. Regular batches will resume from the next day. - Jena's Classes";
      await _showWhatsAppNoticeDialog(
        title: 'Holiday Notice ($holidayReason)',
        broadcastMessage: holidayMsg,
        studentsList: allStudents,
        isHoliday: true,
      );
    } else {
      final absentStudents = targetStudents
          .where((s) => attendanceMap[s['student_id'] ?? s['id']] == 'Absent')
          .toList();
      if (absentStudents.isNotEmpty) {
        final names = absentStudents
            .map((s) => (s['student_name'] ?? '').toString())
            .join(', ');
        final String absentBroadcastMsg =
            "Namaste Parents, the following student(s) are marked ABSENT today ($selectedDate) in $selectedBatch batch at Jena's Classes: $names.";
        await _showWhatsAppNoticeDialog(
          title: 'Absent Students (${absentStudents.length}) — WhatsApp & SMS Alert',
          broadcastMessage: absentBroadcastMsg,
          studentsList: absentStudents,
          isHoliday: false,
        );
      }
    }
  }

    String? _getClean10DigitMobile(dynamic student) {
    String raw = (student['guardian_mobile'] ??
            student['parent_mobile'] ??
            student['mobile_number'] ??
            '')
        .toString()
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.length == 12 && raw.startsWith('91')) {
      raw = raw.substring(2);
    }
    if (raw.length < 10) return null;
    return raw.substring(raw.length - 10);
  }

  Future<void> _launchSingleStudentWhatsApp(dynamic student,
      {required bool isHoliday}) async {
    final String name = (student['student_name'] ?? 'Student').toString();
    final String? mobile10 = _getClean10DigitMobile(student);

    if (mobile10 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No valid 10-digit parent mobile saved for $name!')),
      );
      return;
    }

    final String message = isHoliday
        ? "Namaste! Please note that Jena's Classes will remain CLOSED on $selectedDate due to $holidayReason. Regular classes will continue from the next day. - Jena's Classes"
        : "Namaste! Your ward $name is marked ABSENT today ($selectedDate) in $selectedBatch batch at Jena's Classes.";

    final Uri whatsappUrl = Uri.https(
      'wa.me',
      '/91$mobile10',
      {'text': message},
    );

    if (!await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp.')),
        );
      }
    }
  }

  Future<void> _launchSingleStudentSms(dynamic student,
      {required bool isHoliday}) async {
    final String name = (student['student_name'] ?? 'Student').toString();
    final String? mobile10 = _getClean10DigitMobile(student);

    if (mobile10 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No valid 10-digit parent mobile saved for $name!')),
      );
      return;
    }

    final String message = isHoliday
        ? "Namaste! Please note that Jena's Classes will remain CLOSED on $selectedDate due to $holidayReason. Regular classes will continue from the next day. - Jena's Classes"
        : "Namaste! Your ward $name is marked ABSENT today ($selectedDate) in $selectedBatch batch at Jena's Classes.";

    final Uri smsUrl = Uri(
      scheme: 'sms',
      path: '+91$mobile10',
      queryParameters: <String, String>{'body': message},
    );

    if (!await launchUrl(smsUrl)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open SMS app.')),
        );
      }
    }
  }
Future _showWhatsAppNoticeDialog({
required String title,
required String broadcastMessage,
required List studentsList,
required bool isHoliday,
}) async {
final Set sentIds = {};
await showDialog(
context: context,
builder: (ctx) => StatefulBuilder(
builder: (ctx, setDialogState) => AlertDialog(
title: Row(
children: [
const Icon(Icons.chat, color: Colors.green, size: 24),
const SizedBox(width: 8),
Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
],
),
content: SizedBox(
width: 540,
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: Colors.green.shade50,
borderRadius: BorderRadius.circular(8),
border: Border.all(color: Colors.green.shade200),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
broadcastMessage,
style: const TextStyle(fontSize: 12.5),
),
const SizedBox(height: 8),
ElevatedButton.icon(
onPressed: () {
Clipboard.setData(
ClipboardData(text: broadcastMessage));
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text(
'Message copied! Paste in WhatsApp Broadcast.'),
backgroundColor: Colors.green,
),
);
},
icon: const Icon(Icons.copy, size: 16),
label: const Text('Copy for WhatsApp Broadcast'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.green.shade700,
foregroundColor: Colors.white,
),
),
],
),
),
const SizedBox(height: 12),
const Text(
'Or send individually via WhatsApp / SMS:',
style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
),
const SizedBox(height: 6),
ConstrainedBox(
constraints: const BoxConstraints(maxHeight: 240),
child: ListView.builder(
shrinkWrap: true,
itemCount: studentsList.length,
itemBuilder: (_, idx) {
final stu = studentsList[idx];
final int id = stu['student_id'] ?? stu['id'];
final bool isSent = sentIds.contains(id);
return ListTile(
dense: true,
contentPadding: EdgeInsets.zero,
title: Text(
(stu['student_name'] ?? '').toString(),
style: const TextStyle(fontWeight: FontWeight.bold),
),
subtitle: Text(
'Std: ${stu['student_standard'] ?? '-'}  |  ${stu['batch_time'] ?? 'Morning'}',
),
trailing: Row(
mainAxisSize: MainAxisSize.min,
children: [
ElevatedButton.icon(
onPressed: () async {
setDialogState(() => sentIds.add(id));
await _launchSingleStudentWhatsApp(stu,
isHoliday: isHoliday);
},
icon: Icon(isSent ? Icons.check : Icons.chat,
size: 14),
label: Text(isSent ? 'Sent ✓' : 'WA'),
style: ElevatedButton.styleFrom(
backgroundColor: isSent
? Colors.grey.shade600
: const Color(0xFF25D366),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 10, vertical: 6),
),
),
const SizedBox(width: 6),
ElevatedButton.icon(
onPressed: () async {
await _launchSingleStudentSms(stu,
isHoliday: isHoliday);
},
icon: const Icon(Icons.sms, size: 14),
label: const Text('SMS'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.blue.shade600,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 10, vertical: 6),
),
),
],
),
);
},
),
),
],
),
),
actions: [
TextButton(
onPressed: () => Navigator.pop(ctx),
child: const Text('Done'),
),
],
),
),
);
}
Widget _buildAttendanceBatchCard(
      String shift, String timing, int count, MaterialColor color) {
    final bool isSelected = selectedBatch == shift;

    final List<Color> badgeGradient = shift == 'Morning'
        ? [const Color(0xFFFF9800), const Color(0xFFFFC107)]
        : shift == 'Afternoon'
            ? [const Color(0xFF0288D1), const Color(0xFF26C6DA)]
            : [const Color(0xFF1A237E), const Color(0xFF512DA8)];

    Widget buildScenicShiftBadge() {
      if (shift == 'Morning') {
        return Stack(
          alignment: Alignment.center,
          children: const [
            Positioned(
              top: 4,
              child: Icon(Icons.wb_sunny, color: Color(0xFFFFF59D), size: 22),
            ),
            Positioned(
              bottom: 2,
              child: Icon(Icons.landscape, color: Color(0xFFE65100), size: 22),
            ),
          ],
        );
      } else if (shift == 'Afternoon') {
        return Stack(
          alignment: Alignment.center,
          children: const [
            Positioned(
              top: 4,
              left: 6,
              child: Icon(Icons.wb_sunny, color: Color(0xFFFFEB3B), size: 22),
            ),
            Positioned(
              bottom: 3,
              right: 5,
              child: Icon(Icons.cloud, color: Colors.white, size: 19),
            ),
          ],
        );
      } else {
        return Stack(
          alignment: Alignment.center,
          children: const [
            Positioned(
              left: 6,
              top: 7,
              child: Icon(Icons.nightlight_round,
                  color: Color(0xFFFFF176), size: 22),
            ),
            Positioned(
              right: 6,
              top: 6,
              child:
                  Icon(Icons.auto_awesome, color: Colors.white70, size: 14),
            ),
          ],
        );
      }
    }

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedBatch = shift),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.shade50 : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color.shade600 : Colors.grey.shade300,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: badgeGradient,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: badgeGradient.first.withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: buildScenicShiftBadge(),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shift,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      Text(
                        timing,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.shade600,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$count students',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildStudentCard(dynamic student) {
final int id = student['student_id'] ?? student['id'];
final String status = attendanceMap[id] ?? 'Present';
final bool isHoliday = status.startsWith('Holiday');
final bool isPresent = status == 'Present';
final String name = (student['student_name'] ?? '').toString();
return Card(
elevation: 1,
margin: EdgeInsets.zero,
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(10),
side: BorderSide(
color: isHoliday
? Colors.amber.shade300
: !isPresent
? Colors.red.shade200
: Colors.grey.shade200,
),
),
child: Padding(
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
child: Row(
children: [
Expanded(
child: InkWell(
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (_) => StudentAttendanceCalendarScreen(
student: Map<String, dynamic>.from(student),
),
),
);
},
borderRadius: BorderRadius.circular(8),
child: Row(
children: [
CircleAvatar(
radius: 18,
backgroundColor: isHoliday
? Colors.amber.shade100
: isPresent
? Colors.green.shade100
: Colors.red.shade100,
child: Text(
name.isNotEmpty ? name[0].toUpperCase() : '?',
style: TextStyle(
fontWeight: FontWeight.bold,
color: isHoliday
? Colors.amber.shade900
: isPresent
? Colors.green.shade800
: Colors.red.shade800,
),
),
),
const SizedBox(width: 10),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
mainAxisAlignment: MainAxisAlignment.center,
children: [
Text(
name,
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 13.5),
),
Text(
'Std: ${student['student_standard'] ?? '-'} | ${student['batch_time'] ?? 'Morning'}',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: TextStyle(
fontSize: 11.5, color: Colors.grey.shade600),
),
],
),
),
],
),
),
),
const SizedBox(width: 6),
if (isHoliday)
Container(
padding:
const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
decoration: BoxDecoration(
color: Colors.amber.shade100,
borderRadius: BorderRadius.circular(16),
border: Border.all(color: Colors.amber.shade600),
),
child: Text(
'Holiday',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 12,
color: Colors.amber.shade900,
),
),
)
else
Row(
mainAxisSize: MainAxisSize.min,
children: [
ChoiceChip(
label: const Text('Present'),
selected: isPresent,
selectedColor: Colors.green.shade600,
visualDensity: VisualDensity.compact,
labelStyle: TextStyle(
color: isPresent ? Colors.white : Colors.black87,
fontWeight: FontWeight.bold,
fontSize: 12,
),
onSelected: (_) {
setState(() => attendanceMap[id] = 'Present');
},
),
const SizedBox(width: 4),
ChoiceChip(
label: const Text('Absent'),
selected: !isPresent,
selectedColor: Colors.red.shade600,
visualDensity: VisualDensity.compact,
labelStyle: TextStyle(
color: !isPresent ? Colors.white : Colors.black87,
fontWeight: FontWeight.bold,
fontSize: 12,
),
onSelected: (_) {
setState(() => attendanceMap[id] = 'Absent');
},
),
 if (!isPresent) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const FaIcon(
                        FontAwesomeIcons.whatsapp,
                        color: Color(0xFF25D366),
                        size: 22,
                      ),
                      tooltip: 'Send Absent Alert on WhatsApp',
                      onPressed: () => _launchSingleStudentWhatsApp(student,
                          isHoliday: false),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.sms,
                        color: Colors.blue,
                        size: 21,
                      ),
                      tooltip: 'Send Text SMS Alert',
                      onPressed: () => _launchSingleStudentSms(student,
                          isHoliday: false),
                    ),
                  ],
],
),
],
),
),
);
}
@override
Widget build(BuildContext context) {
final visibleStudents = allStudents.where((s) {
final b = (s['batch_time'] ?? 'Morning').toString();
final matchesBatch =
selectedBatch == 'ALL' || b.startsWith(selectedBatch);
final matchesStd = selectedStandard == 'All' ||
s['student_standard'].toString() == selectedStandard;
final matchesName = (s['student_name'] ?? '')
.toString()
.toLowerCase()
.contains(searchQuery.toLowerCase());
return matchesBatch && matchesStd && matchesName;
}).toList();
final int presentCount = visibleStudents
.where((s) => attendanceMap[s['student_id'] ?? s['id']] == 'Present')
.length;
final int absentCount = visibleStudents
.where((s) => attendanceMap[s['student_id'] ?? s['id']] == 'Absent')
.length;
return Scaffold(
backgroundColor: const Color(0xFFF4F6FA),
appBar: AppBar(
title: Text("Daily Attendance ($selectedBatch) — Jena's Classes"),
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
actions: [
Padding(
padding: const EdgeInsets.only(right: 12),
child: OutlinedButton.icon(
onPressed: pickDate,
icon: const Icon(Icons.calendar_today,
size: 16, color: Colors.white),
label: Text(
selectedDate,
style: const TextStyle(
color: Colors.white, fontWeight: FontWeight.bold),
),
style: OutlinedButton.styleFrom(
side: const BorderSide(color: Colors.white70),
),
),
),
],
),
body: isLoading
? const Center(child: CircularProgressIndicator())
: Column(
children: [
Expanded(
child: Center(
child: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 1020),
child: Column(
children: [
Padding(
padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
child: Row(
children: [
_buildAttendanceBatchCard(
'Morning',
'9:30 - 11:30',
getBatchCount('Morning'),
Colors.orange),
const SizedBox(width: 10),
_buildAttendanceBatchCard(
'Afternoon',
'5:00 - 7:00',
getBatchCount('Afternoon'),
Colors.teal),
const SizedBox(width: 10),
_buildAttendanceBatchCard(
'Evening',
'7:00 - 9:00',
getBatchCount('Evening'),
Colors.indigo),
],
),
),
Padding(
padding: const EdgeInsets.symmetric(
horizontal: 12, vertical: 6),
child: Row(
children: [
SizedBox(
width: 120,
child: DropdownButtonFormField(
value: selectedStandard,
decoration: const InputDecoration(
labelText: 'Std',
filled: true,
fillColor: Colors.white,
isDense: true,
contentPadding: EdgeInsets.symmetric(
horizontal: 10, vertical: 10),
border: OutlineInputBorder(),
),
items: standards
.map((std) => DropdownMenuItem(
value: std, child: Text(std)))
.toList(),
onChanged: (v) =>
setState(() => selectedStandard = v!),
),
),
const SizedBox(width: 8),
Expanded(
child: TextField(
onChanged: (val) =>
setState(() => searchQuery = val),
decoration: const InputDecoration(
labelText: 'Search Student Name...',
filled: true,
fillColor: Colors.white,
prefixIcon: Icon(Icons.search),
isDense: true,
border: OutlineInputBorder(),
),
),
),
const SizedBox(width: 8),
OutlinedButton.icon(
onPressed: () {
setState(() {
holidayReason = '';
for (var s in visibleStudents) {
attendanceMap[s['student_id'] ??
s['id']] = 'Present';
}
});
},
icon: const Icon(Icons.check_circle,
color: Colors.green, size: 18),
label: const Text('All Present',
style: TextStyle(color: Colors.green)),
style: OutlinedButton.styleFrom(
backgroundColor: Colors.white),
),
const SizedBox(width: 6),
OutlinedButton.icon(
onPressed: () {
setState(() {
holidayReason = '';
for (var s in visibleStudents) {
attendanceMap[s['student_id'] ??
s['id']] = 'Absent';
}
});
},
icon: const Icon(Icons.cancel,
color: Colors.red, size: 18),
label: const Text('All Absent',
style: TextStyle(color: Colors.red)),
style: OutlinedButton.styleFrom(
backgroundColor: Colors.white),
),
const SizedBox(width: 6),
ElevatedButton.icon(
onPressed: openMarkHolidayDialog,
icon:
const Icon(Icons.celebration, size: 18),
label: const Text('Mark Holiday'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.amber.shade700,
foregroundColor: Colors.white,
),
),
],
),
),
if (holidayReason.isNotEmpty)
Container(
margin: const EdgeInsets.symmetric(
horizontal: 12, vertical: 4),
padding: const EdgeInsets.symmetric(
horizontal: 12, vertical: 8),
decoration: BoxDecoration(
color: Colors.amber.shade100,
borderRadius: BorderRadius.circular(8),
border:
Border.all(color: Colors.amber.shade600),
),
child: Row(
mainAxisAlignment:
MainAxisAlignment.spaceBetween,
children: [
Row(
children: [
Icon(Icons.celebration,
color: Colors.amber.shade900),
const SizedBox(width: 8),
Text(
'Holiday Marked: $holidayReason — All students exempted today',
style: TextStyle(
fontWeight: FontWeight.bold,
color: Colors.amber.shade900,
),
),
],
),
TextButton(
onPressed: () {
setState(() {
holidayReason = '';
for (var s in allStudents) {
attendanceMap[s['student_id'] ??
s['id']] = 'Present';
}
});
},
child: const Text('Clear Holiday'),
),
],
),
),
Expanded(
child: visibleStudents.isEmpty
? const Center(
child: Text(
'No students found in this batch/filter.',
style: TextStyle(
fontSize: 15, color: Colors.grey),
),
)
: LayoutBuilder(
builder: (context, box) {
final int cols =
box.maxWidth >= 680 ? 2 : 1;
return GridView.builder(
padding: const EdgeInsets.fromLTRB(
12, 6, 12, 12),
gridDelegate:
SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: cols,
mainAxisExtent: 66,
crossAxisSpacing: 10,
mainAxisSpacing: 8,
),
itemCount: visibleStudents.length,
itemBuilder: (context, index) =>
_buildStudentCard(
visibleStudents[index]),
);
},
),
),
],
),
),
),
),
Container(
padding:
const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
decoration: BoxDecoration(
color: Colors.white,
boxShadow: [
BoxShadow(
color: Colors.black.withOpacity(0.06),
blurRadius: 6,
offset: const Offset(0, -2),
),
],
),
child: Center(
child: ConstrainedBox(
constraints: const BoxConstraints(maxWidth: 1020),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
holidayReason.isNotEmpty
? Chip(
avatar: Icon(Icons.celebration,
size: 16, color: Colors.amber.shade900),
label: Text(
'Holiday: $holidayReason (${visibleStudents.length} students)',
style: TextStyle(
fontWeight: FontWeight.bold,
color: Colors.amber.shade900,
),
),
backgroundColor: Colors.amber.shade100,
)
: Row(
children: [
Chip(
label: Text(
'Present: $presentCount',
style: TextStyle(
fontWeight: FontWeight.bold,
color: Colors.green.shade900,
),
),
backgroundColor: Colors.green.shade100,
),
const SizedBox(width: 8),
Chip(
label: Text(
'Absent: $absentCount',
style: TextStyle(
fontWeight: FontWeight.bold,
color: Colors.red.shade900,
),
),
backgroundColor: Colors.red.shade100,
),
const SizedBox(width: 8),
Text(
'Total: ${visibleStudents.length}',
style: const TextStyle(
fontWeight: FontWeight.bold),
),
],
),
ElevatedButton.icon(
onPressed: isSaving
? null
: () => saveAttendance(visibleStudents),
icon: isSaving
? const SizedBox(
width: 16,
height: 16,
child: CircularProgressIndicator(
strokeWidth: 2,
color: Colors.white,
),
)
: const Icon(Icons.save),
label:
Text(isSaving ? 'Saving...' : 'Save Attendance'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 20, vertical: 12),
),
),
],
),
),
),
),
],
),
);
}
}
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'teacher_attendance_calendar_screen.dart';

class TeacherAttendanceScreen extends StatefulWidget {
  const TeacherAttendanceScreen({super.key});

  @override
  State<TeacherAttendanceScreen> createState() =>
      _TeacherAttendanceScreenState();
}

class _TeacherAttendanceScreenState extends State<TeacherAttendanceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List teachers = [];
  List allTeacherAttendance = [];
  Map<int, String> dailyStatusMap = {};
  Map<int, String> dailyRemarksMap = {};

  bool isLoading = true;
  bool isSaving = false;
  String selectedDate = DateTime.now().toString().split(' ')[0];
  String selectedMonthYear =
      '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    loadTeacherData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadTeacherData() async {
    setState(() => isLoading = true);
    try {
      final usersRes =
          await http.get(Uri.parse('http://localhost:8000/api/admin-users/'));
      final attRes = await http
          .get(Uri.parse('http://localhost:8000/api/teacher-attendance/'));

      if (usersRes.statusCode == 200 && attRes.statusCode == 200) {
        final List usersData = jsonDecode(usersRes.body);
        final List attData = jsonDecode(attRes.body);

        final activeTeachers = usersData.where((u) {
          final role = (u['role'] ?? '').toString().toLowerCase();
          final status = (u['account_status'] ?? 'Active').toString();
          return role == 'teacher' && status == 'Active';
        }).toList();

        final Map<int, String> tempStatus = {};
        final Map<int, String> tempRemarks = {};

        for (var t in activeTeachers) {
          final int id = t['admin_id'];
          final saved = attData
              .where(
                (a) =>
                    a['teacher'] == id &&
                    a['attendance_date'] == selectedDate &&
                    !(a['attendance_status'] ?? '')
                        .toString()
                        .startsWith('Pending'),
              )
              .toList();

          if (saved.isNotEmpty) {
            tempStatus[id] =
                (saved.first['attendance_status'] ?? 'Present').toString();
            tempRemarks[id] = (saved.first['remarks'] ?? '').toString();
          } else {
            tempStatus[id] = 'Present';
            tempRemarks[id] = '';
          }
        }

        setState(() {
          teachers = activeTeachers;
          allTeacherAttendance = attData;
          dailyStatusMap = tempStatus;
          dailyRemarksMap = tempRemarks;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Teacher load error: $e');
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
      setState(() => selectedDate = picked.toString().split(' ')[0]);
      await loadTeacherData();
    }
  }

  Future<void> saveDailyTeacherAttendance() async {
    setState(() => isSaving = true);

    for (var t in teachers) {
      final int teacherId = t['admin_id'];
      final String status = dailyStatusMap[teacherId] ?? 'Present';
      final String batch = (t['assigned_batch'] ?? 'Morning').toString();
      final String remarks = dailyRemarksMap[teacherId] ?? '';

      final existing = allTeacherAttendance
          .where(
            (a) =>
                a['teacher'] == teacherId &&
                a['attendance_date'] == selectedDate,
          )
          .toList();

      final bodyData = jsonEncode({
        'teacher': teacherId,
        'attendance_date': selectedDate,
        'batch_time': batch,
        'attendance_status': status,
        'remarks': remarks,
      });

      if (existing.isNotEmpty) {
        final int attId = existing.first['teacher_attendance_id'];
        await http.patch(
          Uri.parse('http://localhost:8000/api/teacher-attendance/$attId/'),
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
    }

    setState(() => isSaving = false);
    await loadTeacherData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Teacher attendance saved for $selectedDate!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> handleApprovalAction(Map request, bool isApproved) async {
    final int attId = request['teacher_attendance_id'];
    final String rawStatus = (request['attendance_status'] ?? '').toString();

    String finalStatus = 'Rejected';
    if (isApproved) {
      if (rawStatus.contains('Outdoor')) {
        finalStatus = 'Present'; // Outdoor Duty counts as Present (Full Pay)
      } else if (rawStatus.contains('Half-Day')) {
        finalStatus = 'Half-Day'; // 0.5 Day Pay
      } else {
        finalStatus = 'Leave'; // Approved Full-Day Leave
      }
    }

    await http.patch(
      Uri.parse('http://localhost:8000/api/teacher-attendance/$attId/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'attendance_status': finalStatus}),
    );

    await loadTeacherData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isApproved
              ? 'Request Approved -> Marked as $finalStatus!'
              : 'Request Rejected.'),
          backgroundColor: isApproved ? Colors.green : Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> showAddTeacherDialog() async {
    final nameCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final salaryCtrl = TextEditingController(text: '10000');
    String selectedBatch = 'Morning';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.person_add, color: Colors.indigo),
              SizedBox(width: 8),
              Text('Add Teacher & Assign Batch'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Teacher Full Name (e.g. Priya Madam)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mobileCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number (Login Username)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    labelText: '4-Digit Login PIN (e.g. 1234)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: selectedBatch,
                  decoration: const InputDecoration(
                    labelText: 'Primary Assigned Batch',
                    border: OutlineInputBorder(),
                  ),
                  items: ['Morning', 'Afternoon', 'Evening']
                      .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedBatch = v!),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: salaryCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Monthly Salary (₹)',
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
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    mobileCtrl.text.trim().isEmpty ||
                    pinCtrl.text.trim().isEmpty) {
                  return;
                }
                final res = await http.post(
                  Uri.parse('http://localhost:8000/api/admin-users/'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'admin_name': nameCtrl.text.trim().toUpperCase(),
                    'username': mobileCtrl.text.trim(),
'password_hash': pinCtrl.text.trim(),
'role': 'Teacher',
'account_status': 'Active',
'monthly_salary': salaryCtrl.text.trim(),
'assigned_batch': selectedBatch,
}),
);
if (res.statusCode == 201 && mounted) {
Navigator.pop(ctx);
await loadTeacherData();
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text('Teacher added! They can now log in with Mobile + PIN.'),
backgroundColor: Colors.green,
),
);
}
},
child: const Text('Save Teacher'),
),
],
),
),
);
}
String _getTeacherNameById(int teacherId) {
final found = teachers.where((t) => t['admin_id'] == teacherId).toList();
if (found.isNotEmpty) return (found.first['admin_name'] ?? '').toString();
return 'Teacher #$teacherId';
}
@override
Widget build(BuildContext context) {
final pendingRequests = allTeacherAttendance
.where((a) => (a['attendance_status'] ?? '')
.toString()
.startsWith('Pending'))
.toList();
return Scaffold(
backgroundColor: const Color(0xFFF4F6FA),
appBar: AppBar(
title: const Text("Teacher Attendance & Approval Tray — Jena's Classes"),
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
bottom: TabBar(
controller: _tabController,
indicatorColor: Colors.amber,
labelColor: Colors.white,
unselectedLabelColor: Colors.white70,
tabs: [
Tab(
icon: const Icon(Icons.approval),
text: 'Approval Tray & Daily (${pendingRequests.length} Pending)',
),
const Tab(
icon: Icon(Icons.payments),
text: 'Monthly Attendance & Salary Sheet',
),
],
),
),
body: isLoading
? const Center(child: CircularProgressIndicator())
: TabBarView(
controller: _tabController,
children: [
_buildApprovalAndDailyTab(pendingRequests),
_buildMonthlySalaryTab(),
],
),
);
}
Widget _buildApprovalAndDailyTab(List pendingRequests) {
return Padding(
padding: const EdgeInsets.all(14),
child: Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
// LEFT PANEL: APPROVAL TRAY + PAYABLE DAYS HELPER
Expanded(
flex: 4,
child: Column(
children: [
Expanded(
child: Card(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(14),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
const Text(
'APPROVAL TRAY',
style: TextStyle(
fontWeight: FontWeight.bold, fontSize: 15),
),
Container(
padding: const EdgeInsets.symmetric(
horizontal: 10, vertical: 4),
decoration: BoxDecoration(
color: pendingRequests.isEmpty
? Colors.green.shade600
: Colors.red.shade600,
borderRadius: BorderRadius.circular(12),
),
child: Text(
'${pendingRequests.length} PENDING',
style: const TextStyle(
color: Colors.white,
fontSize: 11,
fontWeight: FontWeight.bold),
),
),
],
),
const Divider(height: 20),
Expanded(
child: pendingRequests.isEmpty
? const Center(
child: Text(
'No pending teacher leave or duty requests.',
style: TextStyle(color: Colors.grey),
),
)
: ListView.builder(
itemCount: pendingRequests.length,
itemBuilder: (_, idx) {
final req = pendingRequests[idx];
final String tName = _getTeacherNameById(
req['teacher'] ?? 0);
final String reqType =
(req['attendance_status'] ?? '')
.toString()
.replaceFirst('Pending:', '')
.trim();
final bool isOutdoor =
reqType.contains('Outdoor');
return Container(
margin:
const EdgeInsets.only(bottom: 10),
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
color: Colors.grey.shade50,
borderRadius:
BorderRadius.circular(12),
border: Border.all(
color: Colors.grey.shade300),
),
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment:
MainAxisAlignment
.spaceBetween,
children: [
Text(
tName,
style: const TextStyle(
fontWeight:
FontWeight.bold,
fontSize: 14),
),
Container(
padding: const EdgeInsets
.symmetric(
horizontal: 8,
vertical: 3),
decoration: BoxDecoration(
color: isOutdoor
? Colors.blue.shade100
: Colors.amber.shade100,
borderRadius:
BorderRadius.circular(
10),
),
child: Text(
reqType,
style: TextStyle(
fontSize: 11,
fontWeight:
FontWeight.bold,
color: isOutdoor
? Colors.blue.shade900
: Colors
.amber.shade900,
),
),
),
],
),
const SizedBox(height: 6),
Text(
'Date: ${req['attendance_date']}',
style: const TextStyle(
fontSize: 12.5,
fontWeight: FontWeight.w600),
),
Text(
'Reason: ${req['remarks'] ?? '-'}',
style: TextStyle(
fontSize: 12.5,
color: Colors.grey.shade700),
),
const SizedBox(height: 10),
Row(
children: [
Expanded(
child: ElevatedButton.icon(
onPressed: () =>
handleApprovalAction(
req, true),
icon: const Icon(
Icons.check,
size: 16),
label:
const Text('Approve'),
style: ElevatedButton
.styleFrom(
backgroundColor:
Colors.green.shade600,
foregroundColor:
Colors.white,
),
),
),
const SizedBox(width: 8),
Expanded(
child: OutlinedButton.icon(
onPressed: () =>
handleApprovalAction(
req, false),
icon: const Icon(
Icons.close,
size: 16,
color: Colors.red),
label: const Text('Reject',
style: TextStyle(
color: Colors.red)),
style: OutlinedButton
.styleFrom(
side: const BorderSide(
color: Colors.red),
),
),
),
],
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
),
),
const SizedBox(height: 10),
Card(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(12)),
child: const Padding(
padding: EdgeInsets.all(12),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text('Monthly Payable Days Rule',
style: TextStyle(
fontWeight: FontWeight.bold, fontSize: 13)),
SizedBox(height: 4),
Text('• Present / Outdoor Duty: 1.0 Full Day',
style: TextStyle(fontSize: 12)),
Text('• Half-Day: 0.5 Day',
style: TextStyle(fontSize: 12)),
Text('• Approved Leave / Absent: 0.0 Day',
style: TextStyle(fontSize: 12)),
],
),
),
),
],
),
),
const SizedBox(width: 14),
// RIGHT PANEL: DAILY TEACHER ATTENDANCE
Expanded(
flex: 6,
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
Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'DAILY TEACHER ATTENDANCE ($selectedDate)',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 15),
),
Text(
'Active Teachers: ${teachers.length}',
style: TextStyle(
fontSize: 12, color: Colors.grey.shade600),
),
],
),
ElevatedButton.icon(
onPressed: showAddTeacherDialog,
icon: const Icon(Icons.person_add, size: 18),
label: const Text('+ Add Teacher / Assign Batch'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
),
),
],
),
const Divider(height: 20),
Expanded(
child: teachers.isEmpty
? const Center(
child: Text(
'No teachers added yet. Click "+ Add Teacher / Assign Batch" above!',
style: TextStyle(color: Colors.grey),
),
)
: ListView.separated(
itemCount: teachers.length,
separatorBuilder: (_, __) =>
const Divider(height: 14),
itemBuilder: (_, idx) {
final t = teachers[idx];
final int id = t['admin_id'];
final String name =
(t['admin_name'] ?? '').toString();
final String batch =
(t['assigned_batch'] ?? 'Morning')
.toString();
final String status =
dailyStatusMap[id] ?? 'Present';
return Row(
children: [
CircleAvatar(
backgroundColor: Colors.indigo.shade100,
child: Text(
name.isNotEmpty
? name[0].toUpperCase()
: 'T',
style: TextStyle(
fontWeight: FontWeight.bold,
color: Colors.indigo.shade900,
),
),
),
const SizedBox(width: 10),
Expanded(
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Text(name,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 14)),
Text(
'Mobile: ${t['username'] ?? '-'}  •  Batch: $batch',
style: TextStyle(
fontSize: 12,
color: Colors.grey.shade600),
),
],
),
),
IconButton(
  icon: const Icon(Icons.calendar_month, color: Colors.indigo),
  tooltip: 'Open HR Calendar & Request Leave/Duty',
  onPressed: () async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => TeacherAttendanceCalendarScreen(
          teacher: Map<String, dynamic>.from(t),
        ),
      ),
    );
    loadTeacherData();
  },
),
ChoiceChip(
label: const Text('Present'),
selected: status == 'Present',
selectedColor: Colors.green.shade600,
labelStyle: TextStyle(
color: status == 'Present'
? Colors.white
: Colors.black87,
fontWeight: FontWeight.bold,
),
onSelected: (_) => setState(
() => dailyStatusMap[id] = 'Present'),
),
const SizedBox(width: 6),
ChoiceChip(
label: const Text('Half-Day'),
selected: status == 'Half-Day',
selectedColor: Colors.amber.shade700,
labelStyle: TextStyle(
color: status == 'Half-Day'
? Colors.white
: Colors.black87,
fontWeight: FontWeight.bold,
),
onSelected: (_) => setState(() =>
dailyStatusMap[id] = 'Half-Day'),
),
const SizedBox(width: 6),
ChoiceChip(
label: const Text('Absent'),
selected: status == 'Absent' ||
status == 'Leave',
selectedColor: Colors.red.shade600,
labelStyle: TextStyle(
color: (status == 'Absent' ||
status == 'Leave')
? Colors.white
: Colors.black87,
fontWeight: FontWeight.bold,
),
onSelected: (_) => setState(
() => dailyStatusMap[id] = 'Absent'),
),
],
);
},
),
),
const Divider(),
Align(
alignment: Alignment.centerRight,
child: ElevatedButton.icon(
onPressed:
isSaving ? null : saveDailyTeacherAttendance,
icon: const Icon(Icons.save),
label: Text(isSaving
? 'Saving...'
: 'Save Teacher Attendance'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(
horizontal: 20, vertical: 12),
),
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
Widget _buildMonthlySalaryTab() {
double totalPayroll = 0;
final rows = teachers.map((t) {
final int id = t['admin_id'];
final String name = (t['admin_name'] ?? '').toString();
final String batch = (t['assigned_batch'] ?? 'Morning').toString();
final double baseSalary =
double.tryParse((t['monthly_salary'] ?? '0').toString()) ?? 0.0;
final monthRecords = allTeacherAttendance.where((a) {
final d = (a['attendance_date'] ?? '').toString();
return a['teacher'] == id && d.startsWith(selectedMonthYear);
}).toList();
int presentDays = 0;
int halfDays = 0;
int leaveDays = 0;
int absentDays = 0;
for (var r in monthRecords) {
final st = (r['attendance_status'] ?? '').toString();
if (st == 'Present') presentDays++;
if (st == 'Half-Day') halfDays++;
if (st == 'Leave') leaveDays++;
if (st == 'Absent') absentDays++;
}
final double payableDays = presentDays + (halfDays * 0.5);
final double netPayable =
payableDays > 0 ? (baseSalary / 26.0) * payableDays : 0.0;
totalPayroll += netPayable;
return DataRow(cells: [
DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),
DataCell(Text(batch)),
DataCell(Text('$presentDays')),
DataCell(Text('$halfDays')),
DataCell(Text('$leaveDays')),
DataCell(Text('$absentDays')),
DataCell(Text('${payableDays.toStringAsFixed(1)} days',
style: const TextStyle(fontWeight: FontWeight.bold))),
DataCell(Text('₹${baseSalary.toStringAsFixed(0)}')),
DataCell(Text(
'₹${netPayable.toStringAsFixed(0)}',
style: TextStyle(
fontWeight: FontWeight.bold, color: Colors.green.shade800),
)),
]);
}).toList();
return Padding(
padding: const EdgeInsets.all(14),
child: Card(
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
'TEACHER ATTENDANCE & PAYROLL SUMMARY ($selectedMonthYear)',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 16),
),
SizedBox(
width: 160,
child: DropdownButtonFormField(
value: selectedMonthYear,
decoration: const InputDecoration(
labelText: 'Month',
isDense: true,
border: OutlineInputBorder(),
),
items: [
'2026-06',
'2026-07',
'2026-08',
'2026-09',
'2026-10',
'2026-11',
'2026-12',
'2027-01',
'2027-02',
'2027-03',
]
.map(
(m) => DropdownMenuItem(value: m, child: Text(m)))
.toList(),
onChanged: (v) => setState(() => selectedMonthYear = v!),
),
),
],
),
const Divider(height: 20),
Expanded(
child: SingleChildScrollView(
scrollDirection: Axis.horizontal,
child: DataTable(
columns: const [
DataColumn(label: Text('Teacher Name')),
DataColumn(label: Text('Batch')),
DataColumn(label: Text('Present (P)')),
DataColumn(label: Text('Half-Day (0.5)')),
DataColumn(label: Text('Approved Leave')),
DataColumn(label: Text('Absent')),
DataColumn(label: Text('Payable Days')),
DataColumn(label: Text('Monthly Salary')),
DataColumn(label: Text('Net Payable')),
],
rows: rows,
),
),
),
const Divider(),
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
'Total Active Teachers: ${teachers.length}',
style: const TextStyle(fontWeight: FontWeight.bold),
),
Text(
'Total Monthly Payroll: ₹${totalPayroll.toStringAsFixed(0)}',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 16,
color: Colors.green.shade800,
),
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
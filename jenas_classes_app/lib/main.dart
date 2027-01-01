import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'students_screen.dart';
import 'fees_screen.dart';
import 'student_form_screen.dart';
import 'attendance_screen.dart';
import 'login_screen.dart';
import 'teacher_attendance_screen.dart';
import 'teacher_attendance_calendar_screen.dart';
import 'notice_board_screen.dart';

void main() {
  runApp(const JenasClassesApp());
}

class JenasClassesApp extends StatelessWidget {
  const JenasClassesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Jena's Classes",
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: const LoginScreen(),
    );
  }
}

class MainDashboard extends StatefulWidget {
  final String userName;
  final String userRole;

  const MainDashboard({
    super.key,
    this.userName = 'Admin',
    this.userRole = 'Admin',
  });

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  String studentCount = '...';
  Map<String, int> standardCounts = {};
  Map<String, dynamic>? activeNotice;
  List allActiveAnnouncements = [];
  int bellBadgeCount = 0;

  @override
  void initState() {
    super.initState();
    fetchStudentCount();
    checkActiveNotices();
  }

  Future<void> fetchStudentCount() async {
    final url = Uri.parse('http://localhost:8000/api/students/');
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);

      final Map<String, int> counts = {};
      for (var student in data) {
        final std = (student['student_standard'] ?? 'Other').toString();
        counts[std] = (counts[std] ?? 0) + 1;
      }

      setState(() {
        studentCount = data.length.toString();
        standardCounts = counts;
      });
    } else {
      setState(() {
        studentCount = '0';
      });
    }
  }

  Future<void> checkActiveNotices() async {
    try {
      final res = await http
          .get(Uri.parse('http://localhost:8000/api/notification-logs/'));
      if (res.statusCode != 200) return;

      final List allLogs = jsonDecode(res.body);
      final String todayStr = DateTime.now().toString().split(' ')[0];

      final activeList = allLogs.where((n) {
        if ((n['channel'] ?? '').toString() != 'In-App') return false;
        if ((n['delivery_status'] ?? '').toString() != 'Active') return false;

        final String msg = (n['message'] ?? '').toString();
        if (msg.startsWith('[') && msg.contains(']')) {
          final datePart = msg.substring(1, msg.indexOf(']'));
          if (datePart.compareTo(todayStr) < 0) return false;
        }
        return true;
      }).toList().reversed.toList();

      final String rawTag = '${widget.userRole[0]}_${widget.userName}';
final String readerTag = rawTag.length > 14 ? rawTag.substring(0, 14) : rawTag;
      int unread = 0;
      Map<String, dynamic>? firstUnread;

      for (var item in activeList) {
        final int nid = item['notification_id'];
        final alreadyRead = allLogs.any((r) =>
            (r['channel'] ?? '').toString() == 'AppRead' &&
            (r['notification_type'] ?? '').toString() == 'READ_$nid' &&
            (r['recipient_number'] ?? '').toString() == readerTag);
        if (!alreadyRead) {
          unread++;
          firstUnread ??= Map<String, dynamic>.from(item);
        }
      }

      if (widget.userRole.trim().toLowerCase() != 'teacher') {
        final tAttRes = await http
            .get(Uri.parse('http://localhost:8000/api/teacher-attendance/'));
        if (tAttRes.statusCode == 200) {
          final List tAtt = jsonDecode(tAttRes.body);
          final pendingLeaves = tAtt
              .where((a) => (a['attendance_status'] ?? '')
                  .toString()
                  .startsWith('Pending'))
              .length;
          unread += pendingLeaves;
        }
      }

      if (mounted) {
        setState(() {
          allActiveAnnouncements = activeList;
          activeNotice = activeList.isNotEmpty
              ? Map<String, dynamic>.from(activeList.first)
              : null;
          bellBadgeCount = unread;
        });
        if (firstUnread != null) {
          SystemSound.play(SystemSoundType.alert);
          await _showUnreadNoticePopup(
              firstUnread, firstUnread['notification_id'], readerTag);
          if (mounted && bellBadgeCount > 0) {
              setState(() => bellBadgeCount = bellBadgeCount - 1);
            }
        }
      }
    } catch (e) {
      debugPrint('Notice check error: $e');
    }
  }

  void _openAnnouncementsDialog() {
        final String rawTag = '${widget.userRole[0]}_${widget.userName}';
    final String readerTag = rawTag.length > 14 ? rawTag.substring(0, 14) : rawTag;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active, color: Colors.indigo),
            SizedBox(width: 8),
            Text('Class Announcements'),
          ],
        ),
        content: SizedBox(
          width: 440,
          height: 360,
          child: allActiveAnnouncements.isEmpty
              ? const Center(child: Text('No active announcements right now.'))
              : ListView.builder(
                  itemCount: allActiveAnnouncements.length,
                  itemBuilder: (c, idx) {
                    final item = Map<String, dynamic>.from(
                        allActiveAnnouncements[idx]);
                    final String typeKey =
                        (item['notification_type'] ?? 'FESTIVAL').toString();
                    final theme = getThemeByKey(typeKey);
                    final String cleanMsg = (item['message'] ?? '')
                        .toString()
                        .split('||IMG:')
                        .first
                        .trim();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.color.shade700,
                          child:
                              Icon(theme.icon, color: Colors.white, size: 18),
                        ),
                        title: Text(cleanMsg,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text(
                            'Target: ${item['recipient_number'] ?? 'All Batches'}'),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _showUnreadNoticePopup(
                              item, item['notification_id'], readerTag);
                          checkActiveNotices();
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
  Future<void> _showUnreadNoticePopup(
      Map<String, dynamic> notice, int nid, String readerTag) async {
    final String typeKey =
        (notice['notification_type'] ?? 'FESTIVAL').toString();
    final theme = getThemeByKey(typeKey);
    final String rawMsg = (notice['message'] ?? '').toString();
    final String cleanMsg = rawMsg.split('||IMG:').first.trim();
    final String imgUrl = rawMsg.contains('||IMG:')
        ? rawMsg.split('||IMG:').last.trim()
        : theme.imageUrl;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: Image.network(
                  imgUrl,
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => Container(
                    height: 150,
                    color: theme.color.shade700,
                    child: Center(
                      child: Icon(theme.icon, color: Colors.white, size: 54),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.notifications_active,
                            color: theme.color.shade700),
                        const SizedBox(width: 8),
                        Text(
                          theme.label.toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: theme.color.shade800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      cleanMsg,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.check_circle),
                        label: const Text('OK, Got It'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.color.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () async {
                        Navigator.of(ctx).pop();
                        try {
                          await http.post(
                            Uri.parse(
                                'http://localhost:8000/api/notification-logs/'),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode({
                              'notification_type': 'READ_$nid',
                              'channel': 'AppRead',
                              'recipient_number': readerTag,
                              'message': 'Read by ${widget.userName}',
                              'delivery_status': 'Read',
                              'created_at': DateTime.now().toIso8601String(),
                            }),
                          );
                        } catch (e) {
                          debugPrint('Read receipt error: $e');
                        }
                      },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int getStandardRank(String std) {
    final s = std.toUpperCase().trim();
    if (s == 'JR KG') return -2;
    if (s == 'SR KG') return -1;
    return int.tryParse(s) ?? 99;
  }

  @override
  Widget build(BuildContext context) {
    final bool isTeacher = widget.userRole.trim().toLowerCase() == 'teacher';

    return Scaffold(
      appBar: AppBar(
        title: Text("Jena's Classes — ${widget.userName} (${widget.userRole})"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
              Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications),
                tooltip: 'Class Announcements & Alerts',
                onPressed: _openAnnouncementsDialog,
              ),
              if (bellBadgeCount > 0)
                Positioned(
                  right: 6,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$bellBadgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (activeNotice != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700, width: 1.5),
                ),
                child: Row(
                  children: [
                    Icon(Icons.campaign,
                        color: Colors.amber.shade900, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (activeNotice!['message'] ?? '')
                            .toString()
                            .split('||IMG:')
                            .first
                            .trim(),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
color: Colors.amber.shade900,
),
),
),
if (!isTeacher)
TextButton(
onPressed: () async {
await Navigator.push(
context,
MaterialPageRoute(
builder: (ctx) => const NoticeBoardScreen(),
),
);
checkActiveNotices();
},
child: const Text('Manage'),
),
],
),
),
Expanded(
child: GridView.extent(
maxCrossAxisExtent: 180,
crossAxisSpacing: 16,
mainAxisSpacing: 16,
children: [
InkWell(
onTap: () async {
await Navigator.push(
context,
MaterialPageRoute(
builder: (context) => const StudentsScreen(),
),
);
fetchStudentCount();
},
child: Container(
decoration: BoxDecoration(
color: Colors.indigo,
borderRadius: BorderRadius.circular(16),
),
child: Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
const Icon(Icons.people,
color: Colors.white, size: 40),
const SizedBox(height: 8),
Text(
studentCount,
style: const TextStyle(
color: Colors.white,
fontSize: 28,
fontWeight: FontWeight.bold,
),
),
const Text(
'Students',
style:
TextStyle(color: Colors.white70, fontSize: 16),
),
],
),
),
),
if (!isTeacher)
InkWell(
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => const FeesScreen(),
),
);
},
child: Container(
decoration: BoxDecoration(
color: Colors.deepOrange,
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.currency_rupee,
color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'Fees',
style: TextStyle(
color: Colors.white,
fontSize: 24,
fontWeight: FontWeight.bold,
),
),
Text(
'Report & Dues',
style: TextStyle(
color: Colors.white70, fontSize: 15),
),
],
),
),
),
if (!isTeacher)
InkWell(
onTap: () async {
final enrolled = await Navigator.push(
context,
MaterialPageRoute(
builder: (context) => StudentFormScreen(),
),
);
if (enrolled == true) {
fetchStudentCount();
}
},
child: Container(
decoration: BoxDecoration(
color: Colors.green[700],
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.person_add,
color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'Enroll',
style: TextStyle(
color: Colors.white,
fontSize: 24,
fontWeight: FontWeight.bold,
),
),
Text(
'New Student',
style: TextStyle(
color: Colors.white70, fontSize: 15),
),
],
),
),
),
InkWell(
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => const AttendanceScreen(),
),
);
},
child: Container(
decoration: BoxDecoration(
color: Colors.purple,
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.fact_check,
color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'Attendance',
style: TextStyle(
color: Colors.white,
fontSize: 22,
fontWeight: FontWeight.bold,
),
),
Text(
'Daily Roll Call',
style:
TextStyle(color: Colors.white70, fontSize: 15),
),
],
),
),
),
if (!isTeacher)
InkWell(
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) =>
const TeacherAttendanceScreen(),
),
);
},
child: Container(
decoration: BoxDecoration(
color: Colors.teal.shade700,
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.badge, color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'Teachers',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white,
fontSize: 22,
fontWeight: FontWeight.bold,
),
),
Text(
'Attendance & Tray',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white70, fontSize: 14),
),
],
),
),
),
if (!isTeacher)
InkWell(
onTap: () async {
await Navigator.push(
context,
MaterialPageRoute(
builder: (context) => const NoticeBoardScreen(),
),
);
checkActiveNotices();
},
child: Container(
decoration: BoxDecoration(
color: Colors.amber.shade800,
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.campaign, color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'Notice Board',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white,
fontSize: 21,
fontWeight: FontWeight.bold,
),
),
Text(
'Holidays & Alerts',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white70, fontSize: 14),
),
],
),
),
),
if (isTeacher)
InkWell(
onTap: () async {
final res = await http.get(
Uri.parse('http://localhost:8000/api/admin-users/'),
);
if (res.statusCode == 200 && mounted) {
final List users = jsonDecode(res.body);
final me = users.firstWhere(
(u) =>
(u['admin_name'] ?? '')
.toString()
.toUpperCase() ==
widget.userName.toUpperCase(),
orElse: () => null,
);
if (me != null && mounted) {
Navigator.push(
context,
MaterialPageRoute(
builder: (ctx) =>
TeacherAttendanceCalendarScreen(
teacher: Map<String, dynamic>.from(me),
),
),
);
}
}
},
child: Container(
decoration: BoxDecoration(
color: Colors.teal.shade700,
borderRadius: BorderRadius.circular(16),
),
child: const Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Icon(Icons.event_available,
color: Colors.white, size: 40),
SizedBox(height: 8),
Text(
'My Calendar',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white,
fontSize: 22,
fontWeight: FontWeight.bold,
),
),
Text(
'Leave & Duty Req',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white70, fontSize: 14),
),
],
),
),
),
],
),
),
],
),
),
);
}
}
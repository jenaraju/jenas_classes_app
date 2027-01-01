import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'login_screen.dart';
import 'package:flutter/services.dart';
import 'notice_board_screen.dart';

class ParentDashboardScreen extends StatefulWidget {
  final String parentName;
  final List<int> linkedStudentIds;

  const ParentDashboardScreen({
    super.key,
    required this.parentName,
    required this.linkedStudentIds,
  });

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  List myChildren = [];
  List myChildFees = [];
  List myChildAttendance = [];
  bool isLoading = true;
  List activeParentNotices = [];
int unreadNoticeCount = 0;

  @override
  void initState() {
    super.initState();
    loadParentData();
    checkParentNotices();
  }

  Future<void> loadParentData() async {
    setState(() => isLoading = true);

    final studentsRes = await http.get(Uri.parse('http://localhost:8000/api/students/'));
    final feesRes = await http.get(Uri.parse('http://localhost:8000/api/student-fee-report/'));
    final attRes = await http.get(Uri.parse('http://localhost:8000/api/attendance/'));

    if (studentsRes.statusCode == 200) {
      final List allStudents = jsonDecode(studentsRes.body);
      final List allFees = feesRes.statusCode == 200 ? jsonDecode(feesRes.body) : [];
      final List allAtt = attRes.statusCode == 200 ? jsonDecode(attRes.body) : [];

      setState(() {
        myChildren = allStudents
            .where((s) => widget.linkedStudentIds.contains(s['student_id'] ?? s['id']))
            .toList();
        myChildFees = allFees
            .where((f) => widget.linkedStudentIds.contains(f['student_id']))
            .toList();
        myChildAttendance = allAtt
            .where((a) => widget.linkedStudentIds.contains(a['student']))
            .toList();
        isLoading = false;
      });
    } else {
      setState(() => isLoading = false);
    }
  }
Future<void> checkParentNotices() async {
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

      final String readerTag = 'Parent_${widget.parentName}';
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

      if (mounted) {
        setState(() {
          activeParentNotices = activeList;
          unreadNoticeCount = unread;
        });
        if (firstUnread != null) {
          SystemSound.play(SystemSoundType.alert);
          _showParentNoticePopup(firstUnread, readerTag);
        }
      }
    } catch (e) {
      debugPrint('Parent notice check error: $e');
    }
  }

  Future<void> _showParentNoticePopup(
      Map<String, dynamic> notice, String readerTag) async {
    final int nid = notice['notification_id'];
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
          width: 400,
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
                          'CLASS ANNOUNCEMENT',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15.5,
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
                          await http.post(
                            Uri.parse(
                                'http://localhost:8000/api/notification-logs/'),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode({
                              'notification_type': 'READ_$nid',
                              'channel': 'AppRead',
                              'recipient_number': readerTag,
                              'message': 'Read by Parent ${widget.parentName}',
                              'delivery_status': 'Read',
                              'created_at': DateTime.now().toIso8601String(),
                            }),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          checkParentNotices();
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

  void _openParentNotificationsSheet() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active, color: Colors.teal),
            SizedBox(width: 8),
            Text('Class Announcements'),
          ],
        ),
        content: SizedBox(
          width: 440,
          height: 360,
          child: activeParentNotices.isEmpty
              ? const Center(child: Text('No active announcements right now.'))
              : ListView.builder(
                  itemCount: activeParentNotices.length,
                  itemBuilder: (c, idx) {
                    final item = Map<String, dynamic>.from(
                        activeParentNotices[idx]);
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
                          child: Icon(theme.icon, color: Colors.white, size: 18),
                        ),
                        title: Text(cleanMsg,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text(
                            'Batch: ${item['recipient_number'] ?? 'All Batches'}'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showParentNoticePopup(
                              item, 'Parent_${widget.parentName}');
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
  @override
  Widget build(BuildContext context) {
    final int presentCount = myChildAttendance.where((a) => a['attendance_status'] == 'Present').length;
    final int absentCount = myChildAttendance.where((a) => a['attendance_status'] == 'Absent').length;

    return Scaffold(
      appBar: AppBar(
        title: Text("Jena's Classes — Welcome, ${widget.parentName}"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
           Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications),
                tooltip: 'Class Announcements',
                onPressed: _openParentNotificationsSheet,
              ),
              if (unreadNoticeCount > 0)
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
                      '$unreadNoticeCount',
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
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('My Child Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...myChildren.map((child) => Card(
                        color: Colors.teal[50],
                        child: ListTile(
                          leading: const CircleAvatar(backgroundColor: Colors.teal, child: Icon(Icons.person, color: Colors.white)),
                          title: Text(child['student_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Std: ${child['student_standard']}  |  Batch: ${child['batch_time'] ?? 'Morning'}  |  School: ${child['school_name'] ?? '-'}'),
                        ),
                      )),
                  const SizedBox(height: 16),

                  const Text('Attendance Summary', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          color: Colors.green[50],
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Text('$presentCount', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green)),
                                const Text('Days Present'),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Card(
                          color: Colors.red[50],
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Text('$absentCount', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.red)),
                                const Text('Days Absent'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const Text('Fee Status', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...myChildFees.map((fee) {
                    final isPaid = fee['monthly_status'] == 'PAID';
                    return Card(
                      child: ListTile(
                        title: Text('${fee['student_name']} — ${fee['month_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Due: ₹${fee['fee_due']}  |  Paid: ₹${fee['total_received']}  |  Pending: ₹${fee['outstanding']}'),
                        trailing: Chip(
                          label: Text(
                            fee['monthly_status'] ?? '',
                            style: TextStyle(color: isPaid ? Colors.green[900] : Colors.red[900], fontWeight: FontWeight.bold),
                          ),
                          backgroundColor: isPaid ? Colors.green[100] : Colors.red[100],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
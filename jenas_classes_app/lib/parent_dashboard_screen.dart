import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'login_screen.dart';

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

  @override
  void initState() {
    super.initState();
    loadParentData();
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
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  List allStudents = [];
  List existingAttendance = [];
  Map<int, bool> attendanceMap = {}; // student_id -> true (Present) / false (Absent)
  bool isLoading = true;
  bool isSaving = false;

  String selectedDate = DateTime.now().toString().split(' ')[0];
  String selectedBatch = 'Morning';
  String selectedStandard = 'All';
  String searchQuery = '';

  final List<String> batches = ['ALL','Morning', 'Afternoon', 'Evening'];
  final List<String> standards = [
    'All', 'JR KG', 'SR KG', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10'
  ];

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() => isLoading = true);

    final studentsRes = await http.get(Uri.parse('http://localhost:8000/api/students/'));
    final attRes = await http.get(Uri.parse('http://localhost:8000/api/attendance/'));

    if (studentsRes.statusCode == 200 && attRes.statusCode == 200) {
      final List studentsData = jsonDecode(studentsRes.body);
      final List attData = jsonDecode(attRes.body);

      final activeStudents = studentsData.where((s) => s['status'] == 'Active').toList();

      // Match saved records by student + date + batch_time
      final Map<int, bool> tempMap = {};
      for (var s in activeStudents) {
        final int id = s['student_id'] ?? s['id'];
        final saved = attData.where(
          (a) =>
              a['student'] == id &&
              a['attendance_date'] == selectedDate &&
              a['batch_time'] == selectedBatch,
        ).toList();

        if (saved.isNotEmpty) {
          tempMap[id] = saved.first['attendance_status'] == 'Present';
        } else {
          tempMap[id] = true; // Default to Present
        }
      }

      setState(() {
        allStudents = activeStudents;
        existingAttendance = attData;
        attendanceMap = tempMap;
        isLoading = false;
      });
    } else {
      setState(() => isLoading = false);
    }
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(selectedDate) ?? DateTime.now(),
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      selectedDate = picked.toString().split(' ')[0];
      loadData();
    }
  }

  Future<void> saveAttendance(List visibleStudents) async {
    setState(() => isSaving = true);

    for (var student in visibleStudents) {
      final int studentId = student['student_id'] ?? student['id'];
      final bool isPresent = attendanceMap[studentId] ?? true;
      final String status = isPresent ? 'Present' : 'Absent';

      final existing = existingAttendance.where(
        (a) =>
            a['student'] == studentId &&
            a['attendance_date'] == selectedDate &&
            a['batch_time'] == selectedBatch,
      ).toList();

      final bodyData = jsonEncode({
        'student': studentId,
        'attendance_date': selectedDate,
        'batch_time': selectedBatch,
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

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved $selectedBatch attendance for $selectedDate!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleStudents = allStudents.where((s) {
      final matchesBatch = (s['batch_time'] ?? 'Morning') == selectedBatch;
      final matchesStd = selectedStandard == 'All' ||
          s['student_standard'].toString() == selectedStandard;
          final matchesName = (s['student_name'] ?? '')
       .toString()
       .toLowerCase()
       .contains(searchQuery.toLowerCase());
        return matchesBatch && matchesStd && matchesName;
      }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Attendance ($selectedBatch)'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Top Bar: Date + Batch + Standard
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: pickDate,
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(selectedDate),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedBatch,
                          decoration: const InputDecoration(
                            labelText: 'Batch',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(),
                          ),
                          items: batches
                              .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                              .toList(),
                          onChanged: (v) {
                            selectedBatch = v!;
                            loadData();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedStandard,
                          decoration: const InputDecoration(
                            labelText: 'Std',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(),
                          ),
                          items: standards
                              .map((std) => DropdownMenuItem(value: std, child: Text(std)))
                              .toList(),
                          onChanged: (v) => setState(() => selectedStandard = v!),
                        ),
                      ),
                    ],
                  ),
                ),
                              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 320,
                      child: TextField(
                        onChanged: (val) => setState(() => searchQuery = val),
                        decoration: const InputDecoration(
                          labelText: 'Search Student Name...',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
                ),

                // Student Checklist
                Expanded(
                  child: ListView.builder(
                    itemCount: visibleStudents.length,
                    itemBuilder: (context, index) {
                      final student = visibleStudents[index];
                      final int id = student['student_id'] ?? student['id'];
                      final bool isPresent = attendanceMap[id] ?? true;

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: CheckboxListTile(
                          value: isPresent,
                          activeColor: Colors.green,
                          title: Text(
                            student['student_name'] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('Std: ${student['student_standard']}'),
                          secondary: Chip(
                            label: Text(
                              isPresent ? 'Present' : 'Absent',
                              style: TextStyle(
                                color: isPresent ? Colors.green[900] : Colors.red[900],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            backgroundColor: isPresent ? Colors.green[100] : Colors.red[100],
                          ),
                          onChanged: (bool? checked) {
                            setState(() {
                              attendanceMap[id] = checked ?? false;
                            });
                          },
                        ),
                      );
                    },
                  ),
                ),

                // Bottom Save Button
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: isSaving ? null : () => saveAttendance(visibleStudents),
                      icon: const Icon(Icons.save),
                      label: Text(
                        isSaving
                            ? 'Saving...'
                            : 'Save $selectedBatch Attendance (${visibleStudents.length})',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                ),
              ),
            ),
          ], // <-- THIS CLOSES children: [ FROM LINE 158!
        ),
  );
}
}
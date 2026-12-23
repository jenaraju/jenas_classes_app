import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class StudentsScreen extends StatefulWidget {
  final String? filterStandard;
   const StudentsScreen({super.key, this.filterStandard});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  List allStudents = [];
  List filteredStudents = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    fetchStudents();
  }

  Future<void> fetchStudents() async {
    setState(() {
      isLoading = true;
    });

    final url = Uri.parse('http://localhost:8000/api/students/');
    final response = await http.get(url);


    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final filtered = widget.filterStandard == null
          ? data
          : data
              .where((s) => s['student_standard'].toString() == widget.filterStandard)
              .toList();
      setState(() {
        allStudents = filtered;
        filteredStudents = filtered;
        isLoading = false;
      });
    } else {
      setState(() {
        isLoading = false;
      });
      debugPrint('Error: ${response.statusCode}');
    }
  }
  Future<void> addStudent({
    required String name,
    required String standard,
    required String school,
    required String fee,
    required String guardian,
    required String mobile,
  }) async {
    final url = Uri.parse('http://localhost:8000/api/students/');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'student_name': name.toUpperCase(),
        'student_standard': standard,
        'school_name': school.toUpperCase(),
        'academic_year': '26-27',
        'admission_date': DateTime.now().toString().split(' ')[0],
        'status': 'Active',
        'monthly_fee': fee,
        'guardian_name': guardian.toUpperCase(),
        'guardian_mobile': mobile,
        'guardian_relation': 'PARENT',
        'student_address': 'CHEMBUR',
        'student_mail_id': '',
      }),
    );

    if (response.statusCode == 201) {
      fetchStudents();
    } else {
      debugPrint('Failed to add student: ${response.body}');
    }
  }

  void showAddStudentDialog() {
    final nameController = TextEditingController();
    final stdController = TextEditingController();
    final schoolController = TextEditingController();
    final feeController = TextEditingController();
    final guardianController = TextEditingController();
    final mobileController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add New Student'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Student Name'),
                ),
                TextField(
                  controller: stdController,
                  decoration: const InputDecoration(labelText: 'Standard (e.g. 5, 10, JR KG)'),
                ),
                TextField(
                  controller: schoolController,
                  decoration: const InputDecoration(labelText: 'School Name'),
                ),
                TextField(
                  controller: feeController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Monthly Fee (₹)'),
                ),
                TextField(
                  controller: guardianController,
                  decoration: const InputDecoration(labelText: 'Guardian Name'),
                ),
                TextField(
                  controller: mobileController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Guardian Mobile'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                addStudent(
                  name: nameController.text,
                  standard: stdController.text,
                  school: stdController.text,
                  fee: feeController.text,
                  guardian: guardianController.text,
                  mobile: mobileController.text,
                );
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        );
            },
    );
  }
  void filterSearch(String query) {
    setState(() {
      filteredStudents = allStudents.where((student) {
        final name = student['student_name'].toString().toLowerCase();
        final std = student['student_standard'].toString().toLowerCase();
        final school = student['school_name'].toString().toLowerCase();
        
        return name.contains(query.toLowerCase()) ||
            std.contains(query.toLowerCase());
      }).toList();
    });
  }

    Future<void> updateStudent({
    required int id,
    required String name,
    required String standard,
    required String school,
    required String fee,
    required String guardian,
    required String mobile,
  }) async {
    final url = Uri.parse('http://localhost:8000/api/students/$id/');
    final response = await http.patch(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'student_name': name.toUpperCase(),
        'student_standard': standard,
        'school_name': school,
        'monthly_fee': fee,
        'guardian_name': guardian.toUpperCase(),
        'guardian_mobile': mobile,
      }),
    );

    if (response.statusCode == 200) {
      fetchStudents();
    } else {
      debugPrint('Failed to update: ${response.body}');
    }
  }

  Future<void> deleteStudent(int id) async {
    final url = Uri.parse('http://localhost:8000/api/students/$id/');
    final response = await http.delete(url);

    if (response.statusCode == 204 || response.statusCode == 200) {
      fetchStudents();
    } else {
      debugPrint('Failed to delete: ${response.body}');
    }
  }

  void showEditStudentDialog(Map student) {
    final int studentId = student['student_id'] ?? student['id'];
    final nameController = TextEditingController(text: (student['student_name'] ?? '').toString());
    final stdController = TextEditingController(text: (student['student_standard'] ?? '').toString());
    final schoolController = TextEditingController(text: (student['school_name'] ?? '').toString());
    final feeController = TextEditingController(text: (student['monthly_fee'] ?? '').toString());
    final guardianController = TextEditingController(text: (student['guardian_name'] ?? '').toString());
    final mobileController = TextEditingController(text: (student['guardian_mobile'] ?? '').toString());
    String selectedBatch = ['Morning', 'Afternoon', 'Evening'].contains(student['batch_time'])
    ? student['batch_time']
    : 'Morning';
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Student'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Student Name'),
                ),
                  TextField(
                  controller: schoolController,
                  decoration: const InputDecoration(labelText: 'School Name'),
                ),
                TextField(
                  controller: stdController,
                  decoration: const InputDecoration(labelText: 'Standard'),
                ),
                DropdownButtonFormField<String>(
                  value: selectedBatch,
                  decoration: const InputDecoration(labelText: 'Batch Time'),
                  items: ['Morning', 'Afternoon', 'Evening']
                      .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                      .toList(),
                  onChanged: (v) => selectedBatch = v!,
                ),
                TextField(
                  controller: feeController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Monthly Fee (₹)'),
                ),
                TextField(
                  controller: guardianController,
                  decoration: const InputDecoration(labelText: 'Guardian Name'),
                ),
                TextField(
                  controller: mobileController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Guardian Mobile'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              onPressed: () {
                deleteStudent(student['student_id']);
                Navigator.pop(context);
              },
              child: const Text('Delete'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                updateStudent(
                  id: student['student_id'],
                  name: nameController.text,
                  standard: stdController.text,
                  school: stdController.text,
                  fee: feeController.text,
                  guardian: guardianController.text,
                  mobile: mobileController.text,
                );
                Navigator.pop(context);
              },
              child: const Text('Update'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Students (${filteredStudents.length})'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    onChanged: (value) => filterSearch(value),
                    decoration: const InputDecoration(
                      labelText: 'Search by Name or Standard...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filteredStudents.length,
                    itemBuilder: (context, index) {
                      final student = filteredStudents[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () => showEditStudentDialog(student),
                          leading: CircleAvatar(
                            backgroundColor: Colors.indigo,
                            child: Text(
                              student['student_name'][0],
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          title: Text(
                            student['student_name'],
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                           subtitle: Text(
                            'Std: ${student['student_standard']}  |  School: ${student['school_name'] ?? ''}  |  Guardian: ${student['guardian_name']}',
                          ),
                          trailing: Text(
                            '₹${student['monthly_fee']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
       floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo,
        onPressed: () {
          showAddStudentDialog();
        },
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
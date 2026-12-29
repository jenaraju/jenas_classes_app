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

  // ✅ Added Step 1 below bool isLoading = false;
  String selectedStandard = 'All';
  String searchQuery = '';

  final List<String> standardsList = [
    'All',
    'JR KG',
    'SR KG',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
    'BCom',
    'BSc',
    'BA',
  ];
  int getCountForStandard(String std) {
    if (std == 'All') return allStudents.length;
    return allStudents.where((student) {
      final s = (student['student_standard'] ?? '').toString().trim().toUpperCase();
      return s == std.toUpperCase();
    }).length;
  }
MaterialColor getGroupColor(String std) {
    final upper = std.toUpperCase();
    if (upper == 'ALL') return Colors.indigo;
    if (upper == 'JR KG' || upper == 'SR KG') return Colors.orange;

    // Degree courses (BCom, BSc, BA)
    if (upper.contains('BCOM') || upper.contains('BSC') || upper.contains('BA')) {
      return Colors.deepOrange;
    }

    final numStd = int.tryParse(std) ?? 0;
    if (numStd >= 1 && numStd <= 4) return Colors.teal;
    if (numStd >= 5 && numStd <= 7) return Colors.blue;
    if (numStd >= 8 && numStd <= 10) return Colors.purple;
    return Colors.brown; // Std 11 & 12 (Junior College)
  }
  @override
  void initState() {
    super.initState();
    selectedStandard = widget.filterStandard ?? 'All'; // ✅ Syncs with filterStandard if passed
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
      setState(() {
        allStudents = data;
        isLoading = false;
      });
      applyFilters();
    }
        else {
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
                  school: schoolController.text,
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
  void applyFilters() {
    setState(() {
      filteredStudents = allStudents.where((student) {
        final name = (student['student_name'] ?? '').toString().toLowerCase();
        final std = (student['student_standard'] ?? '').toString().trim();
        final school = (student['school_name'] ?? '').toString().toLowerCase();

        // 1. Match clicked standard box
        final matchesStandard =
            selectedStandard == 'All' || std.toUpperCase() == selectedStandard.toUpperCase();

        // 2. Match search bar text
        final query = searchQuery.toLowerCase();
        final matchesSearch =
            name.contains(query) ||
            std.toLowerCase().contains(query) ||
            school.contains(query);

        return matchesStandard && matchesSearch;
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
              // 1. 2-Row Standard Summary Box Bar (ABOVE Search Bar)
               SizedBox(
                height: 74,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  itemCount: standardsList.length,
                  itemBuilder: (context, index) {
                    final std = standardsList[index];
                    final count = getCountForStandard(std);
                    final isSelected = selectedStandard == std;
                    final groupColor = getGroupColor(std);

                    final isNumber = int.tryParse(std) != null;
                    final headerText = isNumber ? 'STD $std' : std.toUpperCase();

                   return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        selectedStandard = std;
                        applyFilters();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 74,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? groupColor.shade700 : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? groupColor.shade700
                                : groupColor.shade200,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isSelected
                                  ? groupColor.withOpacity(0.28)
                                  : Colors.black.withOpacity(0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Top Half: Pastel Group-Colored Header
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? groupColor.shade800
                                    : groupColor.shade50,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8.5),
                                ),
                              ),
                              child: Text(
                                headerText,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.4,
                                  color: isSelected
                                      ? Colors.white
                                      : groupColor.shade800,
                                ),
                              ),
                            ),
                            // Bottom Half: Bold Group-Colored Student Count
                            Expanded(
                              child: Center(
                                child: Text(
                                  '$count',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: isSelected
                                        ? Colors.white
                                        : groupColor.shade700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // 2. Search Bar (BELOW the Standard Summary Box Bar)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: TextField(
                  onChanged: (value) {
                    searchQuery = value;
                    applyFilters();
                  },
                  decoration: const InputDecoration(
                    labelText: 'Search by Name, Standard, or School...',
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
                          'Std: ${student['student_standard'] ?? '-'}  |  Batch: ${student['batch_time'] ?? 'Morning'}  |  School: ${student['school_name'] ?? '-'}  |  Guardian: ${student['guardian_name'] ?? '-'}',
                        ),
                          trailing: Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      '₹${student['monthly_fee'] ?? '0.00'}',
      style: const TextStyle(
        color: Colors.green,
        fontWeight: FontWeight.bold,
        fontSize: 14,
      ),
    ),
    PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Colors.grey),
      onSelected: (value) {
        if (value == 'edit') {
          showEditStudentDialog(student);
        } else if (value == 'delete') {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Delete Student'),
              content: Text(
                'Are you sure you want to delete ${student['student_name']}?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    final id = student['student_id'] ?? student['id'];
                    deleteStudent(id);
                  },
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit, color: Colors.indigo, size: 20),
              SizedBox(width: 8),
              Text('Edit'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, color: Colors.red, size: 20),
              SizedBox(width: 8),
              Text('Delete', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    ),
  ],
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
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class StudentFormScreen extends StatefulWidget {
  final Map? student; // null = New Enrollment, Map = Edit Existing Student
  const StudentFormScreen({super.key, this.student});

  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  bool isSaving = false;

  late TextEditingController nameController;
  late TextEditingController schoolController;
  late TextEditingController feeController;
  late TextEditingController guardianController;
  late TextEditingController mobileController;
  late TextEditingController emailController;
  late TextEditingController addressController;
  late TextEditingController admissionDateController;
  late TextEditingController leavingDateController;
  late TextEditingController academicYearController;
  late TextEditingController batchTimingController;

  String selectedStandard = '1';
  String selectedBatch = 'Morning';
  String selectedRelation = 'MOTHER';
  String selectedStatus = 'Active';

  final List<String> standards = [
    'JR KG', 'SR KG', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10',
    '11', '12', 'BCom', 'BSc', 'BA'
  ];
  final List<String> batches = ['Morning', 'Afternoon', 'Evening', 'Custom'];
  final List<String> relations = ['MOTHER', 'FATHER', 'GUARDIAN', 'PARENT'];
  final List<String> statuses = ['Active', 'Inactive'];

  String getDefaultTiming(String shift) {
    if (shift == 'Morning') return '9:30 AM - 11:30 AM';
    if (shift == 'Afternoon') return '5:00 PM - 7:00 PM';
    if (shift == 'Evening') return '7:00 PM - 9:00 PM';
    return '';
  }
 
  @override
  void initState() {
    super.initState();
    final s = widget.student;
    nameController = TextEditingController(text: (s?['student_name'] ?? '').toString());
    schoolController = TextEditingController(text: (s?['school_name'] ?? '').toString());
    feeController = TextEditingController(text: (s?['monthly_fee'] ?? '').toString());
    guardianController = TextEditingController(text: (s?['guardian_name'] ?? '').toString());
    mobileController = TextEditingController(text: (s?['guardian_mobile'] ?? '').toString());
    emailController = TextEditingController(text: (s?['student_mail_id'] ?? '').toString());
    addressController = TextEditingController(text: (s?['student_address'] ?? 'CHEMBUR').toString());
    batchTimingController = TextEditingController(text: '9:30 AM - 11:30 AM');
    admissionDateController = TextEditingController(
      text: (s?['admission_date'] ?? DateTime.now().toString().split(' ')[0]).toString(),
    );
    leavingDateController = TextEditingController(text: (s?['leaving_date'] ?? '').toString());
    academicYearController = TextEditingController(text: (s?['academic_year'] ?? '26-27').toString());

    if (s != null) {
      if (standards.contains(s['student_standard'])) {
        selectedStandard = s['student_standard'];
      }
      final rel = (s['guardian_relation'] ?? '').toString().toUpperCase();
      if (relations.contains(rel)) {
        selectedRelation = rel;
      }
      if (statuses.contains(s['status'])) {
        selectedStatus = s['status'];
      }
        final rawBatch = (s['batch_time'] ?? 'Morning').toString().trim();
      if (rawBatch.contains('(') && rawBatch.endsWith(')')) {
        final idx = rawBatch.indexOf('(');
        final shiftPart = rawBatch.substring(0, idx).trim();
        final timePart = rawBatch.substring(idx + 1, rawBatch.length - 1).trim();
        selectedBatch = batches.contains(shiftPart) ? shiftPart : 'Custom';
        batchTimingController.text = timePart;
      } else if (batches.contains(rawBatch)) {
        selectedBatch = rawBatch;
        batchTimingController.text = getDefaultTiming(rawBatch);
      } else {
        selectedBatch = 'Morning';
        batchTimingController.text = getDefaultTiming('Morning');
      }
    }
    fetchSubjectSetup(); 
  }
    List<dynamic> allSubjects = [];
  List<dynamic> standardMappings = [];
  List<int> selectedSubjectIds = [];
  dynamic currentAcademicYearId = '26-27';
  bool isLoadingSubjects = false;

  bool isCollegeOrDegree(String std) {
    final s = std.toUpperCase();
    return s == '11' || s == '12' || s == 'BCOM' || s == 'BSC' || s == 'BA';
  }

  Future<void> fetchSubjectSetup() async {
    setState(() => isLoadingSubjects = true);
    try {
      final subRes = await http.get(Uri.parse('http://localhost:8000/api/subjects/'));
      final mapRes = await http.get(Uri.parse('http://localhost:8000/api/StandardSubjects/'));
      final yearRes = await http.get(Uri.parse('http://localhost:8000/api/AcademicYears/'));

      if (subRes.statusCode == 200) {
        allSubjects = jsonDecode(subRes.body);
      }
      if (mapRes.statusCode == 200) {
        standardMappings = jsonDecode(mapRes.body);
      }
      if (yearRes.statusCode == 200) {
        final years = jsonDecode(yearRes.body) as List;
        if (years.isNotEmpty) {
          final match = years.firstWhere(
            (y) => (y['academic_year'] ?? y['year_name'] ?? '').toString().contains('26-27'),
            orElse: () => years.last,
          );
          currentAcademicYearId = match['academic_year_id'] ?? match['id'] ?? match['academic_year'] ?? '26-27';
        }
      }

      // If editing an existing student, load their saved subjects
      if (widget.student != null) {
        final studentId = widget.student!['student_id'] ?? widget.student!['id'];
        final stuSubRes = await http.get(Uri.parse('http://localhost:8000/api/StudentSubjects/'));
        if (stuSubRes.statusCode == 200) {
          final allStuSubs = jsonDecode(stuSubRes.body) as List;
          selectedSubjectIds = allStuSubs
              .where((row) => row['student'].toString() == studentId.toString())
              .map<int>((row) => int.parse(row['subject'].toString()))
              .toList();
        }
      } else {
        // New enrollment: auto-assign subjects for default standard ('1')
        autoAssignSubjectsForStandard(selectedStandard);
      }
    } catch (e) {
      debugPrint('Error loading subjects: $e');
    }
    if (mounted) setState(() => isLoadingSubjects = false);
  }

  void autoAssignSubjectsForStandard(String std) {
    if (isCollegeOrDegree(std)) {
      selectedSubjectIds = [];
      return;
    }
    // Find all subject IDs mapped to this standard in StandardSubjects
    final mappedIds = standardMappings
        .where((m) => (m['student_standard'] ?? m['standard'] ?? '').toString().trim().toUpperCase() == std.toUpperCase())
        .map<int>((m) => int.parse(m['subject'].toString()))
        .toList();

    selectedSubjectIds = mappedIds;
  }
    void openSubjectPickerDialog() {
    String popupSearch = '';
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filteredSubs = allSubjects.where((sub) {
              final name = (sub['subject_name'] ?? '').toString().toLowerCase();
              return name.contains(popupSearch.toLowerCase());
            }).toList();

            return AlertDialog(
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Subjects ($selectedStandard)',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${selectedSubjectIds.length} picked',
                    style: const TextStyle(fontSize: 13, color: Colors.indigo),
                  ),
                ],
              ),
              content: SizedBox(
                width: 400,
                height: 380,
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search subject (e.g. Accounts, Maths)...',
                        prefixIcon: Icon(Icons.search, size: 20),
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        setDialogState(() => popupSearch = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filteredSubs.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final sub = filteredSubs[index];
                          final int subId = sub['subject_id'] ?? sub['id'];
                          final String subName = (sub['subject_name'] ?? '').toString();
                          final bool isChecked = selectedSubjectIds.contains(subId);

                          return CheckboxListTile(
                            dense: true,
                            activeColor: Colors.indigo,
                            title: Text(
                              subName,
                              style: TextStyle(
                                fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            value: isChecked,
                            onChanged: (bool? val) {
                              setDialogState(() {
                                if (val == true) {
                                  selectedSubjectIds.add(subId);
                                } else {
                                  selectedSubjectIds.remove(subId);
                                }
                              });
                              setState(() {});
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setDialogState(() => selectedSubjectIds.clear());
                    setState(() {});
                  },
                  child: const Text('Clear All', style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }
  Future<void> pickDate(TextEditingController controller) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        controller.text = picked.toString().split(' ')[0];
      });
    }
  }

  Future<void> saveStudent() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isSaving = true);
    final isEdit = widget.student != null;
    final int? studentId = widget.student?['student_id'] ?? widget.student?['id'];

    final url = isEdit
        ? Uri.parse('http://localhost:8000/api/students/$studentId/')
        : Uri.parse('http://localhost:8000/api/students/');

    final bodyData = jsonEncode({
      'student_name': nameController.text.trim().toUpperCase(),
      'student_standard': selectedStandard,
       'batch_time': batchTimingController.text.trim().isNotEmpty
          ? '$selectedBatch (${batchTimingController.text.trim()})'
          : selectedBatch,
      'school_name': schoolController.text.trim().toUpperCase(),
      'academic_year': academicYearController.text.trim(),
      'admission_date': admissionDateController.text.trim(),
      'leaving_date': leavingDateController.text.trim().isEmpty
          ? null
          : leavingDateController.text.trim(),
      'monthly_fee': feeController.text.trim(),
      'guardian_name': guardianController.text.trim().toUpperCase(),
      'guardian_relation': selectedRelation,
      'guardian_mobile': mobileController.text.trim(),
      'student_mail_id': emailController.text.trim(),
      'student_address': addressController.text.trim().toUpperCase(),
      'status': selectedStatus,
    });

    final response = isEdit
        ? await http.patch(url, headers: {'Content-Type': 'application/json'}, body: bodyData)
        : await http.post(url, headers: {'Content-Type': 'application/json'}, body: bodyData);

    setState(() => isSaving = false);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final savedStudent = jsonDecode(response.body);
      final savedStudentId = savedStudent['student_id'] ?? savedStudent['id'] ?? studentId;
      final todayStr = DateTime.now().toIso8601String().split('T')[0];

      // Agar Edit kar rahe hain, toh purane subjects pehle delete karein taaki duplicate na bane
      if (isEdit && savedStudentId != null) {
        final existingRes = await http.get(Uri.parse('http://localhost:8000/api/StudentSubjects/'));
        if (existingRes.statusCode == 200) {
          final existingList = jsonDecode(existingRes.body) as List;
          for (final item in existingList) {
            if (item['student'].toString() == savedStudentId.toString()) {
              final rowId = item['student_subject_id'] ?? item['id'];
              if (rowId != null) {
                await http.delete(Uri.parse('http://localhost:8000/api/StudentSubjects/$rowId/'));
              }
            }
          }
        }
      }

      // Har selected subject ko /api/StudentSubjects/ mein POST karein
      for (final subId in selectedSubjectIds) {
        await http.post(
          Uri.parse('http://localhost:8000/api/StudentSubjects/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'student_standard': selectedStandard,
            'assigned_date': todayStr,
            'student': savedStudentId,
            'subject': subId,
            'academic_year': currentAcademicYearId,
          }),
        );
      }

      if (mounted) Navigator.pop(context, true);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving: ${response.body}')),
        );
      }
    }
  }

  Future<void> deleteStudent() async {
    final int? studentId = widget.student?['student_id'] ?? widget.student?['id'];
    if (studentId == null) return;

    final response = await http.delete(
      Uri.parse('http://localhost:8000/api/students/$studentId/'),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.student != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Student Details' : 'Student Enrollment Form'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          if (isEdit)
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: 'Delete Student',
              onPressed: deleteStudent,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Student Information', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Student Full Name *', border: OutlineInputBorder()),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: selectedStandard,
                          decoration: const InputDecoration(labelText: 'Standard *', border: OutlineInputBorder()),
                          items: standards.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                          onChanged: (v) {
                      if (v != null) {
    setState(() {
      selectedStandard = v;
      autoAssignSubjectsForStandard(v);
    });
  }
}
                        ),
                      ),
                      const SizedBox(width: 12),
                     Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedBatch,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Batch *',
                    border: OutlineInputBorder(),
                  ),
                  items: batches
                      .map((b) => DropdownMenuItem(
                            value: b,
                            child: Text(b, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        selectedBatch = v;
                        batchTimingController.text = getDefaultTiming(v);
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: batchTimingController,
                  decoration: const InputDecoration(
                    labelText: 'Batch Timing',
                    hintText: 'e.g. 9:30 AM - 11:30 AM',
                    prefixIcon: Icon(Icons.access_time, size: 18),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),


                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: academicYearController,
                          decoration: const InputDecoration(labelText: 'Academic Year', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: schoolController,
                    decoration: const InputDecoration(labelText: 'School Name', border: OutlineInputBorder()),
                  ),
                    const SizedBox(height: 12),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: isCollegeOrDegree(selectedStandard)
                      ? 'Selected Subjects ($selectedStandard) *'
                      : 'Assigned Subjects (Auto-Filled for Std $selectedStandard)',
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: selectedSubjectIds.isEmpty
                          ? Text(
                              'No subjects selected yet — click + Pick Subjects',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            )
                          : Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: selectedSubjectIds.map((id) {
                                final subObj = allSubjects.firstWhere(
                                  (s) => (s['subject_id'] ?? s['id']) == id,
                                  orElse: () => {'subject_name': 'Subject #$id'},
                                );
                                return Chip(
                                  label: Text(
                                    subObj['subject_name'].toString(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  backgroundColor: Colors.indigo,
                                  deleteIcon: const Icon(Icons.close, size: 15, color: Colors.white),
                                  onDeleted: () {
                                    setState(() => selectedSubjectIds.remove(id));
                                  },
                                  visualDensity: VisualDensity.compact,
                                );
                              }).toList(),
                            ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: openSubjectPickerDialog,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Pick Subjects'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.indigo,
                        side: const BorderSide(color: Colors.indigo),
                      ),
                    ),
                  ],
                ),
              ),
                  const SizedBox(height: 20),
                  const Text('Admission & Fee Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: admissionDateController,
                          readOnly: true,
                          onTap: () => pickDate(admissionDateController),
                          decoration: const InputDecoration(
                            labelText: 'Admission Date *',
                            suffixIcon: Icon(Icons.calendar_today),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: leavingDateController,
                          readOnly: true,
                          onTap: () => pickDate(leavingDateController),
                          decoration: const InputDecoration(
                            labelText: 'Leaving Date (Optional)',
                            suffixIcon: Icon(Icons.calendar_today),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: feeController,
                          keyboardType: TextInputType.number,

decoration: const InputDecoration(labelText: 'Monthly Fee (₹) *', border: OutlineInputBorder()),
validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
),
),
const SizedBox(width: 12),
Expanded(
child: DropdownButtonFormField(
value: selectedStatus,
decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
items: statuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
onChanged: (v) => setState(() => selectedStatus = v!),
),
),
],
),
const SizedBox(height: 20),
const Text('Guardian & Contact Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
const SizedBox(height: 12),
Row(
children: [
Expanded(
flex: 2,
child: TextFormField(
controller: guardianController,
decoration: const InputDecoration(labelText: 'Guardian Name', border: OutlineInputBorder()),
),
),
const SizedBox(width: 12),
Expanded(
child: DropdownButtonFormField(
value: selectedRelation,
decoration: const InputDecoration(labelText: 'Relation', border: OutlineInputBorder()),
items: relations.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
onChanged: (v) => setState(() => selectedRelation = v!),
),
),
],
),
const SizedBox(height: 12),
Row(
children: [
Expanded(
  child: TextFormField(
  controller: mobileController,
  keyboardType: TextInputType.phone,
  decoration: const InputDecoration(
  labelText: 'Guardian Mobile *',
  border: OutlineInputBorder(),
  ),
  validator: (v) {
  if (v == null || v.trim().isEmpty) return 'Mobile number is required';
  if (v.trim().length < 10) return 'Enter a valid 10-digit number';
  return null;
     },
    ),
  ),
const SizedBox(width: 12),
Expanded(
child: TextFormField(
controller: emailController,
keyboardType: TextInputType.emailAddress,
decoration: const InputDecoration(labelText: 'Email ID', border: OutlineInputBorder()),
),
),
],
),
const SizedBox(height: 12),
TextFormField(
controller: addressController,
maxLines: 2,
decoration: const InputDecoration(labelText: 'Residential Address', border: OutlineInputBorder()),
),
const SizedBox(height: 24),
SizedBox(
height: 50,
child: ElevatedButton(
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
),
onPressed: isSaving ? null : saveStudent,
child: Text(
isSaving ? 'Saving...' : (isEdit ? 'Update Student' : 'Enroll Student'),
style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
),
),
),
],
),
),
),
),
),
);
}
}

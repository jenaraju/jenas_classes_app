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

  String selectedStandard = '1';
  String selectedBatch = 'Morning';
  String selectedRelation = 'MOTHER';
  String selectedStatus = 'Active';

  final List<String> standards = [
    'JR KG', 'SR KG', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10'
  ];
  final List<String> batches = ['Morning', 'Afternoon', 'Evening'];
  final List<String> relations = ['MOTHER', 'FATHER', 'GUARDIAN', 'PARENT'];
  final List<String> statuses = ['Active', 'Inactive'];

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
      if (batches.contains(s['batch_time'])) {
  selectedBatch = s['batch_time'];
      }
    } 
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
      'batch_time': selectedBatch,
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
                          onChanged: (v) => setState(() => selectedStandard = v!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                        value: selectedBatch,
                        decoration: const InputDecoration(labelText: 'Batch *', border: OutlineInputBorder()),
                        items: batches.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                        onChanged: (v) => setState(() => selectedBatch = v!),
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

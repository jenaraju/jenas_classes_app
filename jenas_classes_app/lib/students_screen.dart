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
      final s =
          (student['student_standard'] ?? '').toString().trim().toUpperCase();
      return s == std.toUpperCase();
    }).length;
  }

  MaterialColor getGroupColor(String std) {
    final upper = std.toUpperCase();
    if (upper == 'ALL') return Colors.indigo;
    if (upper == 'JR KG' || upper == 'SR KG') return Colors.orange;

    if (upper.contains('BCOM') ||
        upper.contains('BSC') ||
        upper.contains('BA')) {
      return Colors.deepOrange;
    }

    final numStd = int.tryParse(std) ?? 0;
    if (numStd >= 1 && numStd <= 4) return Colors.teal;
    if (numStd >= 5 && numStd <= 7) return Colors.blue;
    if (numStd >= 8 && numStd <= 10) return Colors.purple;
    return Colors.brown;
  }

  final List<String> batchOptions = [
    'Morning (9:30 AM - 11:30 AM)',
    'Afternoon (5:00 PM - 7:00 PM)',
    'Evening (7:00 PM - 9:00 PM)',
  ];

  String normalizeBatch(dynamic rawBatch) {
    final b = (rawBatch ?? '').toString().trim();
    if (batchOptions.contains(b)) return b;
    if (b == 'Afternoon' || b.startsWith('Afternoon')) return batchOptions[1];
    if (b == 'Evening' || b.startsWith('Evening')) return batchOptions[2];
    return batchOptions[0];
  }

  String selectedBatchFilter = 'ALL';
  bool isQuickBatchMode = false;
  final Map<int, String> pendingBatchSelections = {};

  int getBatchCount(String shiftPrefix) {
    return allStudents.where((s) {
      final b = normalizeBatch(s['batch_time']);
      return b.startsWith(shiftPrefix);
    }).length;
  }

  void toggleRowBatchCheckbox(int id, String batchLabel) {
    setState(() {
      if (pendingBatchSelections[id] == batchLabel) {
        pendingBatchSelections.remove(id);
      } else {
        pendingBatchSelections[id] = batchLabel;
      }
    });
  }

  void toggleSelectAllVisible(String defaultBatchLabel) {
    setState(() {
      final visibleIds = filteredStudents
          .map<int>((s) => s['student_id'] ?? s['id'])
          .toList();

      final allTicked = visibleIds.isNotEmpty &&
          visibleIds.every((id) => pendingBatchSelections.containsKey(id));

      if (allTicked) {
        for (final id in visibleIds) {
          pendingBatchSelections.remove(id);
        }
      } else {
        for (final id in visibleIds) {
          pendingBatchSelections[id] = defaultBatchLabel;
        }
      }
    });
  }

  Future<void> saveAllPendingBatches() async {
    if (pendingBatchSelections.isEmpty) return;

    final List<String> alreadyAssignedNames = [];
    for (final entry in pendingBatchSelections.entries) {
      final stu = allStudents.firstWhere(
        (s) => (s['student_id'] ?? s['id']) == entry.key,
        orElse: () => null,
      );
      if (stu != null) {
        final currentSaved = normalizeBatch(stu['batch_time']);
        if (currentSaved == entry.value) {
          alreadyAssignedNames
              .add('${stu['student_name']} (${entry.value.split(' ').first})');
        }
      }
    }

    if (alreadyAssignedNames.isNotEmpty) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 26),
              SizedBox(width: 8),
              Text('Already Assigned!'),
            ],
          ),
          content: Text(
            'These student(s) are already assigned to the selected batch:\n\n• ${alreadyAssignedNames.join('\n• ')}\n\nPlease untick them first and then click Save / Assign.',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final int count = pendingBatchSelections.length;
    final updates = Map<int, String>.from(pendingBatchSelections);

    setState(() {
      for (final entry in updates.entries) {
        final stu = allStudents.firstWhere(
          (s) => (s['student_id'] ?? s['id']) == entry.key,
          orElse: () => null,
        );
        if (stu != null) {
          stu['batch_time'] = entry.value;
        }
      }
      pendingBatchSelections.clear();
      applyFilters();
    });

    for (final entry in updates.entries) {
      try {
        await http.patch(
          Uri.parse('http://localhost:8000/api/students/${entry.key}/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'batch_time': entry.value}),
        );
      } catch (e) {
        debugPrint('Batch save error for ${entry.key}: $e');
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('Your $count student(s) are saved in their new batches!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    selectedStandard = widget.filterStandard ?? 'All';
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
                  decoration: const InputDecoration(
                      labelText: 'Standard (e.g. 5, 10, JR KG)'),
                ),
                TextField(
                  controller: schoolController,
                  decoration: const InputDecoration(labelText: 'School Name'),
                ),
                TextField(
                  controller: feeController,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Monthly Fee (₹)'),
                ),
                TextField(
                  controller: guardianController,
                  decoration: const InputDecoration(labelText: 'Guardian Name'),
                ),
                TextField(
                  controller: mobileController,
                  keyboardType: TextInputType.phone,
                  decoration:
                      const InputDecoration(labelText: 'Guardian Mobile'),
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
final matchesStandard = selectedStandard == 'All' ||
std.toUpperCase() == selectedStandard.toUpperCase();
final query = searchQuery.toLowerCase();
final matchesSearch = name.contains(query) ||
std.toLowerCase().contains(query) ||
school.contains(query);
final batch = normalizeBatch(student['batch_time']);
final matchesBatch = selectedBatchFilter == 'ALL' ||
batch.startsWith(selectedBatchFilter);
return matchesStandard && matchesSearch && matchesBatch;
}).toList();
});
}
Future updateStudent({
required int id,
required String name,
required String standard,
required String school,
required String fee,
required String guardian,
required String mobile,
required String batchTime,
}) async {
final url = Uri.parse('http://localhost:8000/api/students/$id/');
final response = await http.patch(
url,
headers: {'Content-Type': 'application/json'},
body: jsonEncode({
'student_name': name.toUpperCase(),
'student_standard': standard,
'school_name': school.toUpperCase(),
'monthly_fee': fee,
'guardian_name': guardian.toUpperCase(),
'guardian_mobile': mobile,
'batch_time': batchTime,
}),
);
if (response.statusCode == 200) {
fetchStudents();
} else {
debugPrint('Failed to update: ${response.body}');
}
}
Future deleteStudent(int id) async {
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
final nameController =
TextEditingController(text: (student['student_name'] ?? '').toString());
final stdController = TextEditingController(
text: (student['student_standard'] ?? '').toString());
final schoolController =
TextEditingController(text: (student['school_name'] ?? '').toString());
final feeController =
TextEditingController(text: (student['monthly_fee'] ?? '').toString());
final guardianController = TextEditingController(
text: (student['guardian_name'] ?? '').toString());
final mobileController = TextEditingController(
text: (student['guardian_mobile'] ?? '').toString());
String selectedBatch = normalizeBatch(student['batch_time']);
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
DropdownButtonFormField(
value: selectedBatch,
decoration: const InputDecoration(labelText: 'Batch Time'),
items: batchOptions
.map((b) => DropdownMenuItem(value: b, child: Text(b)))
.toList(),
onChanged: (v) => selectedBatch = v!,
),
TextField(
controller: feeController,
keyboardType: TextInputType.number,
decoration:
const InputDecoration(labelText: 'Monthly Fee (₹)'),
),
TextField(
controller: guardianController,
decoration: const InputDecoration(labelText: 'Guardian Name'),
),
TextField(
controller: mobileController,
keyboardType: TextInputType.phone,
decoration:
const InputDecoration(labelText: 'Guardian Mobile'),
),
],
),
),
actions: [
TextButton(
style: TextButton.styleFrom(foregroundColor: Colors.red),
onPressed: () {
deleteStudent(studentId);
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
id: studentId,
name: nameController.text,
standard: stdController.text,
school: schoolController.text,
fee: feeController.text,
guardian: guardianController.text,
mobile: mobileController.text,
batchTime: selectedBatch,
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
Widget _buildTopBatchCard(
String shift, String timing, int count, MaterialColor color) {
final bool isSelected = selectedBatchFilter == shift;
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
child: Icon(Icons.auto_awesome, color: Colors.white70, size: 14),
),
],
);
}
}
return Expanded(
child: InkWell(
onTap: () {
setState(() {
selectedBatchFilter = isSelected ? 'ALL' : shift;
applyFilters();
});
},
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
Widget _buildRowBatchCheckbox(dynamic student, String shortLabel,
String fullBatch, MaterialColor color) {
final int id = student['student_id'] ?? student['id'];
final String savedBatch = normalizeBatch(student['batch_time']);
final bool isCurrentlySavedHere = savedBatch == fullBatch;
final bool isChecked = pendingBatchSelections[id] == fullBatch;
return InkWell(
onTap: () => toggleRowBatchCheckbox(id, fullBatch),
borderRadius: BorderRadius.circular(6),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
Row(
mainAxisSize: MainAxisSize.min,
children: [
SizedBox(
width: 24,
height: 24,
child: Checkbox(
activeColor: color.shade700,
value: isChecked,
onChanged: (_) => toggleRowBatchCheckbox(id, fullBatch),
),
),
Text(
shortLabel,
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 12,
color: isCurrentlySavedHere ? color.shade800 : Colors.black87,
),
),
],
),
if (isCurrentlySavedHere)
Container(
padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
decoration: BoxDecoration(
color: Colors.green.shade600,
borderRadius: BorderRadius.circular(4),
),
child: const Text(
'Saved',
style: TextStyle(
color: Colors.white,
fontSize: 9,
fontWeight: FontWeight.bold,
),
),
),
],
),
);
}
Widget _buildStudentProfileCard(dynamic student) {
final String name = (student['student_name'] ?? '').toString();
final String std = (student['student_standard'] ?? '-').toString();
final String guardian = (student['guardian_name'] ?? '-').toString();
final String fee = (student['monthly_fee'] ?? '0').toString();
final String fullBatch = normalizeBatch(student['batch_time']);
final String shortBatch = fullBatch.split(' ').first;
final MaterialColor accentColor = shortBatch == 'Morning'
? Colors.orange
: shortBatch == 'Afternoon'
? Colors.teal
: Colors.indigo;
return Card(
elevation: 1,
margin: EdgeInsets.zero,
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(12),
side: BorderSide(color: Colors.grey.shade200),
),
child: InkWell(
onTap: () => showEditStudentDialog(student),
borderRadius: BorderRadius.circular(12),
child: Container(
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(12),
border: Border(
left: BorderSide(color: accentColor.shade600, width: 4),
),
),
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
child: Row(
children: [
CircleAvatar(
radius: 20,
backgroundColor: accentColor.shade100,
child: Text(
name.isNotEmpty ? name[0].toUpperCase() : '?',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 16,
color: accentColor.shade900,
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
fontWeight: FontWeight.bold,
fontSize: 14,
color: Colors.black87,
),
),
const SizedBox(height: 4),
Row(
children: [
Container(
padding: const EdgeInsets.symmetric(
horizontal: 6, vertical: 2),
decoration: BoxDecoration(
color: Colors.indigo.shade50,
borderRadius: BorderRadius.circular(6),
),
child: Text(
'Std: $std',
style: TextStyle(
fontSize: 11,
fontWeight: FontWeight.bold,
color: Colors.indigo.shade800,
),
),
),
const SizedBox(width: 6),
Container(
padding: const EdgeInsets.symmetric(
horizontal: 6, vertical: 2),
decoration: BoxDecoration(
color: accentColor.shade50,
borderRadius: BorderRadius.circular(6),
),
child: Text(
shortBatch,
style: TextStyle(
fontSize: 11,
fontWeight: FontWeight.bold,
color: accentColor.shade800,
),
),
),
const SizedBox(width: 6),
Expanded(
child: Text(
'Guardian: $guardian',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: TextStyle(
fontSize: 11.5,
color: Colors.grey.shade700,
),
),
),
],
),
],
),
),
const SizedBox(width: 8),
if (isQuickBatchMode)
Row(
mainAxisSize: MainAxisSize.min,
children: [
_buildRowBatchCheckbox(
student, 'M', batchOptions[0], Colors.orange),
const SizedBox(width: 4),
_buildRowBatchCheckbox(
student, 'A', batchOptions[1], Colors.teal),
const SizedBox(width: 4),
_buildRowBatchCheckbox(
student, 'E', batchOptions[2], Colors.indigo),
],
)
else
Row(
mainAxisSize: MainAxisSize.min,
children: [
Container(
padding: const EdgeInsets.symmetric(
horizontal: 8, vertical: 4),
decoration: BoxDecoration(
color: Colors.green.shade50,
borderRadius: BorderRadius.circular(12),
border: Border.all(color: Colors.green.shade300),
),
child: Text(
'₹$fee / mo',
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: 12,
color: Colors.green.shade800,
),
),
),
const SizedBox(width: 4),
IconButton(
visualDensity: VisualDensity.compact,
padding: EdgeInsets.zero,
constraints: const BoxConstraints(),
icon: Icon(Icons.more_vert,
color: Colors.grey.shade600, size: 20),
onPressed: () => showEditStudentDialog(student),
),
],
),
],
),
),
),
);
}
  @override
  Widget build(BuildContext context) {
    Widget buildStandardPill(String std) {
      final int count = getCountForStandard(std);
      final bool isSelected = selectedStandard == std;
      final MaterialColor groupColor = getGroupColor(std);
      final bool isNumber = int.tryParse(std) != null;
      final String label = isNumber ? 'STD $std' : std.toUpperCase();

      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          selectedStandard = std;
          applyFilters();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? groupColor.shade700 : groupColor.shade50,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? groupColor.shade800 : groupColor.shade200,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : groupColor.shade900,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : groupColor.shade600,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? groupColor.shade900 : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: Text('Students (${filteredStudents.length})'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() => isQuickBatchMode = !isQuickBatchMode);
            },
            icon: Icon(
              isQuickBatchMode ? Icons.check_circle : Icons.schedule,
              color: Colors.white,
              size: 18,
            ),
            label: Text(
              isQuickBatchMode ? 'Done Batches' : 'Assign Batches',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: showAddStudentDialog,
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final bool isWide = constraints.maxWidth >= 820;

                final rightWorkspace = Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                      child: Row(
                        children: [
                          _buildTopBatchCard('Morning', '9:30 - 11:30',
                              getBatchCount('Morning'), Colors.orange),
                          const SizedBox(width: 10),
                          _buildTopBatchCard('Afternoon', '5:00 - 7:00',
                              getBatchCount('Afternoon'), Colors.teal),
                          const SizedBox(width: 10),
                          _buildTopBatchCard('Evening', '7:00 - 9:00',
                              getBatchCount('Evening'), Colors.indigo),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: TextField(
                        onChanged: (value) {
                          searchQuery = value;
                          applyFilters();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Search by Name, Standard, or School...',
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (isQuickBatchMode)
                      Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () => toggleSelectAllVisible(
                                selectedBatchFilter == 'Afternoon'
                                    ? 'Afternoon (5:00 PM - 7:00 PM)'
                                    : selectedBatchFilter == 'Evening'
                                        ? 'Evening (7:00 PM - 9:00 PM)'
                                        : 'Morning (9:30 AM - 11:30 AM)',
                              ),
                              icon: const Icon(Icons.select_all, size: 18),
                              label: const Text('Select / Unselect All'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: pendingBatchSelections.isEmpty
                                  ? null
                                  : saveAllPendingBatches,
                              icon: const Icon(Icons.save, size: 18),
                              label: const Text('Save / Assign'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.indigo,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final int cols = box.maxWidth >= 640 ? 2 : 1;
                          return GridView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 72),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              mainAxisExtent: 74,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 8,
                            ),
                            itemCount: filteredStudents.length,
                            itemBuilder: (context, index) =>
                                _buildStudentProfileCard(
                                    filteredStudents[index]),
                          );
                        },
                      ),
                    ),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 235,
                        margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.filter_list,
                                    size: 16, color: Colors.indigo.shade700),
                                const SizedBox(width: 6),
                                Text(
                                  'STANDARDS',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
letterSpacing: 0.6,
color: Colors.indigo.shade900,
),
),
],
),
const Divider(height: 16),
Expanded(
child: GridView.builder(
gridDelegate:
const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 2,
mainAxisExtent: 44,
crossAxisSpacing: 6,
mainAxisSpacing: 8,
),
itemCount: standardsList.length,
itemBuilder: (context, index) =>
buildStandardPill(standardsList[index]),
),
),
],
),
),
Expanded(child: rightWorkspace),
],
);
} else {
return Column(
children: [
SizedBox(
height: 46,
child: ListView.separated(
scrollDirection: Axis.horizontal,
padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
itemCount: standardsList.length,
separatorBuilder: (_, __) => const SizedBox(width: 6),
itemBuilder: (context, index) => SizedBox(
width: 105,
child: buildStandardPill(standardsList[index]),
),
),
),
Expanded(child: rightWorkspace),
],
);
}
},
),
);
}
}
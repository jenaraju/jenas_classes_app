import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'students_screen.dart';
import 'fees_screen.dart';
import 'student_form_screen.dart';
import 'attendance_screen.dart';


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
      home: const MainDashboard(),
    );
  }
}

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  String studentCount = '...';
  Map<String, int> standardCounts = {};

  @override
  void initState() {
    super.initState();
    fetchStudentCount();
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
     int getStandardRank(String std) {
    final s = std.toUpperCase().trim();
    if (s == 'JR KG') return -2;
    if (s == 'SR KG') return -1;
    return int.tryParse(s) ?? 99;
  }
  @override
  Widget build(BuildContext context) {
    final standardList = standardCounts.keys.toList()
  ..sort((a, b) => getStandardRank(a).compareTo(getStandardRank(b)));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Jena's Classes Dashboard"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // LEFT SIDE: Main Dashboard Cards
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
                          const Icon(Icons.people, color: Colors.white, size: 40),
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
                            style: TextStyle(color: Colors.white70, fontSize: 16),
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
                       Icon(Icons.currency_rupee, color: Colors.white, size: 40),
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
                         style: TextStyle(color: Colors.white70, fontSize: 15),
                       ),
                     ],
                   ),
                 ),
               ),  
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
                       Icon(Icons.person_add, color: Colors.white, size: 40),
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
                         style: TextStyle(color: Colors.white70, fontSize: 15),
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
                       builder: (context) => AttendanceScreen(),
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
                       Icon(Icons.fact_check, color: Colors.white, size: 40),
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
                         style: TextStyle(color: Colors.white70, fontSize: 15),
                       ),
                     ],
                   ),
                 ),
               ),
               ],
              ),
            ),

            const SizedBox(width: 16),

            // RIGHT SIDE: Vertical One-Liner Block for Standards
            SizedBox(
              width: 230,
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Standard-Wise',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const Divider(),
                      Expanded(
                        child: ListView.builder(
                          itemCount: standardList.length,
                          itemBuilder: (context, index) {
                            final std = standardList[index];
                            return InkWell(
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        StudentsScreen(filterStandard: std),
                                  ),
                                );
                                fetchStudentCount();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                  horizontal: 4.0,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Std $std',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.teal,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        standardCounts[std].toString(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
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
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
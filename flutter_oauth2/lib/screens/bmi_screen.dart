import 'package:flutter/material.dart';
import 'package:flutter_oauth2/helpers/sliderightroute.dart';
import 'package:flutter_oauth2/screens/history_screen.dart';
import 'package:flutter_oauth2/screens/login.dart';
import 'package:flutter_oauth2/services/api_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

class BMIScreen extends StatefulWidget {
  const BMIScreen({super.key});

  @override
  State<BMIScreen> createState() => _BMIScreenState();
}

class _BMIScreenState extends State<BMIScreen> {
  final TextEditingController weightController = TextEditingController();
  final TextEditingController heightController = TextEditingController();
  final storage = const FlutterSecureStorage();
  final ApiService apiService = ApiService();

  double? bmi;

  void calculateBMI() {
    final double? weight = double.tryParse(weightController.text);
    final double? height = double.tryParse(heightController.text);

    if (weight != null && height != null && height > 0) {
      final double heightInMeters = height / 100;
      final double calculatedBmi = weight / (heightInMeters * heightInMeters);
      final String category = getBMICategory(calculatedBmi);

      setState(() {
        bmi = calculatedBmi;
      });

      // Save to backend
      apiService.saveBMI(weight, height, calculatedBmi, category);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid weight and height')),
      );
    }
  }

  void reset() {
    setState(() {
      weightController.clear();
      heightController.clear();
      bmi = null;
    });
  }

  String getBMICategory(double value) {
    if (value < 18.5) return "Underweight";
    if (value < 25) return "Normal";
    if (value < 30) return "Overweight";
    return "Obese";
  }

  Color getBMICategoryColor(double value) {
    if (value < 18.5) return Colors.blue;
    if (value < 25) return Colors.green;
    if (value < 30) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.green,
        title: const Text("BMI CALCULATOR"),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.logout, color: Colors.white),
          onPressed: () async {
            await storage.deleteAll();
            if (context.mounted) {
              Navigator.pushReplacement(
                context,
                SlideRightRoute(page: const LoginScreen(errMsg: 'User logged out')),
              );
            }
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: reset,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              const Icon(
                Icons.person,
                size: 100,
                color: Colors.green,
              ),
              const SizedBox(height: 30),
              TextField(
                controller: weightController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Weight (Kg)",
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: heightController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Height (cm)",
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: calculateBMI,
                  child: const Text(
                    "Calculate",
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
              const SizedBox(height: 30),
              if (bmi != null) ...[
                const SizedBox(height: 10),
                Card(
                  elevation: 5,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Column(
                      children: [
                        const Text(
                          "Your Results",
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildInfoColumn("Weight", "${weightController.text}kg"),
                            _buildInfoColumn("Height", "${heightController.text}cm"),
                            _buildInfoColumn("BMI", bmi!.toStringAsFixed(1)),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          decoration: BoxDecoration(
                            color: getBMICategoryColor(bmi!).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: getBMICategoryColor(bmi!)),
                          ),
                          child: Text(
                            getBMICategory(bmi!),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: getBMICategoryColor(bmi!),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 250,
                  child: SfRadialGauge(
                    axes: <RadialAxis>[
                      RadialAxis(
                        minimum: 0,
                        maximum: 40,
                        ranges: <GaugeRange>[
                          GaugeRange(startValue: 0, endValue: 18.5, color: Colors.blue),
                          GaugeRange(startValue: 18.5, endValue: 25, color: Colors.green),
                          GaugeRange(startValue: 25, endValue: 30, color: Colors.orange),
                          GaugeRange(startValue: 30, endValue: 40, color: Colors.red),
                        ],
                        pointers: <GaugePointer>[
                          NeedlePointer(value: bmi!),
                        ],
                        annotations: <GaugeAnnotation>[
                          GaugeAnnotation(
                            widget: Text(
                              bmi!.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                            ),
                            angle: 90,
                            positionFactor: 0.5,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoColumn(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.grey)),
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

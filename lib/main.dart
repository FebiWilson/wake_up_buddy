import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:alarm/alarm.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Alarm.init();
  Get.put(AlarmController());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Get.find<AlarmController>();
    c.ensureAlarmStreamBound();
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GetX Alarm',
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const HomePage()),
        GetPage(name: '/ring', page: () => const AlarmRingPage()),
      ],
    );
  }
}

class AlarmController extends GetxController {
  final phrase = 'WAKE UP'.obs;
  final selectedTime = Rxn<DateTime>();
  final ringing = false.obs;
  final alarmId = 1001;

  var _streamBound = false;

  void setPhrase(String v) => phrase.value = v.trim().isEmpty ? phrase.value : v.trim();

  void pickNextOccurrence(TimeOfDay t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    selectedTime.value = today.isAfter(now) ? today : today.add(const Duration(days: 1));
  }

  Future<void> schedule() async {
    final dt = selectedTime.value;
    if (dt == null) return;
    final settings = AlarmSettings(
      id: alarmId,
      dateTime: dt,
      assetAudioPath: 'assets/alarm.mp3',
      loopAudio: true,
      vibrate: true,
      androidFullScreenIntent: true,
      volume: 1.0,
      notificationTitle: 'Alarm',
      notificationBody: 'Tap to open',
    );
    await Alarm.set(alarmSettings: settings);
  }

  Future<void> stop() async {
    await Alarm.stop(alarmId);
    ringing.value = false;
  }

  void ensureAlarmStreamBound() {
    if (_streamBound) return;
    _streamBound = true;
    Alarm.ringStream.stream.listen((_) {
      ringing.value = true;
      if (Get.currentRoute != '/ring') {
        Get.offAllNamed('/ring');
      }
    });
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _pickTime(BuildContext context, AlarmController c) async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null) c.pickNextOccurrence(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AlarmController>();
    final phraseCtrl = TextEditingController(text: c.phrase.value);
    return Scaffold(
      appBar: AppBar(title: const Text('GetX Alarm')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: phraseCtrl,
              decoration: const InputDecoration(labelText: 'Phrase to type to stop'),
              onChanged: c.setPhrase,
            ),
            const SizedBox(height: 12),
            Obx(() => Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickTime(context, c),
                    child: Text(
                      c.selectedTime.value == null
                          ? 'Pick alarm time'
                          : c.selectedTime.value!.toLocal().toString(),
                    ),
                  ),
                ),
              ],
            )),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () async {
                await c.schedule();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Alarm scheduled')),
                  );
                }
              },
              child: const Text('Schedule Alarm'),
            ),
            const SizedBox(height: 12),
            const Text('Tip: allow exact alarms and full-screen intent in system settings on Android 12+.'),
          ],
        ),
      ),
    );
  }
}

// Full-screen ringing page, Stateless
class AlarmRingPage extends StatelessWidget {
  const AlarmRingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AlarmController>();
    final inputCtrl = TextEditingController();

    return PopScope( // replaces deprecated WillPopScope
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.red.shade900,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                const Text(
                  'ALARM RINGING',
                  style: TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                const Text('Type the phrase exactly to stop:', style: TextStyle(fontSize: 16, color: Colors.white70)),
                const SizedBox(height: 8),
                Obx(() => Text('"${c.phrase.value}"', style: const TextStyle(fontSize: 22, color: Colors.white))),
                const SizedBox(height: 24),
                TextField(
                  controller: inputCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.black38,
                    hintText: 'Enter phrase',
                    hintStyle: const TextStyle(color: Colors.white54),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onSubmitted: (_) => _tryStop(context, c, inputCtrl.text),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
                  onPressed: () => _tryStop(context, c, inputCtrl.text),
                  child: const Text('Stop'),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _tryStop(BuildContext context, AlarmController c, String input) {
    if (input.trim() == c.phrase.value) {
      c.stop();
      Get.offAllNamed('/');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Phrase does not match')));
    }
  }
}

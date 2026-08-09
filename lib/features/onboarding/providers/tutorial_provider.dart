import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TutorialTask {
  none,
  scan,
  askAi,
  ocr,
  setPassword,
}

class TutorialProvider extends ChangeNotifier {
  static const String _kTaskScan = 'tutorial_task_scan';
  static const String _kTaskAskAi = 'tutorial_task_ask_ai';
  static const String _kTaskOcr = 'tutorial_task_ocr';
  static const String _kTaskSetPassword = 'tutorial_task_set_password';
  static const String _kTutorialDismissed = 'tutorial_dismissed';

  bool _isDismissed = false;
  bool get isDismissed => _isDismissed;

  bool _hasScanned = false;
  bool get hasScanned => _hasScanned;

  bool _hasAskedAi = false;
  bool get hasAskedAi => _hasAskedAi;

  bool _hasOcr = false;
  bool get hasOcr => _hasOcr;

  bool _hasSetPassword = false;
  bool get hasSetPassword => _hasSetPassword;

  TutorialTask _activeTask = TutorialTask.none;
  TutorialTask get activeTask => _activeTask;

  int get completedCount {
    int count = 0;
    if (_hasScanned) count++;
    if (_hasAskedAi) count++;
    if (_hasOcr) count++;
    if (_hasSetPassword) count++;
    return count;
  }

  bool get isAllCompleted => completedCount == 4;

  Future<void> loadState() async {
    final prefs = await SharedPreferences.getInstance();
    _isDismissed = prefs.getBool(_kTutorialDismissed) ?? false;
    _hasScanned = prefs.getBool(_kTaskScan) ?? false;
    _hasAskedAi = prefs.getBool(_kTaskAskAi) ?? false;
    _hasOcr = prefs.getBool(_kTaskOcr) ?? false;
    _hasSetPassword = prefs.getBool(_kTaskSetPassword) ?? false;
    notifyListeners();
  }

  Future<void> dismissTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kTutorialDismissed, true);
    _isDismissed = true;
    _activeTask = TutorialTask.none;
    notifyListeners();
  }

  Future<void> completeAllTasks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kTaskScan, true);
    await prefs.setBool(_kTaskAskAi, true);
    await prefs.setBool(_kTaskOcr, true);
    await prefs.setBool(_kTaskSetPassword, true);
    
    _hasScanned = true;
    _hasAskedAi = true;
    _hasOcr = true;
    _hasSetPassword = true;
    _activeTask = TutorialTask.none;
    
    notifyListeners();
  }

  void setActiveTask(TutorialTask task) {
    _activeTask = task;
    notifyListeners();
  }
  
  void clearActiveTask() {
    _activeTask = TutorialTask.none;
    notifyListeners();
  }

  Future<void> markTaskCompleted(TutorialTask task) async {
    final prefs = await SharedPreferences.getInstance();
    switch (task) {
      case TutorialTask.scan:
        await prefs.setBool(_kTaskScan, true);
        _hasScanned = true;
        break;
      case TutorialTask.askAi:
        await prefs.setBool(_kTaskAskAi, true);
        _hasAskedAi = true;
        break;
      case TutorialTask.ocr:
        await prefs.setBool(_kTaskOcr, true);
        _hasOcr = true;
        break;
      case TutorialTask.setPassword:
        await prefs.setBool(_kTaskSetPassword, true);
        _hasSetPassword = true;
        break;
      case TutorialTask.none:
        break;
    }
    
    if (activeTask == task) {
      _activeTask = TutorialTask.none;
    }
    notifyListeners();
  }

  Future<void> resetTutorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTutorialDismissed);
    await prefs.remove(_kTaskScan);
    await prefs.remove(_kTaskAskAi);
    await prefs.remove(_kTaskOcr);
    await prefs.remove(_kTaskSetPassword);
    
    _isDismissed = false;
    _hasScanned = false;
    _hasAskedAi = false;
    _hasOcr = false;
    _hasSetPassword = false;
    _activeTask = TutorialTask.none;
    
    notifyListeners();
  }
}

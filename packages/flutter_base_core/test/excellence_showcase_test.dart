// ignore_for_file: avoid_print

import 'package:flutter_base_core/observer/app_bloc_observer.dart';
import 'package:flutter_base_core/telemetry/leak_tracker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// 🌟 TECHNICAL SHOWCASE: The "Essence" of Flutter Base
///
/// This test intentionally violates engineering standards to demonstrate 
/// how the built-in Telemetry (ported from KMP) protects the project.
/// 
/// Watch the Console Logs during execution!
void main() {
  // Set up the observer (The Heart of the Telemetry)
  final observer = AppBlocObserver();
  Bloc.observer = observer;

  group('🚀 Engineering Excellence Showcase', () {
    
    test('1. [Performance] Detecting Slow State Transitions (Jank)', () async {
      print('\n--- SCENARIO 1: Heavy computation on UI Thread ---');
      final cubit = ShowcaseCubit();
      
      // This will trigger the SlowIntentMonitor warning 🐢
      cubit.triggerSlowTransition();
      
      await Future.delayed(const Duration(milliseconds: 100));
    });

    test('2. [Scale] Detecting Overweight States (Memory Bloat)', () async {
      print('\n--- SCENARIO 2: Massive data in UI State ---');
      final cubit = ShowcaseCubit();
      
      // This will trigger the StateSizeReporter warning ⚠️
      cubit.triggerLargeState();
      
      await Future.delayed(const Duration(milliseconds: 100));
    });

    test('3. [Safety] Detecting Memory Leaks (The Watchdog)', () async {
      print('\n--- SCENARIO 3: Cubit is closed but something holds it in memory ---');
      
      // Use a custom Tracker with short grace period for demo
      final fastLeakTracker = LeakTracker(gracePeriod: const Duration(milliseconds: 500));
      
      late WeakReference<ShowcaseCubit> leakedRef;
      
      {
        final cubit = ShowcaseCubit();
        leakedRef = WeakReference(cubit);
        
        // Simulating a leak: A global listener or timer that isn't cancelled
        // holds a strong reference to the cubit.
        final strongRef = cubit; 
        
        print('Closing cubit but keeping a strong reference...');
        fastLeakTracker.watch(cubit, 'LeakedShowcaseCubit');
        
        // Wait for grace period
        await Future.delayed(const Duration(seconds: 1));
        
        // The LeakTracker will fire the Red Flag 🚩 log here because strongRef is still alive
        print('Check console for: LeakTracker: ... still reachable');
        expect(leakedRef.target, isNotNull);
        
        // Final cleanup for test runner
        // ignore: unused_local_variable
        final cleanIt = strongRef; 
      }
    });
  });
}

class ShowcaseCubit extends Cubit<String> {
  ShowcaseCubit() : super('Initial');

  void triggerSlowTransition() {
    // Intentionally block the thread for 30ms (> 16.6ms frame budget)
    final watch = Stopwatch()..start();
    while (watch.elapsedMilliseconds < 30) {
      // Busy wait to simulate heavy sync logic (sorting/filtering)
    }
    emit('Slow State');
  }

  void triggerLargeState() {
    // Create a 20KB string to bloat the state
    final hugeData = List.filled(20000, 'A').join();
    emit(hugeData);
  }
}

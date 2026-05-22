import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'stepper_state.g.dart';

/// Model for step data
class StepData {
  final String label;
  final int stepNumber;

  const StepData({required this.label, required this.stepNumber});
}

/// State class for managing stepper progress
class StepperState {
  final int currentStep;
  final Set<int> completedSteps;
  final List<StepData> steps;

  const StepperState({
    required this.currentStep,
    required this.completedSteps,
    required this.steps,
  });

  StepperState copyWith({
    int? currentStep,
    Set<int>? completedSteps,
    List<StepData>? steps,
  }) {
    return StepperState(
      currentStep: currentStep ?? this.currentStep,
      completedSteps: completedSteps ?? this.completedSteps,
      steps: steps ?? this.steps,
    );
  }

  /// Check if a step is completed
  bool isStepCompleted(int step) => completedSteps.contains(step);

  /// Check if current step is the active one
  bool isCurrentStep(int step) => currentStep == step;

  /// Check if a step is upcoming (not yet reached)
  bool isUpcomingStep(int step) => step > currentStep;
}

/// Notifier for managing stepper state
@riverpod
class StepperNotifier extends _$StepperNotifier {
  @override
  StepperState build() {
    return const StepperState(currentStep: 1, completedSteps: {}, steps: []);
  }

  /// Initialize stepper with steps
  void initializeSteps(List<StepData> steps) {
    state = state.copyWith(steps: steps);
  }

  /// Complete the current step and move to next
  void completeCurrentStep() {
    if (state.currentStep < state.steps.length) {
      final newCompletedSteps = Set<int>.from(state.completedSteps)
        ..add(state.currentStep);

      state = state.copyWith(
        completedSteps: newCompletedSteps,
        currentStep: state.currentStep + 1,
      );
    }
  }

  /// Go to a specific step
  void goToStep(int step) {
    if (step > 0 && step <= state.steps.length) {
      final newCompletedSteps = Set<int>.from(state.completedSteps)
        ..removeWhere((completedStep) => completedStep >= step);

      state = state.copyWith(
        currentStep: step,
        completedSteps: newCompletedSteps,
      );
    }
  }

  /// Mark a specific step as completed
  void markStepCompleted(int step) {
    final newCompletedSteps = Set<int>.from(state.completedSteps)..add(step);
    state = state.copyWith(completedSteps: newCompletedSteps);
  }

  /// Reset stepper to initial state
  void reset() {
    state = const StepperState(currentStep: 1, completedSteps: {}, steps: []);
  }
}

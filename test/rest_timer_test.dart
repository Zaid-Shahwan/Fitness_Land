import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_land/features/workouts/rest_timer.dart';

void main() {
  test(
    'rest deadline survives background, pause, resume, adjustment and reset',
    () {
      final now = DateTime.utc(2026, 12, 2);
      final clock = RestClock(seconds: 90)..start(now);
      expect(clock.remaining(now.add(const Duration(seconds: 35))), 55);
      final restored = RestClock.fromJson(clock.toJson());
      expect(restored.remaining(now.add(const Duration(seconds: 60))), 30);
      restored.pause(now.add(const Duration(seconds: 60)));
      expect(restored.remaining(now.add(const Duration(hours: 1))), 30);
      restored.adjust(15, now);
      restored.start(now);
      expect(restored.remaining(now.add(const Duration(seconds: 45))), 0);
      restored.reset(120);
      expect(restored.running, false);
      restored.adjust(-150, now);
      expect(restored.remaining(now), 0);
    },
  );
}

import 'package:app/features/recording/recording_duration_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'formatRecordingDuration clamps negatives and formats mm:ss / h:mm:ss',
    () {
      expect(formatRecordingDuration(const Duration(seconds: -1)), '00:00');
      expect(formatRecordingDuration(Duration.zero), '00:00');
      expect(formatRecordingDuration(const Duration(seconds: 59)), '00:59');
      expect(formatRecordingDuration(const Duration(seconds: 60)), '01:00');
      expect(formatRecordingDuration(const Duration(seconds: 3599)), '59:59');
      expect(formatRecordingDuration(const Duration(seconds: 3600)), '1:00:00');
    },
  );
}

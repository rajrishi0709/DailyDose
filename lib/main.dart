import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'services/ad_service.dart';

export 'data/models/question.dart';
export 'data/repositories/question_repository.dart';
export 'services/ad_service.dart';
export 'state/app_providers.dart';
export 'state/quiz_controller.dart';
export 'state/stats_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdService.initialize();
  runApp(const ProviderScope(child: DailyDoseApp()));
}

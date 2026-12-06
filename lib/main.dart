// PROTECTED shared file. Change only via PR proposal (see AGENTS.md).
//
// main.dart has ONE job: be the entry point.
// No setup, no providers, no widgets. That all lives in bootstrap.dart / app.dart.

import 'package:aqdy/app.dart';
import 'package:aqdy/bootstrap.dart';

Future<void> main() => bootstrap(() => App());

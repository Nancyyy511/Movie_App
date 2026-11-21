import 'package:flutter/material.dart';

import 'package:movie/app/app.dart';
import 'package:movie/app/di/app_dependencies.dart';

void main() {
  runApp(MoviesApp(dependencies: AppDependencies()));
}

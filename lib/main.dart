import 'package:flutter/material.dart';

import 'app.dart';

/// Ponto de entrada. A montagem das dependências fica em [criarApp], que o
/// teste de integração também usa.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(criarApp());
}

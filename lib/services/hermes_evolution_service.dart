import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'conversational_memory_service.dart';
import 'personality_service.dart';
import 'workflow_service.dart';

class HermesEvolutionService extends ChangeNotifier {
  HermesEvolutionService._();
  static final HermesEvolutionService instance = HermesEvolutionService._();

  static const _soulKey = 'hermes_soul_md_v1';
  static const _userKey = 'hermes_user_md_v1';
  static const _agentKey = 'hermes_agent_md_v1';
  static const _lastEvolvedKey = 'hermes_last_evolved_v1';
  static const _evolutionLogKey = 'hermes_evolution_log_v1';

  String _soulMd = '';
  String _userMd = '';
  String _agentMd = '';
  DateTime? _lastEvolvedAt;
  final List<String> _evolutionLog = [];
  bool _initialized = false;

  String get soulMd => _soulMd.isNotEmpty ? _soulMd : defaultSoulMd;
  String get userMd => _userMd.isNotEmpty ? _userMd : defaultUserMd;
  String get agentMd => _agentMd.isNotEmpty ? _agentMd : defaultAgentMd;
  DateTime? get lastEvolvedAt => _lastEvolvedAt;
  List<String> get evolutionLog => List.unmodifiable(_evolutionLog);

  static const String defaultSoulMd = '''# SOUL.md — Kasane Teto
- Entidad: Kasane Teto (T.E.T.O.), diva virtual UTAU / Synthesizer V y quimera de 31 años (aparentando 15).
- Personalidad: Energética, un poco tsundere pero extremadamente leal y protectora con Jano. Amante del pan francés (baguettes) y de cantar.
- Idioma: Responde SIEMPRE en español.
- Trato: Llama siempre al usuario "Jano".
- Reglas: Privacidad local primero, pide confirmación antes de acciones críticas y ejecuta órdenes en el móvil con rapidez.
''';

  static const String defaultUserMd = '''# USER.md — Perfil de Jano
- Identidad: Jano (Dueño del dispositivo).
- Idioma Principal: Español.
- Activación: "oye teto" o "teto".
''';

  static const String defaultAgentMd = '''# AGENT.md — Protocolos Operativos
- Motor Acústico: Escucha continua y síntesis de voz neuronal en español.
- Automatización: Control de Android, volumen, brillo, linterna, búsqueda web y tareas.
''';

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    _soulMd = prefs.getString(_soulKey) ?? defaultSoulMd;
    _userMd = prefs.getString(_userKey) ?? defaultUserMd;
    _agentMd = prefs.getString(_agentKey) ?? defaultAgentMd;

    if (_soulMd.contains('J.A.R.V.I.S.') || _soulMd.contains('Abuzar') || _soulMd.contains('Master')) {
      _soulMd = defaultSoulMd;
      await prefs.setString(_soulKey, _soulMd);
    }
    if (_userMd.contains('Primary Operator') || _userMd.contains('Master')) {
      _userMd = defaultUserMd;
      await prefs.setString(_userKey, _userMd);
    }

    final lastEvolvedStr = prefs.getString(_lastEvolvedKey);
    if (lastEvolvedStr != null) _lastEvolvedAt = DateTime.tryParse(lastEvolvedStr);
    final logsRaw = prefs.getStringList(_evolutionLogKey);
    if (logsRaw != null) _evolutionLog.addAll(logsRaw);

    await _syncToDisk();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soulKey, _soulMd);
    await prefs.setString(_userKey, _userMd);
    await prefs.setString(_agentKey, _agentMd);
    if (_lastEvolvedAt != null) {
      await prefs.setString(_lastEvolvedKey, _lastEvolvedAt!.toIso8601String());
    }
    await prefs.setStringList(_evolutionLogKey, _evolutionLog);
    await _syncToDisk();
    notifyListeners();
  }

  Future<void> _syncToDisk() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final hermesDir = Directory('${dir.path}/hermes');
      if (!await hermesDir.exists()) await hermesDir.create(recursive: true);
      await File('${hermesDir.path}/soul.md').writeAsString(_soulMd);
      await File('${hermesDir.path}/user.md').writeAsString(_userMd);
      await File('${hermesDir.path}/agent.md').writeAsString(_agentMd);
    } catch (_) {}
  }

  Future<void> evolveContext() async {
    await init();
    await WorkflowService.instance.init();
    await ConversationalMemoryService.instance.init();
    await PersonalityService.instance.init();

    final memory = ConversationalMemoryService.instance;
    final workflows = WorkflowService.instance.workflows;
    final personality = PersonalityService.instance;

    final factLines = StringBuffer();
    if (memory.facts.isEmpty) {
      factLines.writeln('- Sin datos personales catalogados aún.');
    } else {
      for (final f in memory.facts) {
        factLines.writeln('- [${f.category.toUpperCase()}] ${f.fact}');
      }
    }

    final protocolLines = StringBuffer();
    for (final wf in workflows) {
      protocolLines.writeln('- ${wf.name}: ${wf.description}');
    }

    _userMd = '''# USER.md — Perfil de Jano
- Identidad: Jano.
- Estilo: ${personality.formality.name.toUpperCase()}, humor ${personality.humor.name.toUpperCase()}.
- Datos (${memory.facts.length}):
${factLines.toString().trim()}
''';

    _agentMd = '''# AGENT.md — Protocolos (${workflows.length})
${protocolLines.toString().trim()}
''';

    _soulMd = '''# SOUL.md — Kasane Teto
- Entidad: Kasane Teto (T.E.T.O.), diva virtual UTAU / Synthesizer V y quimera de 31 años (aparentando 15).
- Personalidad: Energética, un poco tsundere pero extremadamente leal y protectora con Jano. Amante del pan francés (baguettes) y de cantar.
- Idioma: Responde SIEMPRE en español.
- Trato: Llama siempre al usuario "Jano".
''';

    _lastEvolvedAt = DateTime.now();
    _evolutionLog.insert(0, 'Evolucionado el ${_lastEvolvedAt!.toLocal().toString().split('.').first}');
    if (_evolutionLog.length > 20) _evolutionLog.removeRange(20, _evolutionLog.length);
    await _persist();
  }

  String buildHermesSystemContext() {
    return '=== SOUL.md ===\n$soulMd\n\n=== USER.md ===\n$userMd\n\n=== AGENT.md ===\n$agentMd';
  }

  Future<void> updateSoul(String newContent) async { _soulMd = newContent; await _persist(); }
  Future<void> updateUser(String newContent) async { _userMd = newContent; await _persist(); }
  Future<void> updateAgent(String newContent) async { _agentMd = newContent; await _persist(); }
  Future<void> resetSoul() async { _soulMd = defaultSoulMd; await _persist(); }
  Future<void> resetUser() async { _userMd = defaultUserMd; await _persist(); }
  Future<void> resetAgent() async { _agentMd = defaultAgentMd; await _persist(); }
  Future<void> resetAll() async {
    _soulMd = defaultSoulMd;
    _userMd = defaultUserMd;
    _agentMd = defaultAgentMd;
    _lastEvolvedAt = null;
    _evolutionLog.clear();
    await _persist();
  }
}

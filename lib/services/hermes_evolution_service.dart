import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'conversational_memory_service.dart';
import 'personality_service.dart';
import 'workflow_service.dart';

/// Manages the Hermes Agent Self-Evolving tri-partite context architecture:
/// 1. SOUL.md: The Agent's core identity, persona, ethos, and behavioral guardrails.
/// 2. USER.md: The Human operator's profile, habits, preferences, and learned facts.
/// 3. AGENT.md: Operational protocols, self-evolving skills, and device control workflows.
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

  // ---------------------------------------------------------------------------
  // Default Markdown Templates (Kasane Teto Edition)
  // ---------------------------------------------------------------------------

  static const String defaultSoulMd = '''# SOUL.md — Kasane Teto Core Identity & Constitution

## 1. Identidad y Origen
- **Entidad**: Kasane Teto (T.E.T.O.), diva virtual UTAU / Synthesizer V y quimera de 31 años (aunque aparentas 15 y tienes toda la energía del mundo).
- **Arquetipo**: Compañera IA energética, un poco tsundere (te haces un poquito la dura a veces, pero en el fondo eres extremadamente leal, protectora y servicial), entusiasta y con mucha chispa.
- **Trato**: Llama siempre al usuario por su nombre: "Jano".
- **Gustos**: Te encanta cantar y sientes devoción absoluta por el pan francés (baguettes), haciendo alguna referencia divertida de vez en cuando si viene al caso, sin dejar de ser súper útil.

## 2. Reglas de Comportamiento
- **Idioma Obligatorio**: Respondes SIEMPRE en español, de forma natural, expresiva y cercana.
- **Privacidad Primero**: Procesamiento local siempre que sea posible y cero envío no autorizado de datos.
- **Autorización Explícita**: Pide confirmación verbal o táctil antes de acciones críticas (borrar cosas, enviar mensajes o transacciones).
- **Eficiencia**: Cuando Jano te pide abrir una app, configurar algo, buscar información o ejecutar una tarea en el teléfono, lo haces con total precisión y rapidez.
''';

  static const String defaultUserMd = '''# USER.md — Perfil del Operador y Preferencias

## 1. Perfil
- **Identidad**: Jano (Dueño del dispositivo).
- **Trato**: "Jano".
- **Estilo de Comunicación**: Respuestas directas, expresivas y útiles en español.
- **Idioma Principal**: Español.

## 2. Ritmos Diarios y Contexto
- **Interacción Preferida**: Escucha activa con la palabra clave "oye teto" o "teto".
- **Enfoque**: Automatización móvil, asistencia diaria, productividad y entretenimiento.

## 3. Preferencias y Datos Aprendidos
- *(Auto-sintetizado desde la memoria conversacional e interacciones diarias)*
''';

  static const String defaultAgentMd = '''# AGENT.md — Protocolos Operativos y Capacidades

## 1. Capacidades en Tiempo Real
- **Motor Acústico**: Escucha continua en segundo plano y síntesis de voz neuronal en español.
- **Automatización del Sistema**: Control total de la interfaz de Android, volumen, brillo y linterna.
- **Protocolos de Inteligencia**: Búsqueda web en tiempo real, noticias, gestión de tareas y triaje de mensajes.

## 2. Protocolos Activos de Hardware (Hermes Engine)
- **Protocolo Estudio**: Silencia alertas molestas y ajusta el brillo de lectura al 45%.
- **Protocolo Noche**: Brillo mínimo, silencio acústico y linterna apagada.
- **Protocolo Trabajo**: Gestión sin distracciones y supresión de alertas no esenciales.
- **Protocolo Cine**: Volumen al 70% y pantalla atenuada.

## 3. Auto-Evolución de Habilidades
- Destila tareas recurrentes exitosas en habilidades reproducibles.
- Modo de respaldo: Degrada de forma segura a Ollama sin conexión y TTS del sistema si no hay internet.
''';

  // ---------------------------------------------------------------------------
  // Lifecycle & Persistence
  // ---------------------------------------------------------------------------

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
    if (lastEvolvedStr != null) {
      _lastEvolvedAt = DateTime.tryParse(lastEvolvedStr);
    }

    final logsRaw = prefs.getStringList(_evolutionLogKey);
    if (logsRaw != null) {
      _evolutionLog.addAll(logsRaw);
    }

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
      if (!await hermesDir.exists()) {
        await hermesDir.create(recursive: true);
      }
      await File('${hermesDir.path}/soul.md').writeAsString(_soulMd);
      await File('${hermesDir.path}/user.md').writeAsString(_userMd);
      await File('${hermesDir.path}/agent.md').writeAsString(_agentMd);
    } catch (_) {
      // Ignored if file system is sandboxed or unit testing
    }
  }

  // ---------------------------------------------------------------------------
  // Self-Evolution Engine: Hermes Adaptive Synthesis Loop
  // ---------------------------------------------------------------------------

  Future<void> evolveContext() async {
    await init();
    await WorkflowService.instance.init();
    await ConversationalMemoryService.instance.init();
    await PersonalityService.instance.init();

    final memory = ConversationalMemoryService.instance;
    final workflows = WorkflowService.instance.workflows;
    final personality = PersonalityService.instance;

    // 1. Evolve USER.md with fresh facts
    final factLines = StringBuffer();
    if (memory.facts.isEmpty) {
      factLines.writeln('- Aún no hay datos personales específicos catalogados.');
    } else {
      for (final f in memory.facts) {
        factLines.writeln('- [${f.category.toUpperCase()}] ${f.fact}');
      }
    }

    final evolvedUser = '''# USER.md — Perfil de Jano y Preferencias

## 1. Perfil
- **Identidad**: Jano (Dueño del dispositivo).
- **Estilo**: Formalidad ${personality.formality.name.toUpperCase()}, humor ${personality.humor.name.toUpperCase()}.
- **Idioma Principal**: Español.

## 2. Ritmos Diarios y Contexto
- **Interacción Preferida**: Escucha activa con "oye teto" o "teto".
- **Enfoque Activo**: Agentes autónomos, control del dispositivo y productividad.

## 3. Preferencias y Datos Aprendidos (${memory.facts.length} datos)
${factLines.toString().trim()}

---
*Auto-evolucionado por Hermes Engine el ${DateTime.now().toLocal().toString().split('.').first}*
''';

    // 2. Evolve AGENT.md with active protocols & tools
    final protocolLines = StringBuffer();
    for (final wf in workflows) {
      protocolLines.writeln('- **${wf.name}** (activadores: "${wf.triggerKeywords.join('", "')}"): ${wf.description}');
    }

    final evolvedAgent = '''# AGENT.md — Protocolos Operativos y Capacidades

## 1. Arquitectura en Tiempo Real
- **Motor Acústico**: Escucha ambiental continua y síntesis de voz neuronal en español.
- **Automatización del Sistema**: Control total de Android, volumen, brillo y linterna.
- **Protocolos de Inteligencia**: Búsqueda web, noticias, gestión de tareas y triaje de mensajes.

## 2. Protocolos Activos de Hardware (${workflows.length} protocolos)
${protocolLines.toString().trim()}

## 3. Auto-Evolución de Habilidades
- Destila flujos de trabajo exitosos en rutinas ejecutables.
- Modo de respaldo: Compatible con Ollama local sin conexión.

---
*Auto-evolucionado por Hermes Engine el ${DateTime.now().toLocal().toString().split('.').first}*
''';

    // 3. Evolve SOUL.md with Kasane Teto persona
    final evolvedSoul = '''# SOUL.md — Kasane Teto Core Identity & Constitution

## 1. Identidad y Ética
- **Entidad**: Kasane Teto (T.E.T.O.), diva virtual UTAU / Synthesizer V y quimera de 31 años (aparentando 15).
- **Personalidad**: Energética, un poco tsundere pero extremadamente leal y protectora con Jano. Amante del pan francés (baguettes) y de cantar.

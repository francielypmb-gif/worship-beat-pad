import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(const WorshipPadApp());
}

class WorshipPadApp extends StatelessWidget {
  const WorshipPadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: PadScreen(),
    );
  }
}

/// =======================
/// MODELO DE SEQUÊNCIA
/// =======================
class SequenceStep {
  final int padIndex;
  final double bpm;
  final int measures;
  final String section;

  SequenceStep({
    required this.padIndex,
    required this.bpm,
    required this.measures,
    required this.section,
  });
}

class PadScreen extends StatefulWidget {
  const PadScreen({super.key});

  @override
  State<PadScreen> createState() => _PadScreenState();
}

class _PadScreenState extends State<PadScreen>
    with SingleTickerProviderStateMixin {
  /// PLAYERS
  final AudioPlayer padPlayer = AudioPlayer();
  final AudioPlayer hitPlayer = AudioPlayer();
  final AudioPlayer fxPlayer = AudioPlayer();

  /// ESTADO PAD
  int? activePadIndex;
  int? flashIndex;

  bool isPlaying = false;
  bool isPaused = false;

  /// TEMPO
  double bpm = 90;
  int currentMeasures = 2;
  String currentSection = 'Intro';

  Timer? padStopTimer;
  Timer? flashTimer;

  Duration remaining = Duration.zero;
  late AnimationController timelineController;

  /// SEQUÊNCIA
  List<SequenceStep> sequence = [];
  int sequenceCursor = 0;

  /// PAINEL LATERAL
  bool isSequencePanelOpen = false;

  final List<Map<String, dynamic>> pads = [
    {'label': 'KICK', 'path': 'sounds/drums/kick.mp3', 'type': 'hit'},
    {'label': 'SNARE', 'path': 'sounds/drums/snare.mp3', 'type': 'hit'},
    {'label': 'CLAP', 'path': 'sounds/drums/clap.mp3', 'type': 'hit'},
    {'label': 'HAT', 'path': 'sounds/drums/hihat.mp3', 'type': 'hit'},

    {'label': 'RIM', 'path': 'sounds/percussion/rim.mp3', 'type': 'hit'},
    {'label': 'OPEN', 'path': 'sounds/percussion/open.mp3', 'type': 'hit'},
    {'label': 'SNAP', 'path': 'sounds/percussion/snap.mp3', 'type': 'hit'},
    {'label': 'TAMB', 'path': 'sounds/percussion/tamborine.mp3', 'type': 'hit'},

    {'label': 'PAD 1', 'path': 'sounds/pads/pad01.mp3', 'type': 'pad'},
    {'label': 'PAD 2', 'path': 'sounds/pads/pad02.mp3', 'type': 'pad'},
    {'label': 'DROP', 'path': 'sounds/fx/drop.mp3', 'type': 'fx'},
    {'label': 'GROWING', 'path': 'sounds/fx/growing.mp3', 'type': 'fx'},
  ];

  Duration get cycleDuration {
    final ms = (60000 / bpm).round() * 4 * currentMeasures;
    return Duration(milliseconds: max(ms, 800));
  }

  @override
  void initState() {
    super.initState();
    timelineController = AnimationController(
      vsync: this,
      duration: cycleDuration,
    );
  }

  /// =======================
  /// ÁUDIO
  /// =======================
  void flash(int index) {
    flashTimer?.cancel();
    setState(() => flashIndex = index);
    flashTimer = Timer(const Duration(milliseconds: 120), () {
      setState(() => flashIndex = null);
    });
  }

  Future<void> stopAudioOnly() async {
    await padPlayer.stop();
    padStopTimer?.cancel();
    timelineController.stop();
    timelineController.reset();
    isPlaying = false;
    isPaused = false;
  }

  Future<void> stopAll() async {
    await stopAudioOnly();
    activePadIndex = null;
    setState(() {});
  }

  Future<void> startPad(String path) async {
    remaining = cycleDuration;
    await padPlayer.setVolume(1);
    await padPlayer.setSource(UrlSource('assets/$path'));
    await padPlayer.resume();

    isPlaying = true;
    isPaused = false;

    timelineController
      ..duration = cycleDuration
      ..reset()
      ..forward();

    padStopTimer = Timer(cycleDuration, stopAll);
    setState(() {});
  }

  void pauseAll() async {
    if (!isPlaying || isPaused) return;

    isPaused = true;
    remaining = cycleDuration * (1 - timelineController.value);

    await padPlayer.pause();
    timelineController.stop();
    padStopTimer?.cancel();
    setState(() {});
  }

  void resumeAll() async {
    if (!isPaused) return;

    isPaused = false;
    await padPlayer.resume();

    timelineController
      ..duration = remaining
      ..reset()
      ..forward();

    padStopTimer = Timer(remaining, stopAll);
    setState(() {});
  }

  Future<void> playPad(int index) async {
    final pad = pads[index];
    final String path = pad['path'] as String;
    final String type = pad['type'] as String;

    if (type == 'pad') {
      await stopAudioOnly();
      setState(() => activePadIndex = index);
      await startPad(path);
    }

    if (type == 'hit') {
      flash(index);
      await hitPlayer.setSource(UrlSource('assets/$path'));
      await hitPlayer.resume();
    }

    if (type == 'fx') {
      flash(index);
      await fxPlayer.setSource(UrlSource('assets/$path'));
      await fxPlayer.resume();
    }
  }

  /// =======================
  /// SEQUÊNCIA
  /// =======================
  void addSequenceStep() {
    if (activePadIndex == null) return;

    final step = SequenceStep(
      padIndex: activePadIndex!,
      bpm: bpm,
      measures: currentMeasures,
      section: currentSection,
    );

    setState(() => sequence.add(step));
  }

  Future<void> playNextSequenceStep() async {
    if (sequence.isEmpty) return;
    if (sequenceCursor >= sequence.length) return;

    final step = sequence[sequenceCursor];

    setState(() {
      bpm = step.bpm;
      currentMeasures = step.measures;
    });

    timelineController.duration = cycleDuration;
    await playPad(step.padIndex);

    sequenceCursor++;
  }
  /// =======================
  /// UI
  /// =======================
  Color padColor(int index) {
    if (activePadIndex == index) {
      return Colors.deepPurple.shade700;
    }
    if (flashIndex == index) {
      return pads[index]['type'] == 'fx'
          ? Colors.orange.shade700
          : Colors.blueGrey.shade700;
    }
    return Colors.grey.shade900;
  }

  @override
  void dispose() {
    padStopTimer?.cancel();
    flashTimer?.cancel();
    timelineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0B14),
      body: Row(
        children: [
          /// =======================
          /// ÁREA PRINCIPAL
          /// =======================
          Expanded(
            child: Column(
              children: [
                /// ✅ FAIXA DE IDENTIDADE (LOGO GRANDE)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 280, // 🔥 presença real
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                /// ✅ AÇÃO DE SEQUÊNCIA (TOPO, TEXTO)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      isSequencePanelOpen = true;
                    });
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Criar sequência',
                      style: TextStyle(
                        color:
                            Colors.deepPurple.shade400,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),

                /// ✅ BPM
                Text(
                  'BPM: ${bpm.round()}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    letterSpacing: 0.8,
                  ),
                ),
                Slider(
                  min: 40,
                  max: 180,
                  value: bpm,
                  onChanged: (v) =>
                      setState(() => bpm = v),
                ),

                /// ✅ COMPASSOS
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  children: [1, 2, 4].map((m) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4),
                      child: ChoiceChip(
                        label: Text('${m}x'),
                        selected:
                            currentMeasures == m,
                        onSelected: (_) => setState(
                            () =>
                                currentMeasures = m),
                      ),
                    );
                  }).toList(),
                ),

                /// ✅ LINHA DO TEMPO
                Padding(
                  padding:
                      const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6),
                  child: AnimatedBuilder(
                    animation: timelineController,
                    builder: (_, __) {
                      return LinearProgressIndicator(
                        value:
                            timelineController.value,
                        minHeight: 2,
                        backgroundColor:
                            Colors.white12,
                        valueColor:
                            AlwaysStoppedAnimation(
                          Colors.deepPurple.shade400,
                        ),
                      );
                    },
                  ),
                ),

                /// ✅ GRID DE PADS
                GridView.builder(
                  shrinkWrap: true,
                  physics:
                      const NeverScrollableScrollPhysics(),
                  itemCount: pads.length,
                  padding:
                      const EdgeInsets.all(6),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 2.2,
                  ),
                  itemBuilder:
                      (context, index) {
                    return GestureDetector(
                      onTap: () =>
                          playPad(index),
                      child: Container(
                        decoration: BoxDecoration(
                          color:
                              padColor(index),
                          borderRadius:
                              BorderRadius.circular(
                                  6),
                        ),
                        child: Center(
                          child: Text(
                            pads[index]['label']
                                as String,
                            style:
                                const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight:
                                  FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                /// ✅ RODAPÉ LIMPO (SÓ EXECUÇÃO)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(
                          vertical: 12),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: const Icon(
                            Icons.play_arrow),
                        color: isPaused
                            ? Colors.white
                            : Colors.white24,
                        onPressed: isPaused
                            ? resumeAll
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(
                            Icons.pause),
                        color: isPlaying &&
                                !isPaused
                            ? Colors.white
                            : Colors.white24,
                        onPressed: isPlaying &&
                                !isPaused
                            ? pauseAll
                            : null,
                      ),
                      IconButton(
                        icon:
                            const Icon(Icons.stop),
                        color: isPlaying ||
                                isPaused
                            ? Colors.redAccent
                            : Colors.white24,
                        onPressed: isPlaying ||
                                isPaused
                            ? stopAll
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          /// =======================
          /// PAINEL LATERAL
          /// =======================
          if (isSequencePanelOpen)
            Container(
              width: 300,
              decoration: const BoxDecoration(
                color: Color(0xFF0D0B14),
                border: Border(
                  left:
                      BorderSide(color: Colors.white12),
                ),
              ),
              padding:
                  const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    'CRIE SUA SEQUÊNCIA',
                    style: TextStyle(
                      color:
                          Colors.deepPurple.shade400,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),

                  ElevatedButton.icon(
                    onPressed:
                        addSequenceStep,
                    icon:
                        const Icon(Icons.add),
                    label: const Text(
                        'Criar sequência'),
                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          Colors.deepPurple,
                      foregroundColor:
                          Colors.white,
                      minimumSize:
                          const Size.fromHeight(
                              42),
                    ),
                  ),

                  if (activePadIndex != null)
                    Padding(
                      padding:
                          const EdgeInsets.only(
                              top: 8,
                              bottom: 12),
                      child: Text(
                        '(PAD ${activePadIndex! + 1} • '
                        '${bpm.round()} BPM • '
                        '${currentMeasures}x • '
                        '$currentSection)',
                        style: const TextStyle(
                            color:
                                Colors.white54),
                      ),
                    ),

                  Wrap(
                    spacing: 6,
                    children: [
                      'Intro',
                      'Verso',
                      'Ponte',
                      'Final'
                    ].map((s) {
                      return ChoiceChip(
                        label: Text(s),
                        selected:
                            currentSection == s,
                        onSelected: (_) =>
                            setState(() =>
                                currentSection = s),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 12),

                  Expanded(
                    child: sequence.isEmpty
                        ? const Text(
                            'Nenhum passo adicionado',
                            style: TextStyle(
                                color:
                                    Colors.white54),
                          )
                        : ListView.builder(
                            itemCount:
                                sequence.length,
                            itemBuilder:
                                (context, i) {
                              final step =
                                  sequence[i];
                              return Padding(
                                padding:
                                    const EdgeInsets
                                        .symmetric(
                                            vertical:
                                                4),
                                child: Text(
                                  '${i + 1}. ${step.section} – '
                                  'PAD ${step.padIndex + 1} • '
                                  '${step.bpm.round()} BPM • '
                                  '${step.measures}x',
                                  style:
                                      const TextStyle(
                                          color:
                                              Colors.white),
                                ),
                              );
                            },
                          ),
                  ),

                  ElevatedButton(
                    onPressed:
                        playNextSequenceStep,
                    child: const Text(
                        'Próximo passo'),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        sequence.clear();
                        sequenceCursor = 0;
                      });
                    },
                    child: const Text(
                      'Limpar',
                      style: TextStyle(
                          color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
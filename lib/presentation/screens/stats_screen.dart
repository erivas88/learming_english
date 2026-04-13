import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/db/database_helper.dart';
import '../../domain/models/vocab_word.dart';
import '../../providers/providers.dart';
import 'quiz_screen.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  late Future<List<dynamic>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _statsFuture = Future.wait([
      DatabaseHelper.instance.getWordsToReinforce(),
      DatabaseHelper.instance.getTotalListeningMinutes(),
      DatabaseHelper.instance.getMasteryLevelStats(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text('Analytics', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 26, color: Colors.white)),
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => _loadData());
        },
        child: FutureBuilder<List<dynamic>>(
          future: _statsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: Color(0xFFBB86FC)));
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(child: Text('Error cargando datos.', style: GoogleFonts.poppins(color: Colors.redAccent)));
            }

            final topWords = snapshot.data![0] as List<VocabWord>;
            final totalMinutes = snapshot.data![1] as int;
            final masteryMap = snapshot.data![2] as Map<String, int>;

            final hasMasteryData = masteryMap.values.any((v) => v > 0);

            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
              children: [
                // Quick Summary
                Row(
                  children: [
                    Expanded(
                      child: _SummaryCard(
                        title: 'Minutos Escuchados',
                        value: '${totalMinutes} min',
                        icon: Icons.headset_rounded,
                        color: const Color(0xFF81C784),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const QuizScreen()),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFBB86FC), Color(0xFF6200EE)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.psychology_outlined, color: Colors.white, size: 28),
                              const SizedBox(height: 16),
                              Text("Iniciar Quiz",
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white)),
                              const SizedBox(height: 4),
                              const Text("Basado en tus registros",
                                style: TextStyle(color: Colors.white70, fontSize: 10)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Semáforo de Maestría Chart
                Text('Semáforo de Maestría', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: hasMasteryData 
                    ? PieChart(
                        PieChartData(
                          sectionsSpace: 4,
                          centerSpaceRadius: 40,
                          sections: [
                            if (masteryMap['red']! > 0)
                              PieChartSectionData(value: masteryMap['red']!.toDouble(), color: Colors.redAccent, title: masteryMap['red'].toString(), radius: 40, titleStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
                            if (masteryMap['yellow']! > 0)
                              PieChartSectionData(value: masteryMap['yellow']!.toDouble(), color: Colors.amber, title: masteryMap['yellow'].toString(), radius: 40, titleStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.black)),
                            if (masteryMap['green']! > 0)
                              PieChartSectionData(value: masteryMap['green']!.toDouble(), color: Colors.green, title: masteryMap['green'].toString(), radius: 40, titleStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
                          ]
                        ),
                      )
                    : Center(child: Text('No hay datos suficientes', style: GoogleFonts.poppins(color: Colors.white54))),
                ),
                const SizedBox(height: 32),

                // Priority Words
                Text('Palabras por Afianzar', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 8),
                if (topWords.isEmpty)
                   Padding(
                     padding: const EdgeInsets.symmetric(vertical: 16),
                     child: Text("No tienes palabras para afianzar.", style: GoogleFonts.poppins(color: Colors.white54)),
                   )
                else
                  ...topWords.map((w) => _buildPriorityWord(w)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPriorityWord(VocabWord w) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        title: Text(w.word, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
        subtitle: Text('Consultas: ${w.clickCount} | Maestría: ${w.masteryLevel}', style: GoogleFonts.poppins(fontSize: 12, color: Colors.white54)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.volume_up_rounded, color: Color(0xFFBB86FC)),
              onPressed: () => ref.read(geminiServiceProvider).speakWord(w.word),
            ),
            IconButton(
              icon: const Icon(Icons.auto_awesome, color: Color(0xFF03DAC6)),
              onPressed: () => _openExamplesModal(context, w.word),
            ),
          ],
        ),
      ),
    );
  }

  void _openExamplesModal(BuildContext context, String word) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, top: 24, left: 24, right: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Ejemplos IA para '$word'", style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              FutureBuilder<List<String>>(
                future: ref.read(geminiServiceProvider).generateSentences(word),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(color: Color(0xFFBB86FC)),
                    );
                  }
                  if (snapshot.hasError) {
                    final errorStr = snapshot.error.toString();
                    final isQuotaError = errorStr.toLowerCase().contains('quota') || 
                                       errorStr.contains('429');
                    
                    return Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Icon(
                            isQuotaError ? Icons.lock_clock_rounded : Icons.error_outline, 
                            color: isQuotaError ? Colors.amber : Colors.redAccent, 
                            size: 40
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isQuotaError ? "Límite de cuota excedido" : "Error al generar ejemplos", 
                            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isQuotaError 
                              ? "Has alcanzado el límite de uso gratuito de la IA. Por favor, espera un momento o revisa tu cuenta."
                              : errorStr, 
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 12)
                          ),
                        ],
                      ),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text("No se encontraron ejemplos.", style: TextStyle(color: Colors.white54)),
                    );
                  }
                  
                  final sentences = snapshot.data!;
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: sentences.length,
                    itemBuilder: (context, index) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.auto_awesome, color: Color(0xFF03DAC6), size: 20),
                        title: Text(sentences[index], style: const TextStyle(color: Colors.white70, height: 1.4)),
                        trailing: IconButton(
                          icon: const Icon(Icons.volume_up, color: Colors.white38),
                          onPressed: () => ref.read(geminiServiceProvider).speakWord(sentences[index]),
                        ),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      }
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 16),
          Text(value,
              style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 4),
          Text(title,
              style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.white54)),
        ],
      ),
    );
  }
}

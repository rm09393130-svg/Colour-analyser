// Android Color Trading Analyzer — Flutter single-file app
// File: lib/main.dart
// Also add to pubspec.yaml:
//
// dependencies:
//   flutter:
//     sdk: flutter
//   csv: ^5.0.0
//
// How to run:
// 1. Install Flutter and Android SDK (https://flutter.dev)
// 2. Create a new Flutter project: `flutter create color_analyzer`
// 3. Replace lib/main.dart with this file
// 4. Add `csv: ^5.0.0` to pubspec.yaml under dependencies
// 5. Run `flutter pub get`
// 6. Run on device: `flutter run` or build APK: `flutter build apk`
//
// App features (in this single-file prototype):
// - Paste CSV history (one column or header named 'result') or enter values manually.
// - Compute frequencies, longest runs, order-1 Markov transition probabilities.
// - Backtest a simple strategy (predict opposite of previous) and show win-rate & bankroll.
// - Simple UI optimized for Android (mobile-first).

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:csv/csv.dart';

void main() {
  runApp(ColorAnalyzerApp());
}

class ColorAnalyzerApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Color Trading Analyzer',
      theme: ThemeData.light(),
      home: AnalyzerHome(),
    );
  }
}

class AnalyzerHome extends StatefulWidget {
  @override
  _AnalyzerHomeState createState() => _AnalyzerHomeState();
}

class _AnalyzerHomeState extends State<AnalyzerHome> {
  final TextEditingController _csvController = TextEditingController();
  final TextEditingController _manualController = TextEditingController();

  List<String> _series = [];
  Map<String, int> _counts = {};
  Map<String, int> _longestRuns = {};
  List<String> _states = [];
  List<List<double>> _transProb = [];
  Map<String, dynamic> _backtest = {};

  void _parseCsvText() {
    final raw = _csvController.text.trim();
    if (raw.isEmpty) return;
    // Try parse CSV: accept single column or header with result
    List<List<dynamic>> rows = const CsvToListConverter(eol: '\n').convert(raw);
    List<String> vals = [];
    // If first row contains header like 'result', detect
    if (rows.isNotEmpty) {
      // flatten rows: pick first column of each row
      bool headerDetected = false;
      if (rows[0].isNotEmpty) {
        final firstCell = rows[0][0].toString().toLowerCase();
        if (firstCell.contains('result') || firstCell.contains('outcome') || firstCell.contains('color')) {
          headerDetected = true;
        }
      }
      for (int i = headerDetected ? 1 : 0; i < rows.length; i++) {
        if (rows[i].isEmpty) continue;
        final cell = rows[i][0].toString().trim();
        if (cell.isNotEmpty) vals.add(cell.toLowerCase());
      }
    }
    setState(() {
      _series = vals;
    });
    _analyze();
  }

  void _parseManual() {
    // manual entry: comma or newline separated
    final raw = _manualController.text.trim();
    if (raw.isEmpty) return;
    final parts = raw.split(RegExp('[,\n;]+')).map((s) => s.trim().toLowerCase()).where((s) => s.isNotEmpty).toList();
    setState(() {
      _series = parts;
    });
    _analyze();
  }

  void _analyze() {
    final s = _series;
    if (s.isEmpty) return;
    // Counts
    Map<String, int> counts = {};
    for (var v in s) counts[v] = (counts[v] ?? 0) + 1;

    // Longest runs
    Map<String, int> longest = {};
    String prev = '';
    int run = 0;
    for (var v in s) {
      if (v == prev) {
        run += 1;
      } else {
        if (prev.isNotEmpty) {
          longest[prev] = max(longest[prev] ?? 0, run);
        }
        prev = v;
        run = 1;
      }
    }
    if (prev.isNotEmpty) longest[prev] = max(longest[prev] ?? 0, run);

    // States list
    List<String> states = counts.keys.toList()..sort();
    int n = states.length;
    Map<String, int> idx = {for (int i = 0; i < states.length; i++) states[i]: i};

    // Transition counts
    List<List<int>> transCounts = List.generate(n, (_) => List.filled(n, 0));
    for (int i = 0; i < s.length - 1; i++) {
      final a = s[i];
      final b = s[i + 1];
      if (idx.containsKey(a) && idx.containsKey(b)) {
        transCounts[idx[a]][idx[b]] += 1;
      }
    }
    // Convert to probabilities
    List<List<double>> transProb = List.generate(n, (i) => List.filled(n, 0.0));
    for (int i = 0; i < n; i++) {
      final rowSum = transCounts[i].fold(0, (p, e) => p + e);
      for (int j = 0; j < n; j++) {
        transProb[i][j] = rowSum > 0 ? transCounts[i][j] / rowSum : 0.0;
      }
    }

    // Backtest: naive rule: predict opposite of previous if only two states; else predict state with highest transition prob from prev
    double bankroll = 1000.0;
    double stake = 1.0; // adjustable
    int wins = 0, bets = 0;
    for (int i = 1; i < s.length; i++) {
      final prevState = s[i - 1];
      String prediction;
      if (n == 2) {
        // opposite
        prediction = states.firstWhere((x) => x != prevState, orElse: () => states[0]);
      } else {
        // pick state with highest transition probability from prev
        int pi = idx[prevState]!;
        double bestP = -1.0;
        int bestJ = 0;
        for (int j = 0; j < n; j++) {
          if (transProb[pi][j] > bestP) { bestP = transProb[pi][j]; bestJ = j; }
        }
        prediction = states[bestJ];
      }
      final actual = s[i];
      bets += 1;
      if (prediction == actual) {
        wins += 1;
        bankroll += stake; // assume even money
      } else {
        bankroll -= stake;
      }
    }

    setState(() {
      _counts = counts;
      _longestRuns = longest;
      _states = states;
      _transProb = transProb;
      _backtest = {'bets': bets, 'wins': wins, 'win_rate': bets > 0 ? wins / bets : 0.0, 'bankroll': bankroll};
    });
  }

  Widget _buildCountsCard() {
    if (_counts.isEmpty) return SizedBox();
    final total = _series.length;
    return Card(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Frequencies (total $total)', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            ..._counts.entries.map((e) {
              final pct = (e.value / total * 100).toStringAsFixed(2);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(e.key), Text('${e.value}  ($pct%)')],
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildRunsCard() {
    if (_longestRuns.isEmpty) return SizedBox();
    return Card(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Longest Runs', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            ..._longestRuns.entries.map((e) => Text('${e.key} : ${e.value}')).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildTransitionCard() {
    if (_states.isEmpty) return SizedBox();
    return Card(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Markov (order-1) Transition Probabilities', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [DataColumn(label: Text('From \\ To'))] + _states.map((s) => DataColumn(label: Text(s))).toList(),
                rows: List.generate(_states.length, (i) {
                  return DataRow(cells: [DataCell(Text(_states[i]))] + List.generate(_states.length, (j) {
                    return DataCell(Text(_transProb[i][j].toStringAsFixed(3)));
                  }));
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBacktestCard() {
    if (_backtest.isEmpty) return SizedBox();
    return Card(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Backtest (naive strategy)', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Bets: ${_backtest['bets']}'),
            Text('Wins: ${_backtest['wins']}'),
            Text('Win rate: ${( (_backtest['win_rate'] ?? 0.0) * 100).toStringAsFixed(2)}%'),
            Text('Final bankroll (start 1000): ${(_backtest['bankroll'] ?? 0.0).toStringAsFixed(2)}'),
            SizedBox(height: 8),
            Text('Note: payouts assumed even money. Adjust stake/payouts as required.'),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _csvController.dispose();
    _manualController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Android Color Trading Analyzer')),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: 24),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('1) Paste CSV (one column of results, header optional e.g. \"result\")', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  TextField(
                    controller: _csvController,
                    minLines: 4,
                    maxLines: 8,
                    decoration: InputDecoration(border: OutlineInputBorder(), hintText: 'Paste CSV here (each row a result like big,small or red,green)'),
                  ),
                  Row(
                    children: [
                      ElevatedButton(onPressed: _parseCsvText, child: Text('Import CSV')),
                      SizedBox(width: 8),
                      ElevatedButton(onPressed: () { setState((){ _csvController.text = ''; _series = []; _counts = {}; _longestRuns = {}; _states = []; _transProb = []; _backtest = {}; }); }, child: Text('Clear')),
                    ],
                  ),
                  SizedBox(height: 12),
                  Text('OR', textAlign: TextAlign.center),
                  SizedBox(height: 12),
                  Text('2) Manual entry (comma or newline separated)', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  TextField(
                    controller: _manualController,
                    minLines: 2,
                    maxLines: 5,
                    decoration: InputDecoration(border: OutlineInputBorder(), hintText: 'eg: big, small, big, big, small'),
                  ),
                  SizedBox(height: 8),
                  ElevatedButton(onPressed: _parseManual, child: Text('Analyze Manual')),
                ],
              ),
            ),

            if (_series.isNotEmpty) Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Align(alignment: Alignment.centerLeft, child: Text('Series length: ${_series.length}', style: TextStyle(fontWeight: FontWeight.bold))),
            ),

            _buildCountsCard(),
            _buildRunsCard(),
            _buildTransitionCard(),
            _buildBacktestCard(),

            SizedBox(height: 20),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('Tips: This tool provides statistical analysis — it does NOT guarantee future outcomes. Use bankroll management and never risk more than you can afford.', style: TextStyle(color: Colors.grey[700])),
            ),
          ],
        ),
      ),
    );
  }
}

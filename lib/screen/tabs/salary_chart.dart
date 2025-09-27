import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SalaryChartPage extends StatelessWidget {
  final List<Map<String, dynamic>> salaryRecords;
  final int selectedMonth;
  final int selectedYear;
  final bool isYearly; // true → yearly chart, false → monthly chart

  const SalaryChartPage({
    super.key,
    required this.salaryRecords,
    required this.selectedMonth,
    required this.selectedYear,
    this.isYearly = false,
  });

  // 🔹 Daily totals (monthly view)
  Map<int, double> _getDailyTotals() {
    Map<int, double> dailyTotals = {};
    for (var record in salaryRecords) {
      final ts = record['timestamp'] as Timestamp?;
      if (ts == null) continue;
      final date = ts.toDate();
      if (date.year != selectedYear) continue;
      if (!isYearly && date.month != selectedMonth) continue; // hanya monthly view filter month

      final day = date.day;
      final amtRaw = record['amount'];
      double amt = 0;
      if (amtRaw is num) amt = amtRaw.toDouble();
      dailyTotals[day] = (dailyTotals[day] ?? 0) + amt;
    }
    return dailyTotals;
  }

  // 🔹 Monthly totals (yearly view)
  Map<int, double> _getMonthlyTotals() {
    Map<int, double> monthlyTotals = {};
    for (var record in salaryRecords) {
      final ts = record['timestamp'] as Timestamp?;
      if (ts == null) continue;
      final date = ts.toDate();
      if (date.year != selectedYear) continue;

      final month = date.month;
      final amtRaw = record['amount'];
      double amt = 0;
      if (amtRaw is num) amt = amtRaw.toDouble();
      monthlyTotals[month] = (monthlyTotals[month] ?? 0) + amt;
    }
    return monthlyTotals;
  }

  // 🔹 Build BarChartGroupData
  List<BarChartGroupData> _buildChartData(Map<int, double> totals, int count) {
    return List.generate(count, (i) {
      final key = i + 1;
      final total = totals[key] ?? 0.0;
      return BarChartGroupData(
        x: key,
        barRods: [
          BarChartRodData(
            toY: total,
            gradient: const LinearGradient(
              colors: [Color(0xFF8F9984), Color(0xFFB0B8A5)],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
            width: 12,
            borderRadius: BorderRadius.circular(4),
          )
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Map<int, double> totals = isYearly ? _getMonthlyTotals() : _getDailyTotals();
    final int count = isYearly ? 12 : DateUtils.getDaysInMonth(selectedYear, selectedMonth);

    // 🔹 Calculate maxY
    double maxY = (totals.values.isNotEmpty ? totals.values.reduce((a, b) => a > b ? a : b) : 0);
    if (maxY <= 0) maxY = 100;
    else {
      maxY = ((maxY / 500).ceil() * 500).toDouble();
      if (maxY < 100) maxY = 100;
    }

    double yInterval = (maxY / 4).ceilToDouble();
    if (yInterval <= 0) yInterval = 50;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isYearly
              ? "Salary Chart - $selectedYear"
              : "Salary Chart - ${DateFormat.MMMM().format(DateTime(selectedYear, selectedMonth))} $selectedYear",
        ),
        backgroundColor: const Color(0xFF8F9984),
      ),
      body: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: count * 30.0,
          height: MediaQuery.of(context).size.height * 0.75,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(40, 20, 20, 40),
            child: BarChart(
              BarChartData(
                maxY: maxY,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey.withOpacity(0.2),
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    axisNameWidget: const Padding(
                      padding: EdgeInsets.only(bottom: 16.0),
                      child: Text(
                        "Salary (RM)",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 55,
                      interval: yInterval,
                      getTitlesWidget: (value, meta) {
                        return Text("RM${value.toInt()}", style: const TextStyle(fontSize: 11));
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Text(
                        isYearly ? "Month" : "Day of Month",
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final key = value.toInt();
                        return Text(
                          isYearly
                              ? DateFormat.MMM().format(DateTime(selectedYear, key))
                              : key.toString(),
                          style: const TextStyle(fontSize: 10),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => Colors.grey.shade200,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final label = isYearly
                          ? DateFormat.MMMM().format(DateTime(selectedYear, group.x))
                          : 'Day ${group.x}';
                      return BarTooltipItem(
                        '$label\nRM ${rod.toY.toStringAsFixed(2)}',
                        const TextStyle(color: Colors.black),
                      );
                    },
                  ),
                ),
                barGroups: _buildChartData(totals, count),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

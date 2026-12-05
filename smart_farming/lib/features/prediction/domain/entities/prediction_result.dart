import '../../../../core/harvest_countdown.dart';

/// Hasil estimasi lengkap:
/// 1. Regresi: sisa hari menuju panen dari tanggal input
/// 2. Klasifikasi: fase pertumbuhan / kesiapan panen
class PredictionResult {
  const PredictionResult({
    required int daysLeft,
    required this.inputDate,
    DateTime? harvestDate,
    this.growthStage = 'Vegetatif (Pembesaran)',
    this.stageId = 1,
    this.estimatedTotalHst,
  }) : _estimatedDaysLeft = daysLeft,
       _harvestDate = harvestDate;

  final int _estimatedDaysLeft;
  final DateTime? _harvestDate;
  final DateTime inputDate;
  final String growthStage;
  final int stageId;
  final int? estimatedTotalHst;

  DateTime get harvestDate => _dateOnly(
    _harvestDate ?? inputDate.add(Duration(days: _estimatedDaysLeft)),
  );
  int get daysLeft => daysUntilHarvest(harvestDate);
  bool get isReady => daysLeft <= 0 || stageId == 2;

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

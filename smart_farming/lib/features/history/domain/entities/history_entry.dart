import '../../../prediction/domain/entities/prediction_request.dart';
import '../../../../core/harvest_countdown.dart';

/// Satu log prediksi yang tersimpan. Ini entitas bisnis riwayat,
/// bukan representasi tabel/JSON (itu tugas model di layer data).
class HistoryEntry {
  const HistoryEntry({
    required this.location,
    required this.inputDate,
    required int daysLeft,
    DateTime? harvestDate,
    required this.parameters,
  }) : _estimatedDaysLeft = daysLeft,
       _harvestDate = harvestDate;

  final int _estimatedDaysLeft;
  final DateTime? _harvestDate;
  final String location;
  final DateTime inputDate;
  final PredictionRequest parameters;

  DateTime get harvestDate {
    final target =
        _harvestDate ?? inputDate.add(Duration(days: _estimatedDaysLeft));
    return DateTime(target.year, target.month, target.day);
  }

  int get daysLeft => daysUntilHarvest(harvestDate);
  bool get isReady => daysLeft <= 0;
}

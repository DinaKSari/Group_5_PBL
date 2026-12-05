/// Hasil estimasi lengkap:
/// 1. Regresi: sisa hari menuju panen dari tanggal input
/// 2. Klasifikasi: fase pertumbuhan / kesiapan panen
class PredictionResult {
  const PredictionResult({
    required this.daysLeft,
    required this.inputDate,
    this.growthStage = 'Vegetatif (Pembesaran)',
    this.stageId = 1,
    this.estimatedTotalHst,
  });

  final int daysLeft;
  final DateTime inputDate;
  final String growthStage;
  final int stageId;
  final int? estimatedTotalHst;

  DateTime get harvestDate => inputDate.add(Duration(days: daysLeft));
  bool get isReady => daysLeft <= 0 || stageId == 2;
}

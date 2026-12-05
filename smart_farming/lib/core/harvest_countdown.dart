/// Sisa hari kalender hingga tanggal panen. Tanggal panen dihitung sebagai
/// hari ke-0; zona waktu/jam tidak memengaruhi hitungan.
int daysUntilHarvest(DateTime harvestDate, {DateTime? today}) {
  final current = today ?? DateTime.now();
  final targetDay = DateTime.utc(
    harvestDate.year,
    harvestDate.month,
    harvestDate.day,
  );
  final currentDay = DateTime.utc(current.year, current.month, current.day);
  final remaining = targetDay.difference(currentDay).inDays;
  return remaining < 0 ? 0 : remaining;
}

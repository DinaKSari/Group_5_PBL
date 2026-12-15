import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farming/core/harvest_countdown.dart';
import 'package:smart_farming/features/history/data/repositories/in_memory_history_repository.dart';
import 'package:smart_farming/features/history/domain/entities/history_entry.dart';
import 'package:smart_farming/features/prediction/domain/entities/prediction_request.dart';

void main() {
  HistoryEntry sample({
    String location = 'Greenhouse Uji',
    int daysLeft = 10,
  }) => HistoryEntry(
    location: location,
    inputDate: DateTime(2026, 10, 1),
    daysLeft: daysLeft,
    parameters: const PredictionRequest(
      plantAge: 20,
      temperature: 23,
      humidity: 78,
      tds: 720,
      ph: 6.0,
    ),
  );

  group('HistoryEntry entity', () {
    test(
      'countdown kalender berkurang satu setiap hari menuju tanggal target',
      () {
        final target = DateTime(2026, 7, 13);
        expect(daysUntilHarvest(target, today: DateTime(2026, 7, 12)), 1);
        expect(daysUntilHarvest(target, today: DateTime(2026, 7, 13)), 0);
        expect(daysUntilHarvest(target, today: DateTime(2026, 7, 14)), 0);
      },
    );

    test(
      'target panen riwayat tetap dan countdown dihitung ulang saat dibuka',
      () {
        final e = HistoryEntry(
          location: 'Greenhouse Uji',
          inputDate: DateTime(2026, 6, 13),
          daysLeft: 30,
          harvestDate: DateTime(2026, 7, 13),
          parameters: const PredictionRequest(
            plantAge: 20,
            temperature: 23,
            humidity: 78,
            tds: 720,
            ph: 6.0,
          ),
        );

        expect(e.harvestDate, DateTime(2026, 7, 13));
        expect(e.daysLeft, daysUntilHarvest(e.harvestDate));
        expect(sample(daysLeft: 0).isReady, isTrue);
      },
    );
  });

  group('InMemoryHistoryRepository (contract test)', () {
    test(
      'getHistory mengembalikan seed demo dan addEntry menyisipkan di depan',
      () async {
        final repo = InMemoryHistoryRepository.instance;
        final before = await repo.getHistory();
        final count = before.items.length;

        final outcome = await repo.addEntry(sample(location: 'Rak Baru'));
        expect(outcome.saved, isTrue);

        final after = await repo.getHistory();
        expect(after.items.length, count + 1);
        expect(after.items.first.location, 'Rak Baru');
      },
    );

    test('getHistory mengembalikan daftar salinan (immutable)', () async {
      final repo = InMemoryHistoryRepository.instance;
      final first = await repo.getHistory();
      final len = first.items.length;
      expect(() => (first.items as List).add(sample()), throwsUnsupportedError);
      final second = await repo.getHistory();
      expect(second.items.length, len);
    });
  });
}

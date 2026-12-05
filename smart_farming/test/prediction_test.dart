import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farming/core/failures.dart';
import 'package:smart_farming/features/prediction/data/models/prediction_request_model.dart';
import 'package:smart_farming/features/prediction/data/models/prediction_result_model.dart';
import 'package:smart_farming/features/prediction/data/repositories/fake_prediction_repository.dart';
import 'package:smart_farming/features/prediction/domain/entities/prediction_request.dart';

void main() {
  const repo = FakePredictionRepository();

  PredictionRequest validRequest() => const PredictionRequest(
    plantAge: 20,
    temperature: 23,
    humidity: 78,
    tds: 720,
    ph: 6.0,
  );

  group('FakePredictionRepository', () {
    test(
      'parameter valid menghasilkan prediksi hari-menuju-panen yang masuk akal',
      () async {
        final outcome = await repo.predict(validRequest());
        expect(outcome.failure, isNull);
        expect(outcome.result, isNotNull);
        expect(outcome.result!.daysLeft, inInclusiveRange(0, 60));
        expect(
          outcome.result!.harvestDate.isAfter(outcome.result!.inputDate),
          isTrue,
        );
      },
    );

    test('tanaman lebih muda memperpanjang sisa hari menuju panen', () async {
      final muda = await repo.predict(
        PredictionRequest(
          plantAge: 10,
          temperature: 23,
          humidity: 78,
          tds: 720,
          ph: 6.0,
        ),
      );
      final tua = await repo.predict(
        PredictionRequest(
          plantAge: 35,
          temperature: 23,
          humidity: 78,
          tds: 720,
          ph: 6.0,
        ),
      );
      expect(muda.result!.daysLeft, greaterThan(tua.result!.daysLeft));
    });

    test('parameter NaN mengembalikan LocalFailure tanpa crash', () async {
      final outcome = await repo.predict(
        const PredictionRequest(
          plantAge: double.nan,
          temperature: 23,
          humidity: 78,
          tds: 720,
          ph: 6.0,
        ),
      );
      expect(outcome.result, isNull);
      expect(outcome.failure, isA<LocalFailure>());
    });
  });

  group('PredictionRequestModel', () {
    test('toMap memakai nama kolom ML contract (umur_hst, suhu, kelembapan, tds, ph)', () {
      final map = PredictionRequestModel(validRequest()).toMap();
      expect(map.keys.toSet(), {'umur_hst', 'suhu', 'kelembapan', 'tds', 'ph'});
      expect(map['umur_hst'], 20);
    });

    test('toMap menyertakan lokasi & tanggal_input saat tersedia (riwayat backend)', () {
      final map = PredictionRequestModel(
        PredictionRequest(
          plantAge: 22,
          temperature: 24,
          humidity: 70,
          tds: 650,
          ph: 6.3,
          location: 'Greenhouse Blok C',
          inputDate: DateTime(2026, 11, 12),
        ),
      ).toMap();
      expect(map['lokasi'], 'Greenhouse Blok C');
      expect(map['tanggal_input'], '2026-11-12');
    });
  });

  group('PredictionResultModel', () {
    test('fromJson berhasil mem-parsing hasil regresi dan klasifikasi', () {
      final jsonResponse = {
        'days_left': 14,
        'estimated_total_hst': 45,
        'classification': {
          'stage_id': 1,
          'growth_stage': 'Vegetatif (Pembesaran)',
        },
      };

      final now = DateTime.now();
      final result = PredictionResultModel.fromJson(jsonResponse, now);

      expect(result.daysLeft, 14);
      expect(result.estimatedTotalHst, 45);
      expect(result.growthStage, 'Vegetatif (Pembesaran)');
      expect(result.stageId, 1);
      expect(result.isReady, isFalse);
    });

    test('tanggal panen server menjadi acuan countdown dinamis', () {
      final targetDate = DateTime.now().add(const Duration(days: 30));
      final result = PredictionResultModel.fromJson({
        'days_left': 30,
        'harvest_date':
            '${targetDate.year.toString().padLeft(4, '0')}-'
            '${targetDate.month.toString().padLeft(2, '0')}-'
            '${targetDate.day.toString().padLeft(2, '0')}',
      }, DateTime.now());

      expect(
        result.harvestDate,
        DateTime(targetDate.year, targetDate.month, targetDate.day),
      );
      expect(result.daysLeft, 30);
    });

    test('response tanpa days_left ditolak agar tidak dianggap siap panen', () {
      expect(
        () => PredictionResultModel.fromJson(const {}, DateTime(2026, 11, 12)),
        throwsFormatException,
      );
    });
  });
}

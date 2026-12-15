import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../notification/presentation/providers/notification_providers.dart';
import '../../data/monitoring_service.dart';
import '../providers/home_providers.dart';
import '../../../../config/app_version.dart';
import '../../../../core/error_messages.dart';
import '../../../../core/failures.dart';
import '../../../../core/remote_settings.dart';
import '../../../../core/session.dart';
import '../../../../routes.dart';

import 'package:smart_farming/core/app_colors.dart';

class ParamData {
  const ParamData(this.icon, this.value, this.label, this.range, this.tag);
  final IconData icon;
  final String value, label, range, tag;
}

List<ParamData> _paramsFrom(MonitoringData data) {
  const ranges = {
    'pH Air': (5.5, 6.5),
    'Nutrisi PPM': (560.0, 840.0),
    'Suhu': (20.0, 26.0),
    'Kelembaban': (70.0, 85.0),
  };

  String tag(String label, double v) {
    final (lo, hi) = ranges[label]!;
    return (v >= lo && v <= hi) ? 'Optimal' : 'Cek';
  }

  final s = data.sensor;
  return [
    ParamData(
      Icons.water_drop_outlined,
      s == null ? '--' : s.ph.toStringAsFixed(1),
      'pH Air',
      '5.5 – 6.5',
      s == null ? '-' : tag('pH Air', s.ph),
    ),
    ParamData(
      Icons.science_outlined,
      s == null ? '--' : s.tds.toStringAsFixed(0),
      'Nutrisi PPM',
      '560 – 840',
      s == null ? '-' : tag('Nutrisi PPM', s.tds),
    ),
    ParamData(
      Icons.thermostat_outlined,
      s == null ? '--' : '${s.suhu.toStringAsFixed(0)}°C',
      'Suhu',
      '20 – 26°C',
      s == null ? '-' : tag('Suhu', s.suhu),
    ),
    ParamData(
      Icons.cloud_outlined,
      s == null ? '--' : '${s.kelembapan.toStringAsFixed(0)}%',
      'Kelembaban',
      '70 – 85%',
      s == null ? '-' : tag('Kelembaban', s.kelembapan),
    ),
  ];
}

/// Halaman Home & Dashboard terintegrasi dalam satu file ringkas.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _scheduleCountdownRefresh();
    // Minta izin notifikasi setelah pengguna masuk ke halaman utama (bukan di splash)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationRepositoryProvider).requestPermissionAndSubscribe();
    });
  }

  void _scheduleCountdownRefresh() {
    _countdownTimer?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _countdownTimer = Timer(
      nextDay.difference(now) + const Duration(milliseconds: 100),
      () {
        if (!mounted) return;
        setState(() {});
        _scheduleCountdownRefresh();
      },
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(monitoringProvider);
    await ref.read(monitoringProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final monitoring = ref.watch(monitoringProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            const HeaderTile(),
            Transform.translate(
              offset: const Offset(0, -28),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    monitoring.maybeWhen(
                      data: (d) => BatchTile(
                        daysLeft: d.prediction?.daysLeft ?? 0,
                        estimate: d.prediction == null
                            ? '-'
                            : _fmtDate(d.prediction!.harvestDate),
                        currentHst: (d.prediction?.currentHst ?? 0).round(),
                        totalHst: d.prediction?.totalHst ?? 1,
                      ),
                      orElse: () => const BatchTile(
                        daysLeft: 0,
                        estimate: 'Tarik untuk memuat data',
                        currentHst: 0,
                        totalHst: 1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    PredictionTile(onTap: () => context.go(AppRoute.prediksi)),
                    const SizedBox(height: 10),
                    SensorEntryTile(onTap: () => openSensorEntry(context)),
                    const VersionNoticeBanner(),
                    const SizedBox(height: 22),
                    const SectionTile(title: 'PARAMETER KRITIS'),
                    const SizedBox(height: 4),
                    _SensorSubtitle(monitoring: monitoring),
                    const SizedBox(height: 8),
                    monitoring.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      error: (e, st) => _DataNotice(
                        message: 'Data pemantauan gagal dimuat: $e',
                        onRetry: () => ref.invalidate(monitoringProvider),
                      ),
                      data: (d) => d.failure == null
                          ? ParamGrid(params: _paramsFrom(d))
                          : _DataNotice(
                              message: d.failure!,
                              onRetry: () => ref.invalidate(monitoringProvider),
                            ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Alasan kenapa grid kosong — server mati, sesi habis, atau mode Tamu.
class _DataNotice extends StatelessWidget {
  const _DataNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.muted, size: 28),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

String _fmtDate(DateTime d) {
  const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Baris kecil di bawah "PARAMETER KRITIS": dari mana angka ini datang, dan
/// jalan pintas mencatat sendiri kalau belum ada apa-apa.
class _SensorSubtitle extends StatelessWidget {
  const _SensorSubtitle({required this.monitoring});
  final AsyncValue<MonitoringData> monitoring;

  @override
  Widget build(BuildContext context) {
    return monitoring.maybeWhen(
      data: (d) => Row(
        children: [
          Expanded(
            child: Text(
              d.sensor == null
                  ? 'Belum ada data sensor — catat parameter kebun kalian'
                  : 'Live dari backend • ${d.sensor!.lokasi} • ${_fmtTime(d.sensor!.updatedAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ),
          if (d.sensor == null)
            TextButton(
              onPressed: () => openSensorEntry(context),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text(
                'Catat sekarang',
                style: TextStyle(fontSize: 11),
              ),
            ),
        ],
      ),
      error: (e, st) => Align(
        alignment: Alignment.centerLeft,
        child: Text(
          e is Failure ? e.message : ErrorMessages.fromException(e),
          style: const TextStyle(color: AppColors.warn, fontSize: 11),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

String _fmtTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Alias agar dashboard dan home menjadi satu kesatuan di file ini
typedef DashboardPage = HomePage;

class HeaderTile extends ConsumerWidget {
  const HeaderTile({super.key});

  Future<void> _copyDebugToken(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref
        .read(notificationRepositoryProvider)
        .currentOrFreshToken();
    final token = result.token;
    if (token != null) {
      await Clipboard.setData(ClipboardData(text: token));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('FCM Token berhasil disalin ke clipboard (Debug)'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 18,
        16,
        56,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF14472C), AppColors.accent],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selada Seperti Anak Sendiri',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                GestureDetector(
                  onLongPress: kDebugMode
                      ? () => _copyDebugToken(context, ref)
                      : null,
                  child: const Text(
                    'Halo, Petani Selada 👋',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pantau pertumbuhan & prediksi waktu panen akurat',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Builder(
            builder: (context) {
              final notifications = ref.watch(notificationMailboxProvider);
              final unreadCount = notifications.maybeWhen(
                data: (entries) =>
                    entries.where((entry) => !entry.isRead).length,
                orElse: () => 0,
              );

              return IconButton(
                onPressed: () => context.push(AppRoutes.notifications),
                tooltip: 'Notifikasi',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                  child: const Icon(
                    Icons.notifications_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class BatchTile extends StatelessWidget {
  const BatchTile({
    super.key,
    this.daysLeft = 12,
    this.estimate = 'Jumat, 26 September 2026',
    this.currentHst = 22,
    this.totalHst = 34,
  });

  final String estimate;
  final int daysLeft, currentHst, totalHst;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 3,
      shadowColor: Colors.black26,
      color: isDark ? const Color(0xFF1D2620) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '⚡ Batch Terpantau',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$daysLeft',
                  style: TextStyle(
                    color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  daysLeft == 0 ? 'Siap Panen' : 'Hari Lagi',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: daysLeft == 0 ? 15 : 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Menuju Panen',
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.text,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  'Estimasi: $estimate',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: currentHst / totalHst,
                minHeight: 7,
                color: AppColors.accent,
                backgroundColor: isDark
                    ? const Color(0xFF2C3930)
                    : const Color(0xFFE6EAE7),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$currentHst HST (Saat Ini)',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
                Text(
                  'Total ~$totalHst HST',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PredictionTile extends StatelessWidget {
  const PredictionTile({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF1C2E22) : const Color(0xFFDDF0E4),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.monitor_heart_outlined, color: Colors.white),
          ),
        ),
        title: Text(
          'Mulai Prediksi Baru',
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.text,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        subtitle: const Text(
          'Input parameter tinggi, pH, dan PPM selada',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: isDark ? Colors.white70 : AppColors.text,
        ),
      ),
    );
  }
}

/// Peringatan versi APK tertinggal dari `minimum_supported_version` Remote Config.
///
/// Sengaja TANPA tombol tutup dan TANPA memblokir UI: distribusi APK di luar
/// Play Store berarti tidak ada jalur upgrade paksa, jadi satu nilai Remote
/// Config yang salah tidak boleh membuat aplikasi tidak bisa dipakai — hanya
/// memberi tahu.
class VersionNoticeBanner extends StatelessWidget {
  const VersionNoticeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!RemoteSettings.isOutdated(appVersion)) return const SizedBox.shrink();
    final minimum = RemoteSettings.minimumSupportedVersion;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3E0),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFB74D)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.system_update_outlined,
              size: 20,
              color: Color(0xFF9A5B00),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Versi aplikasi ini ($appVersion) lebih lama dari versi minimum $minimum. '
                'Ambil APK terbaru dari pengelola LettuGrow supaya data tetap cocok dengan server.',
                style: const TextStyle(
                  color: Color(0xFF6E4300),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pintu tunggal ke pencatatan manual. Mode Tamu tidak punya pemilik baris,
/// jadi diberi pesan alih-alih dilempar guard router kembali ke splash.
void openSensorEntry(BuildContext context) {
  if (Session.isGuest) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Masuk untuk mencatat parameter kebun kalian.'),
      ),
    );
    return;
  }
  context.push(AppRoute.sensor);
}

/// Pintu ke pencatatan parameter manual (keputusan P4: belum ada sensor IoT).
class SensorEntryTile extends StatelessWidget {
  const SensorEntryTile({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFDF3E2),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: const DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFB26A00),
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Icon(Icons.edit_note_rounded, color: Colors.white),
          ),
        ),
        title: const Text(
          'Catat Parameter Kebun',
          style: TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        subtitle: const Text(
          'Ukur tangan, lalu isi umur HST, suhu, lembap, TDS & pH',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.text,
        ),
      ),
    );
  }
}

class SectionTile extends StatelessWidget {
  const SectionTile({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          color: isDark ? Colors.white70 : AppColors.text,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class ParamGrid extends StatelessWidget {
  const ParamGrid({super.key, required this.params});
  final List<ParamData> params;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: params.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 128,
      ),
      itemBuilder: (_, i) => ParamTile(params[i]),
    );
  }
}

class ParamTile extends StatelessWidget {
  const ParamTile(this.data, {super.key});
  final ParamData data;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D2620) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF28382D) : AppColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(data.icon, size: 20, color: AppColors.accent),
                ChipTag(data.tag),
              ],
            ),
            const Spacer(),
            Text(
              data.value,
              style: TextStyle(
                color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              data.label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              data.range,
              style: TextStyle(
                color: isDark ? Colors.white38 : const Color(0xFFB0B8B3),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChipTag extends StatelessWidget {
  const ChipTag(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF26392D) : AppColors.chip,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

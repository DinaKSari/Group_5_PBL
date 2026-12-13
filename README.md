# 🌱 Aplikasi Prediksi Estimasi Waktu Panen Tanaman Selada

**Project-Based Learning (PBL) — Kelompok 5**

Aplikasi mobile berbasis **Machine Learning** untuk membantu pengguna, khususnya petani selada, dalam memperoleh **estimasi waktu panen tanaman selada** berdasarkan data pertumbuhan dan kondisi lingkungan.

> **Stack aktif (2026-12-07):** Flutter → Flask (autentikasi, CRUD, inferensi ML) → MySQL.
> Laravel sudah dihapus; penyebutan Laravel pada catatan bertanggal di bagian bawah adalah arsip
> implementasi sebelumnya, bukan petunjuk menjalankan backend.

---

## 👥 Anggota Kelompok

| No | Nama                                    | NIM            | Peran                                                         |
| -- | --------------------------------------- | -------------- | ------------------------------------------------------------- |
| 1  | **Dina Kumala Sari**                    | `244107020072` | Ketua Tim, Mobile Developer, ML Engineer, Koordinator QA Plan |
| 2  | **M. Yahya Irvansyah**                  | `244107020032` | Mobile Developer, ML Engineer, Unit Testing                   |
| 3  | **Muhammad Pearl Ocshada**              | `244107020064` | Backend Developer, Mobile Developer, ML Engineer, API Testing |
| 4  | **Sharren Elvaretta Pratamadya Fianto** | `244107020191` | Dokumentator, Mobile Developer, ML Engineer, Tester           |
| 5  | **Anselmus Marcel Putra Andria**        | `244107020141` | Tester, Dokumentator, Mobile Developer, ML Engineer           |

---

## 📌 Deskripsi Project

Project ini merupakan pengembangan aplikasi mobile untuk membantu pengguna dalam **memprediksi dan mengestimasi waktu panen tanaman selada** dengan memanfaatkan teknologi **Machine Learning**.

Aplikasi menggunakan data pertumbuhan tanaman dan kondisi lingkungan seperti:

* Suhu
* Kelembapan
* TDS
* pH
* Umur atau jumlah hari pertumbuhan tanaman

Data tersebut akan diproses oleh model Machine Learning untuk menghasilkan estimasi waktu menuju panen.

Aplikasi mobile dikembangkan menggunakan **Flutter**, sedangkan model Machine Learning akan diintegrasikan melalui **REST API menggunakan Flask**.

---

## 🎯 Tujuan Project

Project ini memiliki beberapa tujuan utama:

1. Mengembangkan model Machine Learning untuk melakukan estimasi jumlah hari menuju panen tanaman selada.
2. Mengembangkan REST API menggunakan Flask sebagai penghubung aplikasi mobile dengan model Machine Learning.
3. Mengembangkan aplikasi mobile menggunakan Flutter.
4. Mengintegrasikan Flutter, REST API Flask, Machine Learning, dan database.
5. Menyediakan fitur input parameter tanaman, prediksi waktu panen, hasil prediksi, dan riwayat prediksi.
6. Melakukan pengujian perangkat lunak melalui unit testing, API testing, integration testing, dan system testing.
7. Menghasilkan prototype aplikasi yang dapat dikembangkan lebih lanjut.

---

## 💡 Konsep Aplikasi

Secara umum, alur aplikasi adalah:

```text
Input Data Tanaman
        ↓
Validasi Input
        ↓
Flutter Mobile App
        ↓
REST API Flask
        ↓
Preprocessing
        ↓
Machine Learning Model
        ↓
Prediksi Waktu Panen
        ↓
Response JSON
        ↓
Flutter
        ↓
Hasil Prediksi
        ↓
Riwayat Prediksi
```

Arsitektur sistem yang dirancang adalah:

```text
Flutter UI
    ↓
State Management
    ↓
API Service / HTTP Client
   ↓
Flask REST API (Firebase auth, CRUD, validasi, dan inferensi ML)
   ↓
MySQL (user, riwayat prediksi, sensor readings, activity logs)
   ↓
Validation & Preprocessing
    ↓
Machine Learning Model
    ↓
JSON Response
    ↓
Flutter UI
```

> **Arsitektur saat ini:** Flutter memanggil satu Flask backend di port 8000. Flask memverifikasi
> Firebase ID token di server, mengambil UID dari klaim token (bukan body/query), menjalankan CRUD
> MySQL, dan memanggil model prediksi secara lokal dalam proses yang sama.

Rancangan arsitektur dan pipeline Machine Learning mengikuti rancangan teknis pada proposal.

---

## ✨ Fitur Utama

### 1. 🌱 Input Parameter Pertanian

Pengguna dapat memasukkan parameter yang diperlukan untuk melakukan prediksi, seperti:

* Suhu
* Kelembapan
* TDS
* pH
* Umur pertumbuhan tanaman

### 2. 🤖 Prediksi Waktu Panen

Model Machine Learning memproses data yang diberikan pengguna untuk menghasilkan estimasi waktu menuju panen.

### 3. 📊 Hasil Prediksi

Hasil prediksi ditampilkan pada aplikasi mobile sehingga pengguna dapat mengetahui estimasi waktu panen berdasarkan parameter yang dimasukkan.

### 4. 📋 Riwayat Prediksi

Hasil prediksi dapat disimpan dan ditampilkan kembali sebagai riwayat.

### 5. ✅ Validasi Input

Aplikasi melakukan validasi terhadap input pengguna untuk mencegah:

* Data kosong
* Tipe data yang tidak sesuai
* Nilai yang tidak valid
* Nilai negatif pada parameter tertentu

### 6. 🔗 REST API Integration

Flutter berkomunikasi dengan backend Flask melalui REST API untuk mengirim data input dan menerima hasil prediksi.

Daftar fitur utama tersebut mengacu pada rancangan produk pada proposal PBL.

---

## 🧠 Machine Learning

Sistem Machine Learning pada proyek ini menggunakan dua model yang mendukung keluaran aplikasi:

1. **Regresi**: Memperkirakan jumlah hari menuju panen (`days_left`) berdasarkan parameter lingkungan dan umur tanaman.
2. **Klasifikasi**: Mengklasifikasikan fase pertumbuhan / kesiapan panen tanaman (*Semai*, *Vegetatif*, *Siap Panen*).

### Dataset

Dataset yang digunakan:

**Lettuce Growth Days Analysis**

Sumber:
* [Kaggle — Lettuce Growth Days Analysis](https://www.kaggle.com/datasets/jurijsruko/lettuce)
* File training: `ML/data/lettuce_dataset_training.csv` (2.213 baris data) & `ML/data/lettuce_dataset_updated.xlsx`

Variabel dataset yang digunakan:

| Variabel    | Keterangan              |
| ----------- | ----------------------- |
| Plant ID    | Identitas tanaman       |
| Date        | Tanggal pengamatan      |
| Temperature | Suhu (°C)               |
| Humidity    | Kelembapan (%)          |
| TDS Value   | Nilai TDS (ppm)         |
| pH Level    | Tingkat pH              |
| Growth Days | Umur tanaman (HST)      |

### Pipeline Machine Learning

```text
Dataset (lettuce_dataset_training.csv)
   ↓
Data Cleaning & EDA (model_ml_pbl_group5.ipynb)
   ↓
Preprocessing & Feature Engineering
   ↓
Train/Test Split (80:20)
   ↓
Training & Evaluasi Model:
   ├── 1. Regresi (LinearRegression vs RandomForest vs XGBoost)
   ├── 2. Klasifikasi (KNN vs SVM vs Naive Bayes vs RandomForest vs XGBoost)
   ↓
Evaluasi & Validasi Model (baseline, CV-F1, confusion matrix, ROC-AUC)
   ↓
Export Artefak Model (model.joblib, classifier.joblib)
   ↓
Flask REST API Microservice (app.py)
   ↓
Flutter Mobile App (Smart Farming)
```

### Model & Hasil Evaluasi

> **Catatan metodologis (penting, dibaca jujur).** Label klasifikasi fase
> `stage_class` adalah **fungsi deterministik** dari `umur_hst` (≤14 → Semai,
> 15–35 → Vegetatif, >35 → Siap Panen), sementara `umur_hst` juga menjadi fitur
> input. Akibatnya tugas klasifikasi **separable sempurna** — akurasi ~1.0 pada
> Naive Bayes / Random Forest / XGBoost **bukan "penemuan" model**, melainkan
> konsekuensi definisi label. Model aplikasi difokuskan pada **regresi**
> (estimasi `days_left`) dan **klasifikasi** fase tanaman. Untuk membuktikan hal
> ini, pipeline menyertakan **baseline** (prediksi kelas mayoritas), **cross-validation
> stratified 5-fold**, **confusion matrix**, **ROC-AUC (OvR)**, dan varian
> **ENV-ONLY** (klasifikasi tanpa umur). Seluruh metrik tersimpan di
> `ML/api/artifacts/features.json`; figur di `ML/reports/`.

#### 1. Pemodelan Regresi (Estimasi Hari Panen) — *model inti*
* **Kandidat**: `LinearRegression`, `RandomForestRegressor`, `XGBoost`.
* **Metrik**: MAE, RMSE, $R^2$ (test split 80:20) + waktu latih & inferensi.

| Model | MAE | RMSE | $R^2$ | Inferensi (ms/sampel) |
| --- | --- | --- | --- | --- |
| **Linear Regression** *(terpilih)* | 0.285 | 0.507 | 0.999 | 0.005 |
| **Random Forest Regressor** | 0.307 | 0.587 | 0.998 | 0.055 |
| **XGBoost** | 0.328 | 0.552 | 0.998 | 0.014 |

*Model terbaik (RMSE minimum) = Linear Regression, disimpan ke `artifacts/model.joblib`.
Regresi inilah yang menghasilkan estimasi "X hari lagi" di aplikasi.*

#### 2. Pemodelan Klasifikasi (Fase Kesiapan Panen) — *degeneratif, lihat catatan*
* **Kelas target**: `0` Semai (1–14 HST), `1` Vegetatif (15–35 HST), `2` Siap Panen (>35 HST).
* **Kandidat**: KNN, SVM, Gaussian Naive Bayes, Random Forest, XGBoost.
* **Metrik**: Akurasi, F1 (macro), CV-F1 (5-fold), ROC-AUC (OvR).

| Model | Akurasi | F1 (macro) | CV-F1 (5-fold) | ROC-AUC (OvR) |
| --- | --- | --- | --- | --- |
| KNN | 0.9458 | 0.9470 | 0.9109 ± 0.008 | 0.9899 |
| SVM | 0.6862 | 0.5219 | 0.5002 ± 0.012 | 0.9979 |
| Naive Bayes | 1.0000 | 1.0000 | 0.9987 ± 0.001 | 1.0000 |
| Random Forest | 1.0000 | 1.0000 | 0.9994 ± 0.001 | 1.0000 |
| **XGBoost** *(terpilih by CV-F1)* | 1.0000 | 1.0000 | 1.0000 ± 0.000 | 1.0000 |

* **Baseline (kelas mayoritas)**: akurasi **0.4831**.
* **ENV-ONLY (tanpa `umur_hst`)**: akurasi **0.6479** — kontras jujur: tanpa umur,
  lingkungan saja hampir tidak bisa memisahkan fase (mendekati baseline),
  menegaskan bahwa ~1.0 berasal dari kebocoran label-umur, bukan sinyal lingkungan.
* **Confusion matrix** (XGBoost, baris=aktual): diagonal `[132, 214, 97]`, nol error.
* Model terpilih disimpan ke `artifacts/classifier.joblib` (dipakai hanya sebagai
  pelabelan fase; keputusan panen sesungguhnya dari regresi `days_left`).

**Figur evaluasi** (dihasilkan `python ML/api/train.py`): `ML/reports/confusion_matrix.png`,
`roc_auc.png`, `feature_importance.png`.

---

## 🛠️ Teknologi yang Digunakan

### Mobile

* Flutter
* Dart
* HTTP Client
* Provider / Riverpod

### Backend

* Python
* Flask
* REST API
* JSON

### Machine Learning

* Python
* Pandas
* NumPy
* Scikit-learn
* Joblib / Pickle
* Google Colab

### Testing & Development

* Git
* GitHub
* Postman
* unittest (Python/Flask)
* Flutter Test
* Black-box Testing
* Integration Testing

---

# 📅 Progress Mingguan

Progress pengembangan mengikuti roadmap 16 minggu yang telah ditentukan dalam proposal PBL.

> **Keterangan:** Checklist akan diperbarui selama proses pengembangan project.

---

## 🟢 Minggu 1 — Inisiasi Project

**Target:**

* [x] Pembentukan kelompok
* [x] Pembagian peran anggota
* [x] Identifikasi masalah
* [x] Menentukan ide project
* [x] Menentukan scope awal
* [x] Menentukan mata kuliah yang diintegrasikan

**Output:**

Scope awal project dan pembagian tanggung jawab anggota.

---

## 🟢 Minggu 2 — Studi Dataset & Kebutuhan

**Target:**

* [x] Mencari kandidat dataset
* [x] Mempelajari dataset pertumbuhan selada
* [x] Identifikasi variabel dataset
* [x] Menentukan kebutuhan sistem
* [x] Menentukan target Machine Learning

**Output:**

Kandidat dataset dan requirement awal sistem.

---

## 🟢 Minggu 3 — EDA & Perancangan Sistem

**Target:**

* [x] Exploratory Data Analysis
* [x] Analisis distribusi data
* [x] Analisis missing value
* [x] Analisis outlier
* [x] Analisis korelasi
* [x] Perancangan alur aplikasi
* [x] Perancangan arsitektur sistem

**Output:**

Hasil EDA, studi kelayakan, dan desain awal sistem.

---

## 🟢 Minggu 4 — Finalisasi Proposal & QA Plan

**Target:**

* [x] Finalisasi proposal PBL
* [x] Finalisasi scope project
* [x] Menentukan strategi pengujian
* [x] Menyusun QA Plan awal
* [x] Menentukan test case awal

**Output:**

Proposal PBL dan QA Plan.

**Checkpoint: CP-1 — Proposal**

---

## 🟢 Minggu 5 — Preprocessing & Baseline Model

**Target:**

* [x] Data cleaning
* [x] Preprocessing dataset
* [x] Feature engineering
* [x] Train/test split
* [x] Membuat baseline model
* [x] Scaffolding project Flutter
* [x] Scaffolding Flask API

**Output:**

Baseline Machine Learning model dan skeleton aplikasi.

---

## 🟢 Minggu 6 — Model Comparison & Evaluation

**Target:**

* [x] Training SVM
* [x] Training KNN
* [x] Training Naive Bayes
* [x] Training XGBoost
* [x] Membandingkan performa model
* [x] Menghitung Akurasi
* [x] Menghitung Precision (macro)
* [x] Menghitung Recall (macro)
* [x] Menghitung F1 (macro)
* [x] Menghitung ROC-AUC(OvR)
* [x] Menghitung Waktu tuning / prediksi 
* [x] Menentukan kandidat model terbaik

**Output:**

Perbandingan performa model Machine Learning.

---

## 🟢 Minggu 7 — Model Export, API & UI

**Target:**

* [x] Export model (Regresi dan Klasifikasi)
* [x] Implementasi Flask REST API untuk `/api/health` dan prediksi
* [x] Membuat form input Flutter
* [x] Implementasi API service Flutter
* [x] Implementasi komunikasi Flutter → Flask

**Output:**

API Flask dengan model regresi dan klasifikasi serta UI prediksi aplikasi.

---

## 🟢 Minggu 8 — Integrasi Awal & Demo

**Target:**

* [x] Integrasi Flask + Machine Learning
* [x] Pengujian request/response backend
* [x] Integrasi Flutter + Flask
* [x] Demo fitur awal
* [x] Perbaikan bug awal

**Output:**

Backend Flask stabil untuk prediksi dan aplikasi dapat memanggil API melalui HTTP.

**Checkpoint: CP-2 — Milestone 1**

---

## 🟢 Minggu 9 — End-to-End Prediction

**Target:**

* [x] Integrasi Flutter → Flask
* [x] Integrasi Flask → Model ML
* [x] Implementasi prediction flow
* [x] Penyimpanan hasil prediksi
* [x] Penyusunan test case prediksi

**Output:**

Alur prediksi end-to-end berhasil, termasuk Firebase Bearer token.

---

## 🟢 Minggu 10 — Database & Riwayat

**Target:**

* [x] Implementasi database MySQL
* [x] Penyimpanan prediksi dan sensor
* [x] Implementasi halaman riwayat
* [x] Error handling
* [x] Empty state dan loading state

**Output:**

Riwayat prediksi dan pembacaan sensor tersimpan serta dipisahkan berdasarkan UID pengguna.

---

## 🟢 Minggu 11 — Migrasi Backend & Penyempurnaan Sistem

**Target:**

* [x] Mengganti Laravel dengan Flask sebagai backend tunggal
* [x] Migrasi autentikasi Firebase ke Flask
* [x] CRUD prediksi, sensor, dan pengaturan profil pengguna
* [x] Penyempurnaan API dan validasi input
* [x] Perbaikan bug integrasi

**Output:**

Arsitektur aktif Flutter → Flask → MySQL + ML, tanpa dependency Laravel/PHP.

---

## 🟢 Minggu 12 — Dashboard Admin & Interim QA

**Target:**

* [x] Menambahkan halaman login dan dashboard admin Flask
* [x] Menampilkan prediksi, sensor, pengguna, dan aktivitas
* [x] Mengedit dan menghapus data dari panel admin
* [x] Menambahkan CSRF protection dan rate limit login
* [x] Menjalankan integration/unit test backend

**Output:**

Panel `/admin` tersedia beserta tes login dan CRUD admin.

**Checkpoint: CP-3 — Milestone 2**

---

## 🟡 Minggu 13 — Regression & Compatibility Testing

**Target:**

* [x] Regression testing backend dan Flutter
* [x] Pengujian API kontrak dengan Flutter
* [x] Pengujian mode tamu dan sesi kedaluwarsa
* [x] Pengujian pada perangkat Android (Infinix X6871)
* [ ] Pengujian kompatibilitas tambahan pada perangkat fisik lain

**Output:**

Regression Flutter–Flask dan pemeriksaan Android sudah dilakukan. Satu skenario navigasi Appium
masih gagal karena timeout pada WebdriverIO/Appium; pengecekan manual lewat ADB menunjukkan
halaman Prediksi dapat dibuka. Pengujian pada perangkat fisik tambahan belum dilakukan.

---

## 🟡 Minggu 14 — Performance & Bug Fixing

**Target:**

* [x] Pengujian waktu respons API dan inferensi
* [x] Identifikasi error startup dan database
* [x] Perbaikan import, health check, dan konfigurasi environment
* [x] Penyempurnaan release candidate
* [ ] Pengukuran beban multi-pengguna dalam skala besar

**Output:**

Release candidate lokal berhasil dengan Flask, MySQL, Firebase, dan Flutter.

---

## 🟡 Minggu 15 — Final Evaluation & Testing

**Target:**

* [x] Evaluasi ulang Machine Learning
* [x] Final API dan regression test
* [x] Final integration test backend
* [x] Menyiapkan dan menjalankan pengujian E2E Playwright untuk dashboard admin/API
* [x] Menjalankan pengujian E2E Appium pada perangkat Android
* [x] Pembaruan dokumentasi dan panduan demo
* [ ] Pengujian publikasi melalui tunnel pada semua lokasi jaringan

**Output:**

Versi akhir aplikasi dan dokumentasi siap untuk presentasi/demonstrasi. Pengujian otomatis
Playwright mencakup login/admin dashboard, navigasi, tabel data, dan health/proteksi API. Appium
telah menguji alur Android; rincian hasil dan kendala ada di dokumen bukti pengujian. Pengujian
publik melalui tunnel di semua lokasi jaringan masih tertunda.

---

## 🟡 Minggu 16 — Finalisasi & Demo

**Target:**

* [x] Demo aplikasi
* [x] Finalisasi dokumentasi
* [x] Repository cleanup backend
* [x] Finalisasi README
* [x] Penyusunan bukti unit/API dan E2E testing (Flutter, Flask, Playwright, Appium)
* [ ] Presentasi final oleh tim

**Output:**

Project PBL dalam keadaan siap untuk demo dan presentasi.

**Checkpoint: CP-4 — Final**

---

# 🧪 Quality Assurance

Pengujian sistem dilakukan untuk memastikan setiap bagian aplikasi berjalan sesuai kebutuhan.

Jenis pengujian yang digunakan:

| Jenis Testing               | Tools / Metode                 | Target                                    |
| --------------------------- | ------------------------------ | ----------------------------------------- |
| Unit Testing Backend        | unittest (Python/Flask)              | API, auth, validasi, CRUD, admin       |
| Unit/Widget Testing Flutter | flutter test                   | Validator, model, widget, HTTP contract |
| API Testing                 | unittest client / Postman      | Request, response, status, error handling |
| Integration Testing         | Flutter + Flask + MySQL + ML   | Alur prediksi end-to-end                  |
| Black-box Testing           | Requirement-based              | Kesesuaian fungsi                         |
| White-box Testing           | Logic review + unit test       | Jalur logika penting                      |
| Usability Testing           | Skenario / observasi           | Kemudahan penggunaan                      |
| Compatibility Testing       | Android device/emulator        | Kompatibilitas perangkat                  |
| Browser E2E Testing          | Playwright                      | Login/admin dashboard, navigasi, tabel, API health dan proteksi |
| Android E2E Testing          | Appium + WebdriverIO            | Dashboard, form prediksi, proses prediksi, riwayat, navigasi     |
| Performance Testing         | Response/inference measurement | Identifikasi bottleneck                   |

Project memiliki target minimal **15 test case fungsional**. Pengujian backend mencakup
**16 tes Flask**, sedangkan pengujian Flutter mencakup **80 tes** untuk domain, kontrak HTTP, auth,
validator, repository, dan widget. Pengujian Playwright sudah dilakukan; suite berisi **14 test
case** untuk autentikasi, dashboard admin, navigasi, tabel data, dan health/proteksi API. Bukti
screenshot tersedia di `Screenshots/Testing_Playwright/`.
Pengujian Appium di perangkat Infinix X6871 mencatat **6 PASS dan 1 FAILED teknis** pada navigasi
otomatis (`TC-NAV-001` timeout); halaman Prediksi tetap berhasil dibuka pada pemeriksaan manual
ADB. Lihat [dokumen hasil pengujian](Screenshots/Testing_Playwright/Testing.md) untuk rincian
Appium. Artefak repository yang diperiksa belum memuat ringkasan PASS/FAIL dan tanggal eksekusi
Playwright; lengkapi ringkasan tersebut bila diperlukan sebagai bukti audit. Status traceability
ada di `Documents/QA/RTM_Kelompok5.xlsx`.

---

# 📋 Test Case

| ID | Skenario | Expected Result |
|---|---|---|
| TC-001 | Input parameter valid | Prediksi ditampilkan |
| TC-002 | Field wajib kosong | Validasi ditampilkan |
| TC-003 | Input teks pada field numerik | Input ditolak / validasi |
| TC-004 | Nilai negatif atau di luar rentang | Validasi gagal |
| TC-005 | API JSON valid | HTTP `200/201` dan response sesuai |
| TC-006 | API data tidak lengkap | HTTP `422` dengan daftar error per-field |
| TC-007 | Model dipanggil | Nilai prediksi dikembalikan |
| TC-008 | API atau MySQL tidak tersedia | Error informatif tanpa data palsu |
| TC-009 | Simpan prediksi | Riwayat dan sensor tersimpan untuk pengguna aktif |
| TC-010 | Buka aplikasi Android | Aplikasi berjalan |
| TC-011 | Navigasi | Perpindahan halaman sesuai alur |
| TC-012 | Loading request | Loading ditampilkan |
| TC-013 | JSON tidak sesuai | Aplikasi tidak crash |
| TC-014 | History kosong | Empty state ditampilkan |
| TC-015 | Prediksi end-to-end | Alur lengkap berhasil |
| TC-016 | Performance API dan inferensi | Tidak ada antre/timeout tidak wajar |
| TC-017 | Compatibility emulator/perangkat Android | Aplikasi ter-install dan berfungsi |
| TC-018 | Usability login → prediksi → riwayat | Pengguna menyelesaikan alur tanpa panduan |
| TC-019 | Prioritas base URL: dart-define → Remote Config → default | URL tersusun dan dinormalisasi dengan benar |
| TC-020 | Remote Config gagal/tidak tersedia | Nilai lama/default tetap dipakai tanpa crash |
| TC-021 | Versi APK lebih lama dari minimum Remote Config | Banner versi ditampilkan |
| TC-022 | Entri sensor di luar rentang | Ditolak perangkat dan server |
| TC-023 | Entri sensor valid | `POST /api/sensor` membalas `201` |
| TC-024 | Mode tamu/sesi kedaluwarsa/server mati | Tidak ada request tanpa auth atau data palsu |
| TC-025 | Penyalaan MySQL → Flask → ngrok | Urutan layanan dan health check berjalan idempoten |
| TC-026 | APK release ditandatangani | Verifikasi APK menggunakan keystore rilis |
| TC-027 | Build rilis hanya HTTPS | Cleartext hanya tersedia pada konfigurasi debug |
| TC-028 | Login panel admin | Kredensial benar membuka dashboard; salah menolak login |
| TC-029 | Proteksi CSRF panel admin | Operasi edit/hapus tanpa CSRF ditolak |
| TC-030 | CRUD prediksi dari admin | Edit menghitung ulang ML; hapus menghapus record milik target |
| TC-031 | CRUD sensor dari admin | Edit/hapus pembacaan sensor berhasil |

---

# 📁 Struktur Repository

Kondisi backend saat ini: `Flutter → Flask → MySQL + ML`.

```text
Group_5_PBL/
│
├── ML/
│   ├── api/
│   │   ├── app.py                 Flask app, health, dan inferensi ML
│   │   ├── backend_api.py         auth Firebase, model ORM, REST API, CRUD
│   │   ├── admin_panel.py         dashboard admin Flask session
│   │   ├── setup_admin.py         konfigurasi akun admin lokal
│   │   ├── templates/admin/       halaman login/dashboard/edit/tabel admin
│   │   ├── test_app.py            16 tes Flask API dan admin
│   │   ├── train.py               pelatihan ulang model
│   │   ├── requirements.txt       dependency Python
│   │   └── artifacts/             model.joblib, classifier.joblib
│   ├── data/                      dataset training
│   ├── reports/                   grafik evaluasi
│   └── README.md                  panduan backend dan model
│
├── smart_farming/
│   ├── lib/                       aplikasi Flutter Clean Architecture
│   ├── test/                      80 tes Flutter
│   ├── android/                   konfigurasi Android dan Firebase
│   └── tool/                      launch, keystore, dan build rilis
│
├── deploy/                        Flask/ngrok/MySQL dan Windows autostart
├── e2e_playwright/                E2E browser untuk admin dashboard dan API
├── e2e_appium/                    E2E Android menggunakan Appium/WebdriverIO
├── Screenshots/Testing_Playwright/ Bukti screenshot dan ringkasan hasil pengujian
├── docs/                          PLAN.md dan RUNBOOK_MANUAL.md
├── Documents/                     Proposal, QA, RTM, testing, dan laporan
├── Screenshots/                   bukti visual aplikasi
├── start_demo.ps1                 launcher demo Flutter + Flask
├── run_all.bat                    pintasan backend/development
└── HowToRun.md                    panduan menjalankan proyek
```

File kredensial yang **sengaja tidak masuk Git**: `ML/api/.env`, service account Firebase,
`smart_farming/android/app/google-services.json`, `android/key.properties`, keystore, dan
`deploy/tunnel.config.json`.

---

# 👨‍💻 Pembagian Fokus Pengembangan

### Dina Kumala Sari

* Lead training Machine Learning
* Model evaluation
* Arsitektur aplikasi
* Home page
* QA Plan
* Requirement Traceability Matrix
* Git workflow

### M. Yahya Irvansyah

* Preprocessing
* Feature engineering
* Eksperimen model
* Halaman prediksi
* Navigasi
* Provider/Riverpod
* Unit testing Flutter

### Muhammad Pearl Ocshada

* Flask REST API
* Endpoint `/predict`
* Model loading
* API service Flutter
* Error handling
* API testing menggunakan Postman

### Sharren Elvaretta Pratamadya Fianto

* Exploratory Data Analysis
* Statistik deskriptif
* Visualisasi dataset
* Styling/UI
* Copy/label aplikasi
* Dokumentasi project
* Manual & black-box testing

### Anselmus Marcel Putra Andria

* Data Quality Report
* Missing value
* Duplikasi
* Outlier
* UI halaman Riwayat
* Eksekusi test case
* Bug tracking

Pembagian tanggung jawab teknis ini mengikuti rancangan organisasi tim dalam proposal.

---

# 📚 Mata Kuliah Terintegrasi

Project PBL ini mengintegrasikan tiga mata kuliah:

1. **Pemrograman Mobile**

   * Dosen: Habibie Ed Dien, S.Kom., M.T.

2. **Pembelajaran Mesin**

   * Dosen: Usman Nurhasan, S.Kom., M.T.

3. **Penjaminan Mutu Perangkat Lunak**

   * Dosen: M. Hasyim Ratsanjani, S.Kom., M.Kom.

Program Studi D4 Teknik Informatika
Jurusan Teknologi Informasi
Politeknik Negeri Malang
Semester 5 — Tahun Akademik 2026/2027.

---

# 🚀 Cara Menjalankan Project di Laptop Kalian

Panduan langkah demi langkah untuk anggota kelompok yang baru pertama kali menyalakan project ini
di laptop sendiri (Windows). Semua perintah di PowerShell; perintah `cmd.exe` diberi tanda. Kalau
ada yang gagal, langsung ke **§10 Troubleshooting** — gejalanya sudah dipetakan ke penyebabnya.

## 🗺️ Peta sistem (baca dulu 30 detik)

```text
HP / emulator
   │  http(s)://<host>:8000/api   (+ header Authorization: idToken Firebase)
   ▼
Flask API :8000 ──► MySQL :3306         database `smart_farming`
   └───────► ML/api/artifacts/*.joblib  model inferensi (proses yang sama)

ngrok (opsional) : 8000  ──►  https://<domain>.ngrok-free.dev/api   untuk user di luar LAN
```

| Komponen          | Folder                      | Port | Dijalankan oleh                      |
| ----------------- | --------------------------- | ---- | ------------------------------------ |
| Aplikasi Flutter  | `smart_farming/`            | —    | `flutter run` / APK di HP            |
| Flask API (CRUD + ML) | `ML/api/`                | 8000 | `python app.py`                      |
| MySQL             | `C:\laragon\bin\mysql\...`  | 3306 | Laragon, atau `start_tunnel.ps1`     |
| Tunnel publik     | `deploy/`                   | 4040 | `deploy\start_tunnel.ps1` (ngrok)    |

Flask adalah satu-satunya backend aplikasi; endpoint CRUD memakai Firebase Bearer token dan
men-scope data berdasarkan UID terverifikasi. MySQL perlu aktif untuk operasi data.

---

## 1. Prasyarat — versi yang teruji di laptop ini

| Alat          | Versi teruji             | Cek versi                | Catatan                                                        |
| ------------- | ------------------------ | ------------------------ | -------------------------------------------------------------- |
| Git           | 2.x                      | `git --version`          | —                                                              |
| MySQL         | 8.0.30 (Community)       | `mysqld --version`       | paling praktis lewat **Laragon**                               |
| Python        | 3.10+                    | `python --version`       | Flask backend; paket model dipin di `ML/api/requirements.txt` |
| Flutter       | 3.47.1 stable            | `flutter --version`      | Dart 3.13.1 (`pubspec.yaml` minta `sdk: ^3.13.1`)              |
| Android SDK   | lewat Android Studio     | `flutter doctor`         | build APK rilis butuh `cmdline-tools` + `build-tools`         |
| JDK           | 17 (teruji 21.0.12)      | `java -version`          | AGP 9.1.0 / Gradle 9.3.1 diunduh otomatis oleh wrapper         |
| ngrok         | 3.x + akun free          | `ngrok version`          | **hanya** kalau mau URL publik                                 |
| Node.js       | 24.11 (opsional)         | `node -v`                | hanya untuk tooling frontend tambahan                          |

```powershell
flutter doctor    # yang boleh merah cuma hal yang tidak dipakai project ini (iOS/Visual Studio/Chrome)
```

Instalasi paling ringkas di Windows: **Laragon** (MySQL) → **Android Studio** (SDK+JDK)
→ **Flutter SDK** → **Python 3.10+**.

---

## 2. Yang TIDAK ikut ter-clone (harus dibuat/diambil sendiri)

Sengaja tidak masuk git karena berisi kredensial. Tanpa `google-services.json` **dan** service
account JSON, tidak ada seorang pun bisa login — bukan sekadar fitur yang hilang.

| File yang hilang                                | Di mana ditaruh                                 | Dari mana                                                   | Efek kalau tidak ada                          |
| ----------------------------------------------- | ----------------------------------------------- | ----------------------------------------------------------- | --------------------------------------------- |
| `google-services.json`                          | `smart_farming/android/app/`                    | Firebase Console → project → Android app `com.lettgrow.app` | `flutter run`/build Android gagal             |
| service account JSON (admin SDK)                 | `ML/api/` (atau path lokal yang diatur di `.env`) | Console → Project settings → Service accounts → Generate     | endpoint terproteksi balas **503**             |
| `ML/api/.env`                                   | `ML/api/`                                      | salin dari `.env.example`                                    | Flask tidak punya konfigurasi Firebase/MySQL  |
| keystore + `android/key.properties`             | `%USERPROFILE%\.android` + `smart_farming/android/` | `tool\make_keystore.ps1` (lihat §9)                     | APK rilis ditolak build (kecuali `-AllowDebugSigning`) |
| `deploy/tunnel.config.json` (opsional)          | `deploy/`                                       | salin dari `tunnel.config.example.json`                      | hanya kalau autofinder salah tebak path       |

> Project Firebase kelompok: **`smart-farming-683ec`**. Minta akses anggota ke pemilik project —
> kredensial service account tidak dikirim lewat chat, unduh sendiri dari Console.

---

## 3. Clone repository

```powershell
git clone https://github.com/DinaKSari/Group_5_PBL.git
cd Group_5_PBL
```

Gunakan branch yang memuat stack aktif Flutter → Flask → MySQL. Jangan checkout branch lama yang
masih berisi integrasi PHP/Laravel sebagai petunjuk setup; branch tersebut hanya berguna sebagai
riwayat pengembangan atau perbandingan migrasi.

---

## 4. Nyalakan MySQL + buat database

Laragon: klik **Start All** (MySQL jalan tanpa service Windows). Lalu:

```powershell
mysql -u root -e "CREATE DATABASE IF NOT EXISTS smart_farming CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql -u root -e "SHOW DATABASES LIKE 'smart_farming';"
```

`root` tanpa password adalah setup laptop kuliah ini. Aman selama MySQL tidak `listen` di publik —
jangan dibalik jadi `0.0.0.0` dan jangan dipakai di mesin yang bisa diakses orang lain.

---

## 5. Flask backend (Firebase, CRUD MySQL, dan ML)

```powershell
py -m venv ML/api/.venv
.\ML\api\.venv\Scripts\Activate.ps1
python -m pip install -r ML/api/requirements.txt
Copy-Item ML/api/.env.example ML/api/.env
```

Isi `ML/api/.env` dengan host/port/database MySQL, `FIREBASE_PROJECT_ID`, serta path service
account Firebase Admin. Simpan service account lokal dan jangan commit. Flask membuat tabel
aplikasi yang belum ada dan menggunakan tabel `predictions`, `sensor_readings`, `app_users`, serta
`activity_logs` yang sudah tersedia. Data MySQL tidak dihapus atau di-reset.

Untuk mengaktifkan panel admin, jalankan `ML/api/.venv/Scripts/python.exe ML/api/setup_admin.py`
dari root proyek. Wizard meminta kata sandi secara tersembunyi, membuat password hash dan session
secret, lalu menyimpannya di `ML/api/.env`. Tidak ada password default. Buka
`http://127.0.0.1:8000/admin` setelah Flask berjalan. Di deployment HTTPS, atur
`SESSION_COOKIE_SECURE=true`.

Endpoint utama berada di prefix `/api` dan memerlukan Firebase Bearer token, kecuali health check:

| Endpoint | Fungsi |
|---|---|
| `POST /api/predict` | Inferensi ML lalu simpan prediksi, sensor, dan activity log |
| `GET /api/predictions` | Riwayat pribadi; tersedia juga GET/PUT/PATCH/DELETE per ID |
| `/api/sensor` | POST/GET daftar sensor; detail mendukung GET/PUT/PATCH/DELETE |
| `GET /api/sensor/latest` | Pembacaan sensor terbaru untuk user aktif |
| `/api/notifications` | Mailbox notifikasi per user; GET, POST, PATCH status dibaca |
| `POST /api/devices` | Registrasi token FCM perangkat (upsert per fingerprint) |
| `GET /api/health` | Status backend, ketersediaan model, dan project Firebase yang dipakai |

Backend juga menjalankan scheduler reminder panen (APScheduler): setiap hari pada jam
`REMINDER_HOUR` (default 07:00) serta catch-up saat server menyala, ia menulis notifikasi
"Saatnya Panen" / "Menuju Panen H-7" ke mailbox user lalu mengirim push FCM ke perangkat
terdaftar. Detail: `ML/README.md`.

Panel admin di `/admin` menampilkan ringkasan, prediksi, data sensor, pengguna Firebase, dan log
aktivitas. Admin dapat mengedit/menghapus prediksi dan pembacaan sensor; perubahan prediksi akan
dihitung ulang dengan ML. Daftar akun Firebase dan log aktivitas bersifat hanya-baca.

Tes backend:

```powershell
& .\ML\api\.venv\Scripts\python.exe -m unittest .\ML\api\test_app.py -v
```

Model ML tetap memakai versi dependency yang dipin karena artefak `.joblib` harus cocok dengan
versi numpy/scikit-learn/xgboost.

---

## 6. Aplikasi Flutter

```powershell
cd smart_farming
flutter pub get
flutter analyze
flutter test
```

Untuk emulator/perangkat USB, jalankan dari root repository:

```powershell
powershell -ExecutionPolicy Bypass -File .\smart_farming\tool\run_android.ps1 -StartBackend
```

Skrip menyalakan Flask bila perlu, menyiapkan ADB reverse, lalu menjalankan Flutter. Tanpa USB,
gunakan URL `http://IP-LAPTOP:8000/api` untuk perangkat fisik atau `http://10.0.2.2:8000/api`
untuk emulator Android.

---

## 7. Tunnel ngrok (opsional)

```powershell
.\deploy\start_tunnel.ps1
```

Opsi `-NoNgrok`, `-Status`, `-Stop`, dan `-Stop -MySql` tersedia. URL publik disimpan di
`deploy/last-url.txt`; atur Remote Config `api_base_url` bila APK perlu mengakses server dari luar
jaringan lokal. Pastikan Firebase, MySQL, dan Flask sudah siap sebelum membuka tunnel.

---

## 9. Build APK rilis (untuk dibagikan ke HP)

```powershell
cd smart_farming
powershell -ExecutionPolicy Bypass -File tool\make_keystore.ps1     # SEKALI seumur hidup
powershell -ExecutionPolicy Bypass -File tool\build_release.ps1     # tiap rilis
```

- `make_keystore.ps1` menanyakan passphrase dua kali lewat prompt tersembunyi (tidak pernah tercetak,
  tidak pernah lewat chat) dan menulis `android/key.properties`. **Salin file `.keystore` ke luar
  laptop** — tanpanya APK baru tidak bisa dipasang menimpa versi lama.
- `build_release.ps1` membaca `version:` dari `pubspec.yaml` → `--dart-define=APP_VERSION=...`,
  menolak build tanpa `key.properties`, lalu memverifikasi tanda tangan dengan
  `apksigner verify --print-certs`. Bendera: `-ApiBaseUrl <url>` (menembak base URL ke build),
  `-Clean`, `-AllowDebugSigning` (untuk coba-coba, jangan dipakai rilis).
- Artefak: `build/app/outputs/flutter-apk/app-release.apk` (±55 MB; APK, bukan AAB, karena AAB tidak
  bisa di-sideload).

Pasang ke HP:

```powershell
adb devices
adb uninstall com.lettgrow.app        # WAJIB kalau HP pernah menerima APK debug/package lama
adb install build\app\outputs\flutter-apk\app-release.apk
```

Tanpa `adb uninstall` dulu, install gagal dengan `INSTALL_FAILED_UPDATE_INCOMPATIBLE` (tanda tangan
debug ≠ rilis), dan package `com.kelompok5.smart_farming` lama dianggap aplikasi yang berbeda.
Manifest rilis hanya HTTPS — `usesCleartextTraffic` hanya ada di `android/app/src/debug/`.

---

## 10. Troubleshooting

| Gejala                                                                    | Penyebab paling mungkin                                                       | Solusi                                                                 |
| ------------------------------------------------------------------------- | ------------------------------------------------------------------------------ | ---------------------------------------------------------------------- |
| API terproteksi balas **503** autentikasi belum dikonfigurasi | `FIREBASE_CREDENTIALS` kosong/file service account tidak ada | atur `ML/api/.env` dan path JSON Firebase |
| Prediksi balas **503** | Flask tidak dapat mengakses MySQL atau artefak model | pastikan MySQL hidup, konfigurasi `.env` benar, dan pasang `ML/api/requirements.txt` |
| `python app.py` langsung mati saat startup | versi numpy/xgboost tidak cocok dengan artefak `.joblib` | pasang ulang `ML/api/requirements.txt`; jangan upgrade sebagian |
| `Failed to load ... google-services.json` saat `flutter run`             | file belum diunduh dari Console                                                | §2; pastikan package id `com.lettgrow.app`                             |
| Database `smart_farming` tidak ditemukan | database belum dibuat / MySQL Laragon belum Start All | ikuti §4 |
| HP tidak bisa mengakses `http://<ip-laptop>:8000`                         | beda jaringan / Windows Firewall / client isolation Wi-Fi kampus               | pakai `tool\run_android.ps1` (adb reverse) — jalur USB tidak lewat Wi-Fi |
| `Address already in use` | port 8000 dipakai proses lain | cek ` .\deploy\start_tunnel.ps1 -Status`; tutup server lain sebelum start |
| `start_tunnel.ps1` berhenti: API tidak balas 401 JSON | port 8000 bukan Flask API yang sehat | jalankan `python ML/api/app.py` dan periksa log backend |
| `start_tunnel.ps1 -Stop` gagal `could not be terminated`                  | layanan jalan sebagai SYSTEM (task autostart) di Session 0                     | PowerShell *Run as administrator* → `Disable-ScheduledTask -TaskName 'LettuGrow Tunnel'` lalu `-Stop` |
| Login di app gagal terus padahal akun sudah daftar                        | `google-services.json` milik project Firebase lain                             | keduanya harus project `smart-farming-683ec`                            |
| Muncul halaman interstitial "You are about to visit..." di browser        | header `ngrok-skip-browser-warning` tidak dikirim (normal untuk app)           | buka lewat aplikasi/`curl -H "ngrok-skip-browser-warning: x"`, bukan address bar |
| Respons backend error | periksa error log lokal Flask; jangan aktifkan debug di server publik | pastikan `app.run(..., debug=False)` tetap nonaktif |
| Rilis tidak bisa dipasang di HP yang sudah ada APK debug                  | tanda tangan beda                                                              | `adb uninstall com.lettgrow.app`                                        |

---

## 11. Checklist verifikasi (semua harus hijau sebelum demo)

| Perintah | Harapan |
|---|---|
| `& .\ML\api\.venv\Scripts\python.exe -m unittest .\ML\api\test_app.py -v` | Semua 16 tes Flask lulus |
| `cd smart_farming && flutter test` | Semua tes Flutter lulus |
| `curl.exe http://127.0.0.1:8000/api/health` | JSON Flask dengan `database: "ok"` dan model tersedia |
| `curl.exe http://127.0.0.1:8000/api/sensor/latest` | **401 + JSON** tanpa Firebase token |
| Buka `http://127.0.0.1:8000/admin` | Login admin berhasil dan dashboard terbuka |
| App: login → catat parameter → prediksi → riwayat | Prediksi nyata tersimpan dan dibaca menurut akun pengguna |

---

## 12. Ringkasan untuk yang sudah pernah setup

```powershell
# jalankan backend Flask + aplikasi Android
.\run_all.bat flutter          # atau: apk | none

# pasang adb reverse, lalu jalankan Flutter ke HP via USB
powershell -ExecutionPolicy Bypass -File smart_farming\tool\run_android.ps1 -StartBackend

# server lokal/tunnel (MySQL → Flask → ngrok)
.\deploy\start_tunnel.ps1
.\deploy\start_tunnel.ps1 -Status
```

Dokumen pendamping: `docs/RUNBOOK_MANUAL.md` (langkah yang hanya bisa dilakukan manusia: Firebase
Console, rotasi rahasia, tes di perangkat), `docs/PLAN.md` (keputusan teknis), `deploy/README.md`
(detail skrip tunnel & kuota ngrok), `smart_farming/README.md` (arsitektur clean architecture app).


---

# 📌 Status Project

| Komponen               | Status                                                    |
| ---------------------- | --------------------------------------------------------- |
| Ide & Scope Project    | 🟢 Selesai                                                |
| Pembagian Tim          | 🟢 Selesai                                                |
| Proposal               | 🟢 Selesai                                                |
| Dataset                | 🟢 Tersedia (`ML/data/lettuce_dataset_training.csv`)      |
| EDA                    | 🟢 Selesai (`ML/model_ml_pbl_group5.ipynb`)               |
| Preprocessing          | 🟢 Selesai                                                |
| Machine Learning Model | 🟢 Selesai (Regresi + Klasifikasi, evaluasi jujur) |
| Flask REST API         | 🟢 Auth Firebase + CRUD MySQL + inferensi ML pada port 8000 · 16 tes backend lulus |
| Flutter Application    | 🟢 Register/Login Firebase Auth, monitoring & riwayat dari backend, entri parameter manual |
| Admin / CRUD           | 🟢 Dashboard Flask `/admin`, login aman, edit/hapus prediksi dan data sensor |
| Database               | 🟢 MySQL 8 (`predictions`, `sensor_readings`, `app_users`, `activity_logs`) |
| Integration            | 🟢 End-to-end Flutter → Flask → MySQL + ML |
| Release / Deployment   | 🟢 `deploy\start_tunnel.ps1` (MySQL→Flask→ngrok) + autostart SYSTEM |
| Testing                | 🟢 16 tes Flask backend + test suite Flutter |
| Documentation          | 🟢 README (panduan jalan §Cara Menjalankan) + `docs/PLAN.md` + `docs/RUNBOOK_MANUAL.md` + RTM |

---

# 🚀 Target Akhir

Target akhir project adalah menghasilkan prototype aplikasi Android yang mampu melakukan **prediksi waktu panen tanaman selada secara end-to-end**, mulai dari input parameter oleh pengguna, pemrosesan melalui REST API, prediksi menggunakan model Machine Learning, hingga menampilkan hasil dan menyimpan riwayat prediksi.

Keberhasilan project ditargetkan mencakup aplikasi Flutter yang berjalan, minimal satu fitur Machine Learning yang menghasilkan prediksi nyata, model dengan evaluasi Akurasi, Precision (macro), Recall (macro), F1 (macro), ROC-AUC(OvR), Waktu tuning / prediksi , endpoint API yang dapat diuji, alur Flutter → Flask → ML → Flask → Flutter yang berjalan, serta dokumentasi testing dan requirement traceability.

---

## 👥 Kelompok 5

**Program Studi D4 Teknik Informatika**
**Jurusan Teknologi Informasi**
**Politeknik Negeri Malang**
**2026**

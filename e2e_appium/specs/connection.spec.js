describe('Appium Connection Test - Smart Farming', () => {

  it('TC-CONN-001 Appium dapat membuka dan membaca Dashboard', async () => {

    // Pastikan aplikasi berada di foreground
    await browser.activateApp('com.lettgrow.app');

    // Tunggu aplikasi siap
    await browser.pause(3000);

    // Periksa package aplikasi
    const packageName = await browser.getCurrentPackage();

    expect(packageName).toBe('com.lettgrow.app');

    // Ambil UI hierarchy satu kali
    const xml = await browser.getPageSource();

    // Periksa teks Dashboard
    const dashboardFound =
      xml.includes('PARAMETER KRITIS') ||
      xml.includes('Mulai Prediksi Baru') ||
      xml.includes('Catat Parameter Kebun');

    expect(dashboardFound).toBe(true);

    // Simpan screenshot
    await browser.saveScreenshot('./screenshots/connection-dashboard.png');

    console.log('Package:', packageName);
    console.log('Dashboard berhasil dibaca oleh Appium');
  });

});

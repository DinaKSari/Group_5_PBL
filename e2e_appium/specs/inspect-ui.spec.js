
describe('Inspect UI Smart Farming', () => {
  it('Memeriksa elemen navigasi bawah', async () => {
    await browser.activateApp('com.lettgrow.app');
    await browser.pause(2000);

    const xml = await browser.getPageSource();

    const matches = xml.match(
      /<[^>]*(?:text|content-desc)="[^"]*(?:Prediksi|Beranda|Riwayat|Profil)[^"]*"[^>]*>/gi
    ) || [];

    console.log('\n===== ELEMEN NAVIGASI =====');

    matches.forEach((item) => console.log(item));

    expect(matches.length).toBeGreaterThan(0);

    await browser.saveScreenshot(
      './screenshots/inspect-navigation.png'
    );
  });
});

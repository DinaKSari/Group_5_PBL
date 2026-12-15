describe('Appium E2E - Dashboard Smart Farming', () => {
    it('TC-DASH-001 Dashboard menampilkan komponen utama', async () => {
        await browser.activateApp('com.lettgrow.app');
        await browser.pause(2000);

        const xml = await browser.getPageSource();

        // Memastikan komponen utama Dashboard tersedia
        const dashboardElements = [
            'PARAMETER KRITIS',
            'Mulai Prediksi Baru',
            'Catat Parameter Kebun'
        ];

        for (const element of dashboardElements) {
            expect(xml).toContain(element);
            console.log(`PASS: ${element} ditemukan`);
        }

        await browser.saveScreenshot('./screenshots/dashboard.png');

        console.log('TC-DASH-001 PASS: Komponen utama Dashboard berhasil ditampilkan');
    });
});

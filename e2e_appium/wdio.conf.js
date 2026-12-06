require('dotenv').config();
const path = require('path');
const fs = require('fs');

const SCREENSHOT_DIR = path.join(__dirname, 'screenshots');
const RESULTS_DIR = path.join(__dirname, 'test-results');
[SCREENSHOT_DIR, RESULTS_DIR].forEach((d) => fs.mkdirSync(d, { recursive: true }));

exports.config = {
  runner: 'local',
  specs: ['./specs/**/*.js'],
  maxInstances: 1,
  capabilities: [{
    platformName: 'Android',
    'appium:automationName': 'UiAutomator2',
    'appium:deviceName': process.env.DEVICE_NAME || 'Infinix X6871',
    'appium:udid': process.env.DEVICE_UDID || '1206925443001645',
    'appium:appPackage': 'com.lettgrow.app',
    'appium:appActivity': 'com.lettgrow.app.MainActivity',
    'appium:autoGrantPermissions': true,
    // Gunakan aplikasi yang sudah terpasang; jangan uninstall / hapus data.
    'appium:noReset': true,
    'appium:fullReset': false,
    'appium:newCommandTimeout': 120,
  }],

  // Appium server
  hostname: '127.0.0.1',
  port: 4723,
  path: '/wd/hub',
  logLevel: 'warn',
  bail: 0,
  waitforTimeout: 8000,
  connectionRetryTimeout: 30000,
  connectionRetryCount: 1,
  services: [],

  framework: 'mocha',
  reporters: [
    'spec',
    ['json', { outputDir: RESULTS_DIR }],
    ['junit', { outputDir: RESULTS_DIR, outputFileFormat: function (opts) { return `results-${opts.capabilities.id || 'android'}.xml`; } }],
  ],
  reporterOptions: {
    json: { outputDir: RESULTS_DIR },
  },
  mochaOpts: { ui: 'bdd', timeout: 45000 },

  /**
   * Bukti otomatis:
   * - screenshot saat test GAGAL
   * - log teks layar + UI hierarchy saat test GAGAL
   * Semua ditulis ke folder test-results/ (terstruktur).
   */
  afterTest: async function (test, context, { error, passed }) {
    if (passed) return;
    const safe = (test.title || 'unknown')
      .replace(/[^a-z0-9]+/gi, '_')
      .replace(/^_+|_+$/g, '')
      .slice(0, 60);
    const stamp = new Date().toISOString().replace(/[:.]/g, '-');
    const base = path.join(RESULTS_DIR, `FAIL_${safe}_${stamp}`);

    try {
      fs.writeFileSync(`${base}.error.txt`, error ? `${error.message}\n${error.stack || ''}` : 'unknown error');
    } catch (_) {}
    try {
      await browser.saveScreenshot(`${base}.png`);
    } catch (e) {
      fs.writeFileSync(`${base}.screenshot-error.txt`, String(e));
    }
    try {
      fs.writeFileSync(`${base}.ui-hierarchy.xml`, await browser.getPageSource(), 'utf8');
    } catch (e) {
      fs.writeFileSync(`${base}.hierarchy-error.txt`, String(e));
    }
  },
};

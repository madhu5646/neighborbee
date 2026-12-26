// Applies NeighborBee's native settings after `npx cap add android|ios`.
// Safe to run more than once. Usage: node scripts/native-setup.mjs android|ios
import fs from "node:fs";

const platform = process.argv[2];
const read = (p) => fs.readFileSync(p, "utf8");
const write = (p, s) => fs.writeFileSync(p, s);
function once(s, marker, insertAfter, text, file) {
  if (s.includes(marker)) return s;
  if (!s.includes(insertAfter)) throw new Error(`${file}: anchor not found: ${insertAfter}`);
  return s.replace(insertAfter, insertAfter + text);
}

if (platform === "android") {
  // ---- manifest: permissions, UPI app visibility, no cloud backup of app data
  const mf = "android/app/src/main/AndroidManifest.xml";
  let m = read(mf);
  m = m.replace('android:allowBackup="true"', 'android:allowBackup="false"');
  m = once(m, "ACCESS_FINE_LOCATION", '<uses-permission android:name="android.permission.INTERNET" />', `
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.CAMERA" />
    <uses-feature android:name="android.hardware.camera" android:required="false" />
    <uses-feature android:name="android.hardware.location.gps" android:required="false" />

    <!-- UPI apps (GPay, PhonePe, Paytm, BHIM...) must be visible so payments can open them -->
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="upi" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="tel" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
    </queries>`, mf);
  write(mf, m);

  // ---- build.gradle: version from CI, release signing from environment
  const bg = "android/app/build.gradle";
  let g = read(bg);
  g = g.replace(/versionCode \d+/, 'versionCode((System.getenv("NB_VERSION_CODE") ?: "1") as Integer)')
       .replace(/versionName "[^"]*"/, 'versionName(System.getenv("NB_VERSION_NAME") ?: "1.0.0")');
  g = once(g, "signingConfigs", "    buildTypes {", "", bg); // checked below
  if (!g.includes("signingConfigs {")) {
    g = g.replace("    buildTypes {", `    signingConfigs {
        release {
            def ks = System.getenv("NB_KEYSTORE_FILE")
            if (ks) {
                storeFile file(ks)
                storePassword System.getenv("NB_KEYSTORE_PASSWORD")
                keyAlias System.getenv("NB_KEY_ALIAS")
                keyPassword System.getenv("NB_KEY_PASSWORD")
            }
        }
    }
    buildTypes {`);
    g = g.replace(/release \{\n(\s+)minifyEnabled true/, (all, sp) =>
      `release {\n${sp}if (System.getenv("NB_KEYSTORE_FILE")) signingConfig signingConfigs.release\n${sp}minifyEnabled true`);
  }
  write(bg, g);

  // ---- app name + colours
  const sx = "android/app/src/main/res/values/strings.xml";
  write(sx, read(sx).replace(/<string name="app_name">[^<]*<\/string>/, '<string name="app_name">NeighborBee</string>')
                    .replace(/<string name="title_activity_main">[^<]*<\/string>/, '<string name="title_activity_main">NeighborBee</string>'));
  console.log("android: native settings applied");
}

if (platform === "ios") {
  const pl = "ios/App/App/Info.plist";
  let p = read(pl);
  const add = (key, xml) => { if (!p.includes(`<key>${key}</key>`)) p = p.replace(/<\/dict>\s*<\/plist>\s*$/, `\t<key>${key}</key>\n\t${xml}\n</dict>\n</plist>\n`); };
  add("NSLocationWhenInUseUsageDescription", "<string>NeighborBee uses your location to show tasks near you and, while you travel to a booked task, to show the poster that you're on the way.</string>");
  add("NSCameraUsageDescription", "<string>NeighborBee uses the camera so you can add photos to tasks, problem reports and identity verification.</string>");
  add("NSPhotoLibraryUsageDescription", "<string>NeighborBee lets you choose photos for tasks, problem reports and identity verification.</string>");
  add("LSApplicationQueriesSchemes", "<array>\n\t\t<string>upi</string>\n\t\t<string>phonepe</string>\n\t\t<string>paytmmp</string>\n\t\t<string>tez</string>\n\t\t<string>gpay</string>\n\t\t<string>bhim</string>\n\t\t<string>credpay</string>\n\t</array>");
  add("ITSAppUsesNonExemptEncryption", "<false/>");
  p = p.replace(/(<key>CFBundleDisplayName<\/key>\s*<string>)[^<]*(<\/string>)/, "$1NeighborBee$2");
  write(pl, p);
  console.log("ios: native settings applied");
}

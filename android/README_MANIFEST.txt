The original upload did not contain the android/ folder.
Copy android/app/src/main/AndroidManifest.xml over the one in your own Flutter project
(it adds the scheduled-notification receiver and the https query used for WhatsApp sharing).

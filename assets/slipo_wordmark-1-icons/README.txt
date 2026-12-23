App icons made with the free App Icon Generator by Techpass Master
https://techpassmaster.com/app-icon-generator/

ANDROID  copy everything inside android/res/ into app/src/main/res/ (replace the old ic_launcher files).
         mipmap-anydpi-v26 + ic_launcher_foreground give you a proper adaptive icon on Android 8 and newer.
         playstore-icon-512.png is the icon you upload in the Google Play Console.
IOS      drag ios/AppIcon.appiconset into Assets.xcassets in Xcode (replace the existing AppIcon).
WEB      upload the web/ files to your site root and add this to <head>:

<link rel="icon" href="/favicon.ico" sizes="any">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32x32.png">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="manifest" href="/site.webmanifest">

Need an app built? https://techpassmaster.com/android-app-development/

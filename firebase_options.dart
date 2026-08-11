import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyD9sk-8Mc6iF_LbONd6oFyvmvqfMzAVNeU',
    appId: '1:87752125854:web:ce9015ffb83fcce6e73a8f',
    messagingSenderId: '87752125854',
    projectId: 'corn-disease-app',
    authDomain: 'corn-disease-app.firebaseapp.com',
    storageBucket: 'corn-disease-app.firebasestorage.app',
    measurementId: 'G-SWR0H5VYN3',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAVrYiGmD9AFSYdeB-uJFYiBVaop7TvMIk',
    appId: '1:87752125854:android:a543576a45ae9dd7e73a8f',
    messagingSenderId: '87752125854',
    projectId: 'corn-disease-app',
    storageBucket: 'corn-disease-app.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBr0GxfmrI4gh0Uv3KP7Qf4tzp1w2CBigA',
    appId: '1:87752125854:ios:cb7c8fd62c301493e73a8f',
    messagingSenderId: '87752125854',
    projectId: 'corn-disease-app',
    storageBucket: 'corn-disease-app.firebasestorage.app',
    iosBundleId: 'com.example.prototype',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyBr0GxfmrI4gh0Uv3KP7Qf4tzp1w2CBigA',
    appId: '1:87752125854:ios:cb7c8fd62c301493e73a8f',
    messagingSenderId: '87752125854',
    projectId: 'corn-disease-app',
    storageBucket: 'corn-disease-app.firebasestorage.app',
    iosBundleId: 'com.example.prototype',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyD9sk-8Mc6iF_LbONd6oFyvmvqfMzAVNeU',
    appId: '1:87752125854:web:58df12184ce0f1d3e73a8f',
    messagingSenderId: '87752125854',
    projectId: 'corn-disease-app',
    authDomain: 'corn-disease-app.firebaseapp.com',
    storageBucket: 'corn-disease-app.firebasestorage.app',
    measurementId: 'G-9147VLFG9T',
  );
}

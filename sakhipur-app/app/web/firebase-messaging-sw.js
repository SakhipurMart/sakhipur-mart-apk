// Web push (only used when the web build is made with --dart-define=WEB_VAPID_KEY=...).
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.12.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyCkhiafwD_yIKQY4pcEv43Pv58vhVGx8CY', // replace with the Web app apiKey if different
  authDomain: 'sakhipur-mart.firebaseapp.com',
  projectId: 'sakhipur-mart',
  storageBucket: 'sakhipur-mart.firebasestorage.app',
  messagingSenderId: '217306973161',
  appId: '1:217306973161:web:c1867fe42d3bfca9ce8178',
});

const messaging = firebase.messaging();
messaging.onBackgroundMessage((payload) => {
  const n = payload.notification || {};
  self.registration.showNotification(n.title || 'Sakhipur Mart', {
    body: n.body || '',
    icon: '/icons/Icon-192.png',
    image: n.image,
  });
});

const admin = require('firebase-admin');

// Inisialisasi Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

async function enableEmailLessLogin() {
  try {
    // Buat user pengguna demo dengan email sudah diverifikasi
    const userRecord = await admin.auth().createUser({
      email: 'pengguna@demo.com',
      emailVerified: true, // IMPORTANT: Email sudah diverifikasi
      password: 'Demo1234',
      displayName: 'Pengguna Demo',
      photoURL: 'https://via.placeholder.com/150',
    });

    console.log('✅ Demo user created successfully!');
    console.log('Email:', userRecord.email);
    console.log('Email verified:', userRecord.emailVerified);
    console.log('Password: Demo1234');
    console.log('UID:', userRecord.uid);

    // Set custom claims
    await admin.auth().setCustomUserClaims(userRecord.uid, {
      role: 'user',
      demo: true
    });

    console.log('✅ Custom claims set successfully');

    // Buat juga akun penyelenggara demo
    const organizerRecord = await admin.auth().createUser({
      email: 'penyelenggara@demo.com',
      emailVerified: true, // IMPORTANT: Email sudah diverifikasi
      password: 'Demo1234',
      displayName: 'Penyelenggara Demo',
      photoURL: 'https://via.placeholder.com/150',
    });

    console.log('\n✅ Demo organizer created successfully!');
    console.log('Email:', organizerRecord.email);
    console.log('Email verified:', organizerRecord.emailVerified);
    console.log('Password: Demo1234');
    console.log('UID:', organizerRecord.uid);

    // Set custom claims untuk penyelenggara
    await admin.auth().setCustomUserClaims(organizerRecord.uid, {
      role: 'organizer',
      demo: true
    });

    console.log('✅ Custom claims set successfully');

    console.log('\n🎉 All demo accounts are ready!');
    console.log('You can now login with:');
    console.log('- User: pengguna@demo.com / Demo1234');
    console.log('- Organizer: penyelenggara@demo.com / Demo1234');

  } catch (error) {
    console.error('Error:', error);

    // Jika user sudah ada, tampilkan info
    if (error.code === 'auth/email-already-exists') {
      console.log('\nDemo accounts already exist. Checking status...');

      // Cek status pengguna
      try {
        const user = await admin.auth().getUserByEmail('pengguna@demo.com');
        console.log(' pengguna@demo.com:', user.emailVerified ? '✅ Verified' : '❌ Not verified');

        const organizer = await admin.auth().getUserByEmail('penyelenggara@demo.com');
        console.log(' penyelenggara@demo.com:', organizer.emailVerified ? '✅ Verified' : '❌ Not verified');

        console.log('\n🎉 Demo accounts are ready to use!');

      } catch (checkError) {
        console.error('Error checking users:', checkError);
      }
    }
  }
}

enableEmailLessLogin();
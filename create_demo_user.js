const admin = require('firebase-admin');

// Inisialisasi Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

async function createDemoUser() {
  try {
    // Buat akun pengguna demo
    const userRecord = await admin.auth().createUser({
      email: 'pengguna@demo.com',
      emailVerified: true, // Email sudah diverifikasi
      password: 'Demo1234',
      displayName: 'Pengguna Demo',
      photoURL: 'https://via.placeholder.com/150',
    });

    console.log('Successfully created user:', userRecord.uid);
    console.log('Email:', userRecord.email);
    console.log('Email verified:', userRecord.emailVerified);

    // Set custom claim untuk role pengguna
    await admin.auth().setCustomUserClaims(userRecord.uid, {
      role: 'user',
      demo: true
    });

    console.log('Custom claims set successfully');

  } catch (error) {
    console.error('Error creating user:', error);

    // Jika user sudah ada, coba update
    if (error.code === 'auth/email-already-exists') {
      try {
        // Ambil user yang ada
        const existingUser = await admin.auth().getUserByEmail('pengguna@demo.com');

        // Update email menjadi verified
        await admin.auth().updateUser(existingUser.uid, {
          emailVerified: true,
          password: 'Demo1234'
        });

        // Set custom claims
        await admin.auth().setCustomUserClaims(existingUser.uid, {
          role: 'user',
          demo: true
        });

        console.log('User already exists. Updated successfully:');
        console.log('UID:', existingUser.uid);
        console.log('Email verified:', existingUser.emailVerified);

      } catch (updateError) {
        console.error('Error updating user:', updateError);
      }
    }
  }
}

createDemoUser();
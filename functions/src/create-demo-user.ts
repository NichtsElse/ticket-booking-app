import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';

admin.initializeApp();

interface CreateDemoUserRequest {
  email?: string;
  password?: string;
  role?: 'user' | 'organizer';
}

/**
 * Membuat akun demo di Firebase Authentication
 * Endpoint: /create-demo-user
 */
export const createDemoUser = functions.https.onCall(
  async (data: CreateDemoUserRequest, context) => {
    // Hanya bisa diakses oleh admin atau di development
    if (!context.auth || (context.auth.token.role !== 'admin' && !process.env.FUNCTIONS_EMULATOR)) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'User is not authorized to create demo accounts.'
      );
    }

    const email = data.email || 'pengguna@demo.com';
    const password = data.password || 'Demo1234';
    const role = data.role || 'user';

    try {
      // Cek apakah user sudah ada
      let userRecord;
      try {
        userRecord = await admin.auth().getUserByEmail(email);
      } catch (error: any) {
        if (error.code === 'auth/user-not-found') {
          // Buat user baru
          userRecord = await admin.auth().createUser({
            email: email,
            emailVerified: true, // Email sudah diverifikasi
            password: password,
            displayName: role === 'organizer' ? 'Penyelenggara Demo' : 'Pengguna Demo',
            photoURL: 'https://via.placeholder.com/150',
          });
        } else {
          throw error;
        }
      }

      // Update email verified jika belum
      if (!userRecord.emailVerified) {
        await admin.auth().updateUser(userRecord.uid, {
          emailVerified: true,
          password: password
        });
      }

      // Set custom claims
      const customClaims = {
        role: role,
        demo: true,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      };

      await admin.auth().setCustomUserClaims(userRecord.uid, customClaims);

      return {
        success: true,
        uid: userRecord.uid,
        email: userRecord.email,
        emailVerified: userRecord.emailVerified,
        role: role,
        message: 'Demo user created/updated successfully'
      };

    } catch (error: any) {
      console.error('Error creating demo user:', error);
      throw new functions.https.HttpsError('internal', error.message);
    }
  }
);
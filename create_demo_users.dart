import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> createDemoUsers() async {
  // Inisialisasi Firebase (pastikan sudah diinisialisasi di main.dart)

  // Buat akun pengguna demo
  try {
    final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: 'pengguna@demo.com',
      password: 'password123',
    );

    // Simpan data pengguna ke Firestore
    await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
      'name': 'Pengguna Demo',
      'email': 'pengguna@demo.com',
      'phone': '081234567890',
      'createdAt': FieldValue.serverTimestamp(),
      'photoUrl': '',
    });

    print('User pengguna@demo.com created successfully!');
  } catch (e) {
    print('Error creating pengguna@demo.com: $e');
  }

  // Buat akun penyelenggara demo
  try {
    final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: 'penyelenggara@demo.com',
      password: 'password123',
    );

    // Simpan data penyelenggara ke Firestore
    await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
      'name': 'Penyelenggara Demo',
      'email': 'penyelenggara@demo.com',
      'phone': '081234567891',
      'createdAt': FieldValue.serverTimestamp(),
      'photoUrl': '',
    });

    print('User penyelenggara@demo.com created successfully!');
  } catch (e) {
    print('Error creating penyelenggara@demo.com: $e');
  }
}

void main() async {
  // Pastikan Firebase sudah diinisialisasi sebelum menjalankan ini

  // Untuk menjalankan, panggil createDemoUsers() dari tempat yang sudah diinisialisasi Firebase

  print('Run this function after Firebase initialization');
  print('Example usage:');
  print('// Di dalam main() setelah Firebase.initializeApp()');
  print('await createDemoUsers();');
}
/**
 * Cloud Functions — Aplikasi Pemesanan Tiket
 *
 * Fungsi-fungsi yang tersedia:
 *  - createMidtransTransaction : HTTPS Callable — membuat Snap token Midtrans
 *
 * Catatan: Outbound network calls (ke Midtrans API) memerlukan Firebase Blaze Plan.
 * Gunakan Midtrans Sandbox untuk pengujian.
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * KONFIGURASI MIDTRANS SERVER KEY
 * ─────────────────────────────────────────────────────────────────────────────
 * JANGAN pernah hardcode server key di kode sumber ini.
 *
 * Cara mengatur server key sebelum deploy:
 *
 *   firebase functions:config:set midtrans.server_key="SB-Mid-server-XXXXXXXX"
 *   firebase deploy --only functions
 *
 * Untuk emulator lokal, buat file .runtimeconfig.json di folder functions/:
 *   firebase functions:config:get > .runtimeconfig.json
 *
 * Atau gunakan environment variable MIDTRANS_SERVER_KEY (lihat .env.example).
 * ─────────────────────────────────────────────────────────────────────────────
 */

'use strict';

require('dotenv').config();

const functions = require('firebase-functions');
const admin = require('firebase-admin');
const axios = require('axios');

admin.initializeApp();

const db = admin.firestore();

// ---------------------------------------------------------------------------
// createMidtransTransaction
// ---------------------------------------------------------------------------

/**
 * Membuat transaksi Midtrans Snap dan mengembalikan snap_token.
 *
 * Parameter yang diterima dari klien:
 *   - bookingId    : string  — ID dokumen booking di Firestore
 *   - amount       : number  — Total pembayaran dalam Rupiah (integer)
 *   - customerName : string  — Nama lengkap pemesan
 *   - customerEmail: string  — Email pemesan
 *   - customerPhone: string  — Nomor telepon pemesan (format 08xxxxxxxxxx)
 *
 * Mengembalikan:
 *   - snap_token   : string  — Token untuk membuka Midtrans Snap UI
 *   - redirect_url : string  — URL redirect Midtrans Snap (WebView)
 *
 * Requirements: 6.1, 6.2, 6.7
 */
exports.createMidtransTransaction = functions.https.onCall(
  async (data, context) => {
    // ── Autentikasi ──────────────────────────────────────────────────────
    if (!context.auth) {
      throw new functions.https.HttpsError(
        'unauthenticated',
        'Anda harus masuk untuk melanjutkan pembayaran.',
      );
    }

    // ── Validasi parameter ───────────────────────────────────────────────
    const { bookingId, amount, customerName, customerEmail, customerPhone } =
      data;

    if (!bookingId || typeof bookingId !== 'string') {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'Parameter bookingId tidak valid.',
      );
    }
    if (!amount || typeof amount !== 'number' || amount <= 0) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'Parameter amount tidak valid.',
      );
    }
    if (!customerName || !customerEmail) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        'Data pelanggan tidak lengkap.',
      );
    }

    // ── Verifikasi booking milik pengguna yang sedang login ──────────────
    const bookingRef = db.collection('bookings').doc(bookingId);
    const bookingSnap = await bookingRef.get();

    if (!bookingSnap.exists) {
      throw new functions.https.HttpsError(
        'not-found',
        'Pemesanan tidak ditemukan.',
      );
    }

    const booking = bookingSnap.data();
    if (booking.userId !== context.auth.uid) {
      throw new functions.https.HttpsError(
        'permission-denied',
        'Anda tidak memiliki akses ke pemesanan ini.',
      );
    }

    if (booking.status !== 'menunggu_pembayaran') {
      throw new functions.https.HttpsError(
        'failed-precondition',
        'Status pemesanan tidak valid untuk pembayaran.',
      );
    }

    // ── Hitung total dari dokumen booking di Firestore (anti-tampering) ──
    const verifiedAmount = Math.round(Number(booking.totalAmount));

    // ── Buat order ID unik ───────────────────────────────────────────────
    const orderId = `ORDER-${bookingId}-${Date.now()}`;

    // ── Ambil Midtrans server key dari konfigurasi ───────────────────────
    // Konfigurasi: firebase functions:config:set midtrans.server_key="SB-Mid-server-xxxx"
    // Atau gunakan environment variable MIDTRANS_SERVER_KEY
    let serverKey;
    try {
      serverKey =
        functions.config().midtrans?.server_key ||
        process.env.MIDTRANS_SERVER_KEY;
    } catch (_) {
      serverKey = process.env.MIDTRANS_SERVER_KEY;
    }

    if (!serverKey) {
      functions.logger.error(
        'Midtrans server key tidak dikonfigurasi. ' +
          'Jalankan: firebase functions:config:set midtrans.server_key="SB-Mid-server-xxxx"',
      );
      throw new functions.https.HttpsError(
        'internal',
        'Konfigurasi pembayaran tidak tersedia. Hubungi administrator.',
      );
    }

    // ── Encode server key ke Base64 untuk Basic Auth ─────────────────────
    const auth = Buffer.from(serverKey + ':').toString('base64');

    // ── Panggil Midtrans Snap API ────────────────────────────────────────
    let snapResponse;
    try {
      snapResponse = await axios.post(
        'https://app.sandbox.midtrans.com/snap/v1/transactions',
        {
          transaction_details: {
            order_id: orderId,
            gross_amount: verifiedAmount,
          },
          customer_details: {
            first_name: customerName,
            email: customerEmail,
            phone: customerPhone || '',
          },
          expiry: {
            duration: 15,
            unit: 'minutes',
          },
          // Aktifkan semua metode pembayaran yang didukung
          enabled_payments: [
            'bca_va',
            'bni_va',
            'bri_va',
            'mandiri_va',
            'permata_va',
            'other_va',
            'gopay',
            'shopeepay',
            'dana',
            'ovo',
            'credit_card',
            'cimb_va',
          ],
        },
        {
          headers: {
            Authorization: `Basic ${auth}`,
            'Content-Type': 'application/json',
          },
        },
      );
    } catch (error) {
      functions.logger.error('Midtrans API error:', error?.response?.data || error.message);

      const midtransMessage =
        error?.response?.data?.error_messages?.[0] ||
        error?.response?.data?.message ||
        'Gagal membuat transaksi pembayaran.';

      throw new functions.https.HttpsError('internal', midtransMessage);
    }

    const snapToken = snapResponse.data.token;
    const redirectUrl = snapResponse.data.redirect_url;

    // ── Simpan snap_token dan orderId ke dokumen booking ─────────────────
    await bookingRef.update({
      midtransOrderId: orderId,
      snapToken: snapToken,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // ── Buat dokumen payment awal ────────────────────────────────────────
    const paymentRef = db.collection('payments').doc();
    await paymentRef.set({
      bookingId: bookingId,
      userId: context.auth.uid,
      amount: verifiedAmount,
      method: 'pending', // akan diperbarui saat webhook diterima
      midtransOrderId: orderId,
      snapToken: snapToken,
      status: 'pending',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      settledAt: null,
    });

    functions.logger.info(
      `Transaksi Midtrans berhasil dibuat: orderId=${orderId}, bookingId=${bookingId}`,
    );

    return {
      snap_token: snapToken,
      redirect_url: redirectUrl,
    };
  },
);

// ---------------------------------------------------------------------------
// midtransWebhook
// ---------------------------------------------------------------------------

/**
 * Menerima notifikasi pembayaran dari Midtrans dan memperbarui status booking.
 *
 * Alur:
 *  1. Verifikasi signature Midtrans: SHA512(orderId + statusCode + grossAmount + serverKey)
 *  2. Parse transaction_status dari body notifikasi
 *  3. Ekstrak bookingId dari order_id (format: ORDER-{bookingId}-{timestamp})
 *  4. Jika berhasil (settlement/capture):
 *     - Update booking.status = 'berhasil', set paidAt
 *     - Generate N UUID v4 sebagai ticketCodes (N = booking.quantity)
 *     - Dekremen ticketType.reserved, inkremen ticketType.sold
 *     - Buat N dokumen di koleksi tickets/{ticketCode}
 *     - Update payments/{paymentId} status = 'settlement'
 *  5. Jika gagal (cancel/deny/expire/failure):
 *     - Update booking.status = 'gagal'
 *     - Dekremen ticketType.reserved (lepas kunci stok)
 *     - Update payments/{paymentId} status = status gagal
 *  6. Simpan raw notifikasi ke payment_logs/{logId} untuk audit
 *
 * Selalu kembalikan HTTP 200 untuk notifikasi yang sudah diproses agar
 * Midtrans tidak melakukan retry. Kembalikan HTTP 400 hanya untuk
 * signature yang tidak valid.
 *
 * Requirements: 6.3, 6.4, 6.8, 11.8
 */
exports.midtransWebhook = functions.https.onRequest(async (req, res) => {
  // ── Hanya terima metode POST ─────────────────────────────────────────
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method Not Allowed' });
  }

  const crypto = require('crypto');
  const { v4: uuidv4 } = require('uuid');

  const notification = req.body;

  functions.logger.info('Midtrans webhook diterima:', {
    orderId: notification.order_id,
    transactionStatus: notification.transaction_status,
    fraudStatus: notification.fraud_status,
  });

  // ── Ambil Midtrans server key ────────────────────────────────────────
  let serverKey;
  try {
    serverKey =
      functions.config().midtrans?.server_key ||
      process.env.MIDTRANS_SERVER_KEY;
  } catch (_) {
    serverKey = process.env.MIDTRANS_SERVER_KEY;
  }

  if (!serverKey) {
    functions.logger.error('Midtrans server key tidak dikonfigurasi.');
    // Kembalikan 200 agar Midtrans tidak retry — masalah konfigurasi internal
    return res.status(200).json({ message: 'Konfigurasi server tidak lengkap.' });
  }

  // ── Verifikasi signature Midtrans ────────────────────────────────────
  // Format: SHA512(order_id + status_code + gross_amount + server_key)
  const { order_id: orderId, status_code: statusCode, gross_amount: grossAmount, signature_key: receivedSignature } = notification;

  if (!orderId || !statusCode || !grossAmount || !receivedSignature) {
    functions.logger.warn('Notifikasi Midtrans tidak lengkap:', notification);
    return res.status(400).json({ error: 'Notifikasi tidak lengkap.' });
  }

  const expectedSignature = crypto
    .createHash('sha512')
    .update(orderId + statusCode + grossAmount + serverKey)
    .digest('hex');

  if (expectedSignature !== receivedSignature) {
    functions.logger.warn('Signature Midtrans tidak valid untuk orderId:', orderId);
    return res.status(400).json({ error: 'Signature tidak valid.' });
  }

  // ── Ekstrak bookingId dari order_id (format: ORDER-{bookingId}-{timestamp}) ──
  const orderIdParts = orderId.match(/^ORDER-(.+)-(\d+)$/);
  if (!orderIdParts) {
    functions.logger.error('Format order_id tidak dikenali:', orderId);
    // Simpan ke payment_logs meski format tidak dikenali, lalu kembalikan 200
    await _savePaymentLog(notification, null, 'format_order_id_tidak_valid');
    return res.status(200).json({ message: 'Format order_id tidak dikenali.' });
  }

  const bookingId = orderIdParts[1];
  const transactionStatus = notification.transaction_status;
  const fraudStatus = notification.fraud_status;

  functions.logger.info(`Memproses webhook: bookingId=${bookingId}, status=${transactionStatus}`);

  // ── Simpan raw notifikasi ke payment_logs untuk audit ────────────────
  const logRef = await _savePaymentLog(notification, bookingId, transactionStatus);

  // ── Tentukan apakah pembayaran berhasil, pending, atau gagal ─────────
  const isSuccess =
    transactionStatus === 'settlement' ||
    (transactionStatus === 'capture' && fraudStatus === 'accept');

  const isPending = transactionStatus === 'pending';

  const isFailed =
    transactionStatus === 'cancel' ||
    transactionStatus === 'deny' ||
    transactionStatus === 'expire' ||
    transactionStatus === 'failure';

  // ── Jika pending: tidak ada tindakan, tunggu settlement ─────────────
  if (isPending) {
    functions.logger.info(`Pembayaran pending untuk bookingId=${bookingId}. Menunggu settlement.`);
    return res.status(200).json({ message: 'Pembayaran pending, menunggu konfirmasi.' });
  }

  // ── Ambil dokumen booking ────────────────────────────────────────────
  const bookingRef = db.collection('bookings').doc(bookingId);
  const bookingSnap = await bookingRef.get();

  if (!bookingSnap.exists) {
    functions.logger.error(`Booking tidak ditemukan: bookingId=${bookingId}`);
    return res.status(200).json({ message: 'Booking tidak ditemukan.' });
  }

  const booking = bookingSnap.data();

  // Hindari pemrosesan ganda jika booking sudah diproses sebelumnya
  if (booking.status === 'berhasil' || booking.status === 'gagal') {
    functions.logger.info(
      `Booking ${bookingId} sudah diproses sebelumnya dengan status: ${booking.status}. Melewati.`,
    );
    return res.status(200).json({ message: 'Booking sudah diproses sebelumnya.' });
  }

  // Verifikasi jumlah pembayaran sesuai tagihan di Firestore
  if (Math.round(Number(grossAmount)) !== Math.round(Number(booking.totalAmount))) {
    functions.logger.warn(
      `Nominal webhook tidak cocok: bookingId=${bookingId}, received=${grossAmount}, expected=${booking.totalAmount}`,
    );
    return res.status(400).json({ error: 'Nominal pembayaran tidak cocok.' });
  }

  // Ambil detail event untuk mengisi eventDate dan eventLocation di tiket
  const eventSnap = await db.collection('events').doc(booking.eventId).get();
  const eventData = eventSnap.exists ? eventSnap.data() : null;

  // ── Cari dokumen payment berdasarkan midtransOrderId ─────────────────
  const paymentsSnap = await db
    .collection('payments')
    .where('midtransOrderId', '==', orderId)
    .limit(1)
    .get();

  const paymentRef = paymentsSnap.empty ? null : paymentsSnap.docs[0].ref;

  const now = admin.firestore.FieldValue.serverTimestamp();

  // ── Proses pembayaran BERHASIL ───────────────────────────────────────
  if (isSuccess) {
    try {
      await db.runTransaction(async (transaction) => {
        // Baca dokumen ticketType di dalam transaksi
        const ticketTypeRef = db
          .collection('events')
          .doc(booking.eventId)
          .collection('ticketTypes')
          .doc(booking.ticketTypeId);

        const ticketTypeSnap = await transaction.get(ticketTypeRef);

        if (!ticketTypeSnap.exists) {
          throw new Error(`TicketType tidak ditemukan: ${booking.ticketTypeId}`);
        }

        const quantity = booking.quantity;

        // Generate N UUID v4 sebagai Kode_Tiket
        const ticketCodes = Array.from({ length: quantity }, () => uuidv4());

        // Ambil data event untuk mengisi eventDate dan eventLocation di tiket
        // (dibaca di luar transaksi karena hanya baca, tidak perlu atomik)
        const eventDate = booking.eventDate || (eventData && eventData.startDate) || now;
        const eventLocation =
          booking.eventLocation ||
          (eventData ? `${eventData.location || ''}${eventData.city ? `, ${eventData.city}` : ''}` : '');

        // a. Update booking: status = 'berhasil', paidAt, ticketCodes
        transaction.update(bookingRef, {
          status: 'berhasil',
          paidAt: now,
          ticketCodes: ticketCodes,
          updatedAt: now,
        });

        // b. Dekremen reserved, inkremen sold pada ticketType
        transaction.update(ticketTypeRef, {
          reserved: admin.firestore.FieldValue.increment(-quantity),
          sold: admin.firestore.FieldValue.increment(quantity),
        });

        // c. Buat N dokumen tiket di koleksi tickets/{ticketCode}
        for (const ticketCode of ticketCodes) {
          const ticketRef = db.collection('tickets').doc(ticketCode);
          transaction.set(ticketRef, {
            code: ticketCode,
            bookingId: bookingId,
            userId: booking.userId,
            eventId: booking.eventId,
            eventName: booking.eventName || '',
            eventDate: eventDate,
            eventLocation: eventLocation,
            ticketTypeName: booking.ticketTypeName || '',
            seatNumber: null,
            status: 'aktif',
            issuedAt: now,
            usedAt: null,
          });
        }

        // d. Update dokumen payment jika ada
        if (paymentRef) {
          transaction.update(paymentRef, {
            status: transactionStatus, // 'settlement' atau 'capture'
            settledAt: now,
            paymentType: notification.payment_type || null,
            updatedAt: now,
          });
        }
      });

      functions.logger.info(
        `Pembayaran berhasil diproses: bookingId=${bookingId}, ` +
          `quantity=${booking.quantity} tiket diterbitkan.`,
      );

      return res.status(200).json({
        message: 'Pembayaran berhasil diproses.',
        bookingId: bookingId,
      });
    } catch (error) {
      functions.logger.error(
        `Gagal memproses pembayaran berhasil untuk bookingId=${bookingId}:`,
        error,
      );
      // Kembalikan 200 agar Midtrans tidak retry — error internal akan dicatat di log
      return res.status(200).json({ message: 'Terjadi kesalahan internal saat memproses pembayaran.' });
    }
  }

  // ── Proses pembayaran GAGAL ──────────────────────────────────────────
  if (isFailed) {
    try {
      await db.runTransaction(async (transaction) => {
        // Baca dokumen ticketType di dalam transaksi
        const ticketTypeRef = db
          .collection('events')
          .doc(booking.eventId)
          .collection('ticketTypes')
          .doc(booking.ticketTypeId);

        const quantity = booking.quantity;

        // a. Update booking: status = 'gagal'
        transaction.update(bookingRef, {
          status: 'gagal',
          updatedAt: now,
        });

        // b. Dekremen reserved (lepas kunci stok)
        transaction.update(ticketTypeRef, {
          reserved: admin.firestore.FieldValue.increment(-quantity),
        });

        // c. Update dokumen payment jika ada
        if (paymentRef) {
          transaction.update(paymentRef, {
            status: transactionStatus, // 'cancel', 'deny', 'expire', atau 'failure'
            updatedAt: now,
          });
        }
      });

      functions.logger.info(
        `Pembayaran gagal diproses: bookingId=${bookingId}, status=${transactionStatus}. ` +
          `Stok tiket dilepas.`,
      );

      return res.status(200).json({
        message: 'Pembayaran gagal diproses.',
        bookingId: bookingId,
      });
    } catch (error) {
      functions.logger.error(
        `Gagal memproses pembayaran gagal untuk bookingId=${bookingId}:`,
        error,
      );
      return res.status(200).json({ message: 'Terjadi kesalahan internal saat memproses pembayaran gagal.' });
    }
  }

  // ── Status tidak dikenal ─────────────────────────────────────────────
  functions.logger.warn(
    `Status transaksi tidak dikenal: ${transactionStatus} untuk bookingId=${bookingId}`,
  );
  return res.status(200).json({ message: `Status transaksi tidak dikenal: ${transactionStatus}` });
});

// ---------------------------------------------------------------------------
// Helper: Simpan raw notifikasi Midtrans ke payment_logs untuk audit
// ---------------------------------------------------------------------------

/**
 * Menyimpan raw notifikasi Midtrans ke koleksi `payment_logs` untuk keperluan audit.
 *
 * @param {object} notification - Body notifikasi dari Midtrans
 * @param {string|null} bookingId - ID booking yang terkait (null jika tidak diketahui)
 * @param {string} processedStatus - Status yang diproses ('settlement', 'gagal', dll)
 * @returns {Promise<FirebaseFirestore.DocumentReference>} Referensi dokumen log yang dibuat
 */
async function _savePaymentLog(notification, bookingId, processedStatus) {
  try {
    const logRef = db.collection('payment_logs').doc();
    await logRef.set({
      logId: logRef.id,
      bookingId: bookingId || null,
      orderId: notification.order_id || null,
      transactionId: notification.transaction_id || null,
      transactionStatus: notification.transaction_status || null,
      fraudStatus: notification.fraud_status || null,
      statusCode: notification.status_code || null,
      grossAmount: notification.gross_amount || null,
      paymentType: notification.payment_type || null,
      processedStatus: processedStatus,
      rawNotification: notification,
      receivedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return logRef;
  } catch (error) {
    // Jangan biarkan kegagalan logging menghentikan pemrosesan utama
    functions.logger.error('Gagal menyimpan payment_log:', error);
    return null;
  }
}

// ---------------------------------------------------------------------------
// sendBookingConfirmation
// ---------------------------------------------------------------------------

/**
 * Mengirim notifikasi FCM dan menyimpan notifikasi ke Firestore saat
 * status booking berubah menjadi 'berhasil'.
 *
 * Trigger: Firestore onUpdate — `bookings/{bookingId}`
 *
 * Alur:
 *  1. Periksa apakah status berubah dari bukan 'berhasil' menjadi 'berhasil'
 *  2. Ambil FCM token pengguna dari koleksi `users/{userId}`
 *  3. Kirim push notification FCM ke perangkat pengguna
 *  4. Simpan notifikasi ke koleksi `notifications/{notificationId}`
 *
 * ─────────────────────────────────────────────────────────────────────────────
 * CATATAN: PENGIRIMAN EMAIL KONFIRMASI
 * ─────────────────────────────────────────────────────────────────────────────
 * Untuk mengirim email konfirmasi, gunakan Firebase Extension "Trigger Email":
 *
 *  1. Install extension dari Firebase Console:
 *     Extensions → Browse → "Trigger Email from Firestore"
 *
 *  2. Konfigurasi SMTP (contoh: Gmail App Password atau SendGrid):
 *     - SMTP_CONNECTION_URI: smtps://user:password@smtp.gmail.com:465
 *     - DEFAULT_FROM: noreply@yourdomain.com
 *
 *  3. Setelah extension aktif, kirim email dengan membuat dokumen di
 *     koleksi `mail` (nama koleksi dapat dikonfigurasi):
 *
 *     await db.collection('mail').add({
 *       to: booking.ordererEmail,
 *       message: {
 *         subject: `Konfirmasi Pemesanan Tiket ${booking.eventName}`,
 *         html: `<p>Pemesanan tiket ${booking.eventName} berhasil!</p>
 *                <p>Kode tiket Anda: ${booking.ticketCodes.join(', ')}</p>`,
 *       },
 *     });
 *
 *  Alternatif: gunakan Nodemailer dengan SMTP sendiri (memerlukan Blaze Plan
 *  karena outbound network calls ke port 465/587).
 * ─────────────────────────────────────────────────────────────────────────────
 *
 * Requirements: 6.3, 6.5, 6.6, 8.1
 */
exports.sendBookingConfirmation = functions.firestore
  .document('bookings/{bookingId}')
  .onUpdate(async (change, context) => {
    const bookingId = context.params.bookingId;
    const before = change.before.data();
    const after = change.after.data();

    // Hanya proses jika status berubah menjadi 'berhasil'
    if (before.status === after.status || after.status !== 'berhasil') {
      return null;
    }

    const booking = after;
    functions.logger.info(
      `sendBookingConfirmation dipicu untuk bookingId=${bookingId}, eventName=${booking.eventName}`,
    );

    const now = admin.firestore.FieldValue.serverTimestamp();

    // ── Simpan notifikasi ke Firestore ───────────────────────────────────
    const notificationRef = db.collection('notifications').doc();
    const notificationData = {
      userId: booking.userId,
      title: 'Pemesanan Berhasil',
      body: `Pemesanan tiket ${booking.eventName} berhasil!`,
      type: 'booking_success',
      targetRoute: '/tiket-saya',
      targetId: bookingId,
      isRead: false,
      createdAt: now,
    };

    try {
      await notificationRef.set(notificationData);
      functions.logger.info(
        `Notifikasi disimpan: notificationId=${notificationRef.id}, userId=${booking.userId}`,
      );
    } catch (error) {
      functions.logger.error(
        `Gagal menyimpan notifikasi untuk bookingId=${bookingId}:`,
        error,
      );
      // Lanjutkan ke pengiriman FCM meski penyimpanan notifikasi gagal
    }

    // ── Ambil FCM token pengguna ─────────────────────────────────────────
    let fcmToken = null;
    try {
      const userSnap = await db.collection('users').doc(booking.userId).get();
      if (userSnap.exists) {
        fcmToken = userSnap.data().fcmToken || null;
      }
    } catch (error) {
      functions.logger.error(
        `Gagal mengambil FCM token untuk userId=${booking.userId}:`,
        error,
      );
    }

    // ── Kirim push notification FCM ──────────────────────────────────────
    if (!fcmToken) {
      functions.logger.warn(
        `FCM token tidak tersedia untuk userId=${booking.userId}. ` +
          'Push notification tidak dikirim.',
      );
      return null;
    }

    const message = {
      notification: {
        title: 'Pemesanan Berhasil',
        body: `Pemesanan tiket ${booking.eventName} berhasil!`,
      },
      data: {
        type: 'booking_success',
        bookingId: bookingId,
        route: '/tiket-saya',
      },
      token: fcmToken,
    };

    try {
      const response = await admin.messaging().send(message);
      functions.logger.info(
        `Push notification FCM berhasil dikirim: messageId=${response}, ` +
          `userId=${booking.userId}, bookingId=${bookingId}`,
      );
    } catch (error) {
      // Token tidak valid atau perangkat tidak terdaftar — log dan lanjutkan
      functions.logger.error(
        `Gagal mengirim push notification FCM untuk userId=${booking.userId}:`,
        error.message || error,
      );

      // Jika token tidak valid, hapus dari profil pengguna agar tidak dicoba lagi
      if (
        error.code === 'messaging/registration-token-not-registered' ||
        error.code === 'messaging/invalid-registration-token'
      ) {
        try {
          await db.collection('users').doc(booking.userId).update({
            fcmToken: admin.firestore.FieldValue.delete(),
          });
          functions.logger.info(
            `FCM token tidak valid dihapus untuk userId=${booking.userId}`,
          );
        } catch (cleanupError) {
          functions.logger.error('Gagal menghapus FCM token tidak valid:', cleanupError);
        }
      }
    }

    return null;
  });

// ---------------------------------------------------------------------------
// sendEventReminder
// ---------------------------------------------------------------------------

/**
 * Mengirim notifikasi pengingat FCM kepada pemegang tiket 24 jam sebelum acara.
 *
 * Trigger: Pub/Sub scheduled — setiap 60 menit
 *
 * Alur:
 *  1. Query semua acara dengan startDate antara (now + 23 jam) dan (now + 25 jam)
 *  2. Untuk setiap acara, query semua booking dengan status 'berhasil' dan eventId sesuai
 *  3. Untuk setiap booking, ambil FCM token pengguna dari users/{userId}
 *  4. Kirim push notification FCM dan simpan notifikasi ke Firestore
 *  5. Lewati pengguna yang tidak memiliki FCM token
 *
 * Requirements: 8.2
 */
exports.sendEventReminder = functions.pubsub
  .schedule('every 60 minutes')
  .onRun(async (context) => {
    const now = new Date();
    const windowStart = new Date(now.getTime() + 23 * 60 * 60 * 1000); // now + 23 jam
    const windowEnd = new Date(now.getTime() + 25 * 60 * 60 * 1000);   // now + 25 jam

    functions.logger.info(
      `sendEventReminder: mencari acara antara ${windowStart.toISOString()} dan ${windowEnd.toISOString()}`,
    );

    // ── Query acara dalam jendela 24 jam ─────────────────────────────────
    let eventsSnap;
    try {
      eventsSnap = await db
        .collection('events')
        .where('startDate', '>=', windowStart)
        .where('startDate', '<=', windowEnd)
        .get();
    } catch (error) {
      functions.logger.error('Gagal query acara untuk pengingat:', error);
      return null;
    }

    if (eventsSnap.empty) {
      functions.logger.info('sendEventReminder: tidak ada acara dalam jendela 24 jam.');
      return null;
    }

    functions.logger.info(`sendEventReminder: ditemukan ${eventsSnap.size} acara.`);

    const now_ts = admin.firestore.FieldValue.serverTimestamp();

    for (const eventDoc of eventsSnap.docs) {
      const event = eventDoc.data();
      const eventId = eventDoc.id;
      const eventName = event.name || 'Acara';

      functions.logger.info(`Memproses pengingat untuk acara: ${eventName} (${eventId})`);

      // ── Query booking berhasil untuk acara ini ───────────────────────
      let bookingsSnap;
      try {
        bookingsSnap = await db
          .collection('bookings')
          .where('eventId', '==', eventId)
          .where('status', '==', 'berhasil')
          .get();
      } catch (error) {
        functions.logger.error(`Gagal query booking untuk eventId=${eventId}:`, error);
        continue;
      }

      if (bookingsSnap.empty) {
        functions.logger.info(`Tidak ada booking berhasil untuk eventId=${eventId}.`);
        continue;
      }

      functions.logger.info(
        `Mengirim pengingat ke ${bookingsSnap.size} pemegang tiket untuk acara ${eventName}.`,
      );

      // ── Proses setiap booking ────────────────────────────────────────
      for (const bookingDoc of bookingsSnap.docs) {
        const booking = bookingDoc.data();
        const userId = booking.userId;

        if (!userId) {
          functions.logger.warn(`Booking ${bookingDoc.id} tidak memiliki userId. Dilewati.`);
          continue;
        }

        // Ambil FCM token pengguna
        let fcmToken = null;
        try {
          const userSnap = await db.collection('users').doc(userId).get();
          if (userSnap.exists) {
            fcmToken = userSnap.data().fcmToken || null;
          }
        } catch (error) {
          functions.logger.error(`Gagal mengambil FCM token untuk userId=${userId}:`, error);
        }

        // Simpan notifikasi ke Firestore (terlepas dari FCM token)
        const notificationBody = `Acara ${eventName} akan berlangsung besok!`;
        try {
          const notifRef = db.collection('notifications').doc();
          await notifRef.set({
            userId: userId,
            title: 'Pengingat Acara',
            body: notificationBody,
            type: 'event_reminder',
            targetRoute: `/acara/${eventId}`,
            targetId: eventId,
            isRead: false,
            createdAt: now_ts,
          });
        } catch (error) {
          functions.logger.error(
            `Gagal menyimpan notifikasi pengingat untuk userId=${userId}:`,
            error,
          );
        }

        // Kirim FCM jika token tersedia
        if (!fcmToken) {
          functions.logger.warn(
            `FCM token tidak tersedia untuk userId=${userId}. Push notification dilewati.`,
          );
          continue;
        }

        const message = {
          notification: {
            title: 'Pengingat Acara',
            body: notificationBody,
          },
          data: {
            type: 'event_reminder',
            eventId: eventId,
            route: `/acara/${eventId}`,
          },
          token: fcmToken,
        };

        try {
          const response = await admin.messaging().send(message);
          functions.logger.info(
            `Pengingat FCM terkirim: messageId=${response}, userId=${userId}, eventId=${eventId}`,
          );
        } catch (error) {
          functions.logger.error(
            `Gagal mengirim pengingat FCM untuk userId=${userId}:`,
            error.message || error,
          );

          // Hapus token tidak valid dari profil pengguna
          if (
            error.code === 'messaging/registration-token-not-registered' ||
            error.code === 'messaging/invalid-registration-token'
          ) {
            try {
              await db.collection('users').doc(userId).update({
                fcmToken: admin.firestore.FieldValue.delete(),
              });
              functions.logger.info(
                `FCM token tidak valid dihapus untuk userId=${userId}`,
              );
            } catch (cleanupError) {
              functions.logger.error('Gagal menghapus FCM token tidak valid:', cleanupError);
            }
          }
        }
      }
    }

    functions.logger.info('sendEventReminder: selesai.');
    return null;
  });

// ---------------------------------------------------------------------------
// sendEventCancellationNotification
// ---------------------------------------------------------------------------

/**
 * Mengirim notifikasi FCM kepada semua pemegang tiket saat acara dibatalkan.
 *
 * Trigger: Firestore onUpdate — `events/{eventId}`
 *
 * Alur:
 *  1. Periksa apakah field `status` berubah menjadi 'dibatalkan'
 *  2. Query semua booking dengan status 'berhasil' dan eventId sesuai
 *  3. Untuk setiap booking, kirim FCM dan simpan notifikasi ke Firestore
 *  4. Lewati pengguna yang tidak memiliki FCM token
 *
 * Requirements: 8.3
 */
exports.sendEventCancellationNotification = functions.firestore
  .document('events/{eventId}')
  .onUpdate(async (change, context) => {
    const eventId = context.params.eventId;
    const before = change.before.data();
    const after = change.after.data();

    // Hanya proses jika status berubah menjadi 'dibatalkan'
    if (before.status === after.status || after.status !== 'dibatalkan') {
      return null;
    }

    const eventName = after.name || 'Acara';

    functions.logger.info(
      `sendEventCancellationNotification dipicu untuk eventId=${eventId}, eventName=${eventName}`,
    );

    // ── Query booking berhasil untuk acara ini ───────────────────────────
    let bookingsSnap;
    try {
      bookingsSnap = await db
        .collection('bookings')
        .where('eventId', '==', eventId)
        .where('status', '==', 'berhasil')
        .get();
    } catch (error) {
      functions.logger.error(`Gagal query booking untuk eventId=${eventId}:`, error);
      return null;
    }

    if (bookingsSnap.empty) {
      functions.logger.info(
        `Tidak ada booking berhasil untuk acara yang dibatalkan: eventId=${eventId}.`,
      );
      return null;
    }

    functions.logger.info(
      `Mengirim notifikasi pembatalan ke ${bookingsSnap.size} pemegang tiket untuk acara ${eventName}.`,
    );

    const now_ts = admin.firestore.FieldValue.serverTimestamp();
    const notificationBody = `Acara ${eventName} telah dibatalkan oleh penyelenggara.`;

    // ── Proses setiap booking ────────────────────────────────────────────
    // Gunakan batch Firestore untuk menyimpan notifikasi secara efisien
    const BATCH_SIZE = 500; // Batas maksimal operasi per batch Firestore
    let batch = db.batch();
    let batchCount = 0;

    const fcmPromises = [];

    for (const bookingDoc of bookingsSnap.docs) {
      const booking = bookingDoc.data();
      const userId = booking.userId;

      if (!userId) {
        functions.logger.warn(`Booking ${bookingDoc.id} tidak memiliki userId. Dilewati.`);
        continue;
      }

      // Tambahkan notifikasi ke batch
      const notifRef = db.collection('notifications').doc();
      batch.set(notifRef, {
        userId: userId,
        title: 'Acara Dibatalkan',
        body: notificationBody,
        type: 'event_cancelled',
        targetRoute: '/tiket-saya',
        targetId: eventId,
        isRead: false,
        createdAt: now_ts,
      });
      batchCount++;

      // Commit batch jika mendekati batas
      if (batchCount >= BATCH_SIZE) {
        try {
          await batch.commit();
          functions.logger.info(`Batch notifikasi di-commit: ${batchCount} notifikasi.`);
        } catch (error) {
          functions.logger.error('Gagal commit batch notifikasi:', error);
        }
        batch = db.batch();
        batchCount = 0;
      }

      // Kumpulkan promise pengiriman FCM
      fcmPromises.push(
        _sendCancellationFCM(userId, eventId, eventName, notificationBody),
      );
    }

    // Commit sisa batch
    if (batchCount > 0) {
      try {
        await batch.commit();
        functions.logger.info(`Batch notifikasi terakhir di-commit: ${batchCount} notifikasi.`);
      } catch (error) {
        functions.logger.error('Gagal commit batch notifikasi terakhir:', error);
      }
    }

    // Kirim semua FCM secara paralel
    await Promise.allSettled(fcmPromises);

    functions.logger.info(
      `sendEventCancellationNotification: selesai untuk eventId=${eventId}.`,
    );
    return null;
  });

/**
 * Helper: Kirim FCM notifikasi pembatalan acara ke satu pengguna.
 *
 * @param {string} userId - ID pengguna penerima
 * @param {string} eventId - ID acara yang dibatalkan
 * @param {string} eventName - Nama acara
 * @param {string} notificationBody - Isi pesan notifikasi
 */
async function _sendCancellationFCM(userId, eventId, eventName, notificationBody) {
  // Ambil FCM token pengguna
  let fcmToken = null;
  try {
    const userSnap = await db.collection('users').doc(userId).get();
    if (userSnap.exists) {
      fcmToken = userSnap.data().fcmToken || null;
    }
  } catch (error) {
    functions.logger.error(`Gagal mengambil FCM token untuk userId=${userId}:`, error);
    return;
  }

  if (!fcmToken) {
    functions.logger.warn(
      `FCM token tidak tersedia untuk userId=${userId}. Push notification pembatalan dilewati.`,
    );
    return;
  }

  const message = {
    notification: {
      title: 'Acara Dibatalkan',
      body: notificationBody,
    },
    data: {
      type: 'event_cancelled',
      eventId: eventId,
      route: '/tiket-saya',
    },
    token: fcmToken,
  };

  try {
    const response = await admin.messaging().send(message);
    functions.logger.info(
      `Notifikasi pembatalan FCM terkirim: messageId=${response}, userId=${userId}, eventId=${eventId}`,
    );
  } catch (error) {
    functions.logger.error(
      `Gagal mengirim notifikasi pembatalan FCM untuk userId=${userId}:`,
      error.message || error,
    );

    // Hapus token tidak valid dari profil pengguna
    if (
      error.code === 'messaging/registration-token-not-registered' ||
      error.code === 'messaging/invalid-registration-token'
    ) {
      try {
        await db.collection('users').doc(userId).update({
          fcmToken: admin.firestore.FieldValue.delete(),
        });
        functions.logger.info(
          `FCM token tidak valid dihapus untuk userId=${userId}`,
        );
      } catch (cleanupError) {
        functions.logger.error('Gagal menghapus FCM token tidak valid:', cleanupError);
      }
    }
  }
}

// ---------------------------------------------------------------------------
// expireBookings
// ---------------------------------------------------------------------------

/**
 * Membatalkan booking yang melewati batas waktu pembayaran 15 menit.
 *
 * Trigger: Pub/Sub scheduled — setiap 1 menit
 *
 * Alur:
 *  1. Query semua booking dengan status 'menunggu_pembayaran' dan expiresAt < now
 *  2. Untuk setiap booking yang kadaluarsa, jalankan Firestore Transaction:
 *     a. Update booking.status = 'kadaluarsa'
 *     b. Dekremen ticketType.reserved sebesar booking.quantity
 *  3. Log jumlah booking yang dikadaluarsakan
 *
 * Requirements: 5.8
 */
exports.expireBookings = functions.pubsub
  .schedule('every 1 minutes')
  .onRun(async (context) => {
    const now = new Date();

    functions.logger.info(`expireBookings: berjalan pada ${now.toISOString()}`);

    // ── Query booking yang sudah kadaluarsa ──────────────────────────────
    let expiredSnap;
    try {
      expiredSnap = await db
        .collection('bookings')
        .where('status', '==', 'menunggu_pembayaran')
        .where('expiresAt', '<', now)
        .get();
    } catch (error) {
      functions.logger.error('Gagal query booking kadaluarsa:', error);
      return null;
    }

    if (expiredSnap.empty) {
      functions.logger.info('expireBookings: tidak ada booking yang kadaluarsa.');
      return null;
    }

    functions.logger.info(
      `expireBookings: ditemukan ${expiredSnap.size} booking yang akan dikadaluarsakan.`,
    );

    let expiredCount = 0;
    const errors = [];

    // ── Proses setiap booking kadaluarsa ─────────────────────────────────
    for (const bookingDoc of expiredSnap.docs) {
      const booking = bookingDoc.data();
      const bookingId = bookingDoc.id;

      try {
        await db.runTransaction(async (transaction) => {
          // Baca ulang booking di dalam transaksi untuk memastikan status masih menunggu_pembayaran
          const bookingRef = db.collection('bookings').doc(bookingId);
          const freshBookingSnap = await transaction.get(bookingRef);

          if (!freshBookingSnap.exists) {
            functions.logger.warn(`Booking ${bookingId} tidak ditemukan saat transaksi. Dilewati.`);
            return;
          }

          const freshBooking = freshBookingSnap.data();

          // Hindari pemrosesan ganda jika status sudah berubah
          if (freshBooking.status !== 'menunggu_pembayaran') {
            functions.logger.info(
              `Booking ${bookingId} sudah berubah status menjadi '${freshBooking.status}'. Dilewati.`,
            );
            return;
          }

          const ticketTypeRef = db
            .collection('events')
            .doc(freshBooking.eventId)
            .collection('ticketTypes')
            .doc(freshBooking.ticketTypeId);

          const quantity = freshBooking.quantity || 1;

          // a. Update status booking menjadi 'kadaluarsa'
          transaction.update(bookingRef, {
            status: 'kadaluarsa',
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          // b. Dekremen reserved pada ticketType
          transaction.update(ticketTypeRef, {
            reserved: admin.firestore.FieldValue.increment(-quantity),
          });
        });

        expiredCount++;
        functions.logger.info(`Booking ${bookingId} berhasil dikadaluarsakan.`);
      } catch (error) {
        functions.logger.error(`Gagal mengkadaluarsakan booking ${bookingId}:`, error);
        errors.push(bookingId);
      }
    }

    functions.logger.info(
      `expireBookings: selesai. ${expiredCount} booking dikadaluarsakan` +
        (errors.length > 0 ? `, ${errors.length} gagal: ${errors.join(', ')}` : '.'),
    );

    return null;
  });

// ---------------------------------------------------------------------------
// seedDemoData
// ---------------------------------------------------------------------------

/**
 * Mengisi Firestore dengan data dummy untuk keperluan pengujian dan demo.
 *
 * CATATAN PENTING — AKUN DEMO:
 * Fungsi ini HANYA membuat dokumen Firestore (profil pengguna di koleksi `users`).
 * Akun Firebase Authentication (email + kata sandi) HARUS dibuat secara terpisah
 * melalui Firebase Console atau Firebase Admin SDK karena pembuatan akun Auth
 * memerlukan akses khusus yang tidak dilakukan di sini untuk keamanan.
 *
 * Cara membuat akun demo di Firebase Console:
 *   1. Buka Firebase Console → Authentication → Users → Add User
 *   2. Buat akun: pengguna@demo.com / Demo1234
 *   3. Buat akun: penyelenggara@demo.com / Demo1234
 *   4. Salin UID masing-masing akun
 *   5. Panggil seedDemoData dengan { force: true } untuk mengisi data Firestore
 *
 * Parameter yang diterima dari klien:
 *   - force : boolean — jika true, timpa data yang sudah ada (default: false)
 *
 * Mengembalikan:
 *   - exists    : boolean — true jika data sudah ada dan force=false
 *   - message   : string  — pesan konfirmasi atau status
 *   - seeded    : boolean — true jika seeding berhasil dilakukan
 *
 * Requirements: 14.1, 14.2, 14.3, 14.4, 14.5, 14.6, 14.7, 14.8, 14.9, 14.11
 */
exports.seedDemoData = functions.https.onCall(async (data, context) => {
  if (!context.auth && process.env.FUNCTIONS_EMULATOR !== 'true') {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'Autentikasi diperlukan untuk menjalankan seedDemoData.',
    );
  }
  const { v4: uuidv4 } = require('uuid');

  const force = data && data.force === true;

  functions.logger.info(`seedDemoData dipanggil. force=${force}`);

  // ── Cek apakah data dummy sudah ada ─────────────────────────────────
  const existingUserSnap = await db
    .collection('users')
    .where('email', '==', 'pengguna@demo.com')
    .limit(1)
    .get();

  if (!existingUserSnap.empty && !force) {
    functions.logger.info('Data dummy sudah ada. Mengembalikan exists=true.');
    return {
      exists: true,
      message: 'Data dummy sudah ada. Timpa data yang ada? (y/n)',
      seeded: false,
    };
  }

  functions.logger.info('Memulai proses seeding data dummy...');

  // ── Buat / pastikan akun Firebase Auth untuk akun demo ───────────────
  // Admin SDK dapat membuat akun dengan emailVerified=true langsung,
  // sehingga akun demo bisa login tanpa perlu verifikasi email.
  functions.logger.info('[0/7] Membuat akun Firebase Auth untuk demo...');

  const demoAccounts = [
    {
      email: 'pengguna@demo.com',
      password: 'Demo1234',
      displayName: 'Budi Santoso',
      fixedUid: 'demo-user-pengguna-001',
    },
    {
      email: 'penyelenggara@demo.com',
      password: 'Demo1234',
      displayName: 'Sari Dewi',
      fixedUid: 'demo-user-penyelenggara-001',
    },
  ];

  for (const acc of demoAccounts) {
    try {
      // Coba ambil akun yang sudah ada berdasarkan email
      const existing = await admin.auth().getUserByEmail(acc.email);
      // Akun sudah ada — update password dan pastikan emailVerified=true
      await admin.auth().updateUser(existing.uid, {
        password: acc.password,
        emailVerified: true,
        displayName: acc.displayName,
      });
      functions.logger.info(`Akun Auth diperbarui: ${acc.email} (uid=${existing.uid})`);
    } catch (err) {
      if (err.code === 'auth/user-not-found') {
        // Buat akun baru dengan UID tetap
        await admin.auth().createUser({
          uid: acc.fixedUid,
          email: acc.email,
          password: acc.password,
          displayName: acc.displayName,
          emailVerified: true,
        });
        functions.logger.info(`Akun Auth dibuat: ${acc.email} (uid=${acc.fixedUid})`);
      } else {
        functions.logger.error(`Gagal membuat/update akun Auth ${acc.email}:`, err);
      }
    }
  }

  // ── Konstanta waktu ──────────────────────────────────────────────────
  const now = new Date();
  const ts = (d) => admin.firestore.Timestamp.fromDate(d);
  const daysAgo = (n) => new Date(now.getTime() - n * 24 * 60 * 60 * 1000);
  const daysFromNow = (n) => new Date(now.getTime() + n * 24 * 60 * 60 * 1000);

  // ── ID tetap untuk konsistensi ───────────────────────────────────────
  const DEMO_USER_ID = 'demo-user-pengguna-001';
  const DEMO_ORGANIZER_USER_ID = 'demo-user-penyelenggara-001';

  const ORG_IDS = [
    'org-soundwave-entertainment',
    'org-sport-arena-indonesia',
    'org-budaya-nusantara',
  ];

  const EVENT_IDS = [
    'event-konser-harmoni-2025',
    'event-liga-futsal-jakarta',
    'event-pertunjukan-wayang',
    'event-seminar-teknologi-ai',
    'event-pameran-seni-kontemporer',
    'event-konser-jazz-bali',
    'event-marathon-bandung',
    'event-teater-opera-jawa',
    'event-seminar-bisnis-digital',
    'event-pameran-foto-nasional',
  ];

  // ── Batch writes ─────────────────────────────────────────────────────
  // Firestore batch maksimal 500 operasi; kita gunakan beberapa batch
  let batch = db.batch();
  let opCount = 0;
  const batches = [batch];

  const addOp = (ref, data, method = 'set') => {
    if (opCount >= 490) {
      batch = db.batch();
      batches.push(batch);
      opCount = 0;
    }
    if (method === 'set') {
      batch.set(ref, data);
    } else {
      batch.update(ref, data);
    }
    opCount++;
  };

  // ════════════════════════════════════════════════════════════════════
  // 1. PENGGUNA DEMO
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[1/7] Membuat dokumen pengguna demo...');

  addOp(db.collection('users').doc(DEMO_USER_ID), {
    name: 'Budi Santoso',
    email: 'pengguna@demo.com',
    phone: '081234567890',
    photoUrl: 'https://picsum.photos/seed/user-pengguna/200/200',
    role: 'pengguna',
    createdAt: ts(daysAgo(30)),
    updatedAt: ts(daysAgo(1)),
    failedLoginAttempts: 0,
    lockedUntil: null,
    fcmToken: null,
    lastActiveAt: ts(daysAgo(1)),
  });

  addOp(db.collection('users').doc(DEMO_ORGANIZER_USER_ID), {
    name: 'Sari Dewi',
    email: 'penyelenggara@demo.com',
    phone: '082345678901',
    photoUrl: 'https://picsum.photos/seed/user-penyelenggara/200/200',
    role: 'penyelenggara',
    createdAt: ts(daysAgo(60)),
    updatedAt: ts(daysAgo(2)),
    failedLoginAttempts: 0,
    lockedUntil: null,
    fcmToken: null,
    lastActiveAt: ts(daysAgo(2)),
  });

  // ════════════════════════════════════════════════════════════════════
  // 2. PENYELENGGARA DUMMY
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[2/7] Membuat dokumen penyelenggara dummy...');

  const organizers = [
    {
      id: ORG_IDS[0],
      name: 'Soundwave Entertainment',
      description:
        'Promotor musik terkemuka di Indonesia, menghadirkan konser dan festival musik berkelas dunia sejak 2010.',
      logoUrl: 'https://picsum.photos/seed/org-soundwave/200/200',
      userId: DEMO_ORGANIZER_USER_ID,
      email: 'info@soundwave.id',
      phone: '02112345678',
      city: 'Jakarta',
      createdAt: ts(daysAgo(60)),
      updatedAt: ts(daysAgo(5)),
    },
    {
      id: ORG_IDS[1],
      name: 'Sport Arena Indonesia',
      description:
        'Penyelenggara event olahraga profesional: futsal, marathon, basket, dan berbagai kompetisi atletik nasional.',
      logoUrl: 'https://picsum.photos/seed/org-sport-arena/200/200',
      userId: DEMO_ORGANIZER_USER_ID,
      email: 'event@sportarena.id',
      phone: '02298765432',
      city: 'Bandung',
      createdAt: ts(daysAgo(55)),
      updatedAt: ts(daysAgo(3)),
    },
    {
      id: ORG_IDS[2],
      name: 'Budaya Nusantara',
      description:
        'Lembaga seni dan budaya yang melestarikan dan mempromosikan kesenian tradisional Indonesia melalui pertunjukan modern.',
      logoUrl: 'https://picsum.photos/seed/org-budaya-nusantara/200/200',
      userId: DEMO_ORGANIZER_USER_ID,
      email: 'kontak@budayanusantara.id',
      phone: '02787654321',
      city: 'Yogyakarta',
      createdAt: ts(daysAgo(50)),
      updatedAt: ts(daysAgo(4)),
    },
  ];

  for (const org of organizers) {
    const { id, ...orgData } = org;
    addOp(db.collection('organizers').doc(id), orgData);
  }

  // ════════════════════════════════════════════════════════════════════
  // 3. ACARA DUMMY (10 acara)
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[3/7] Membuat dokumen acara dummy...');

  // Definisi jenis tiket per acara (embedded dalam event.ticketTypes)
  const makeTicketType = (id, eventId, name, price, quota, sold, reserved, description) => ({
    id,
    eventId,
    name,
    price,
    quota,
    sold,
    reserved,
    description,
  });

  const events = [
    // ── Acara 1: Konser Musik — akan_datang ──────────────────────────
    {
      id: EVENT_IDS[0],
      organizerId: ORG_IDS[0],
      organizerName: 'Soundwave Entertainment',
      name: 'Konser Harmoni 2025',
      description:
        'Konser musik spektakuler menampilkan artis-artis ternama Indonesia dan mancanegara. Nikmati malam penuh harmoni dengan tata cahaya dan sound system kelas dunia.',
      startDate: ts(daysFromNow(30)),
      endDate: ts(new Date(daysFromNow(30).getTime() + 4 * 60 * 60 * 1000)),
      location: 'Gelora Bung Karno, Jakarta',
      city: 'Jakarta',
      category: 'musik',
      bannerUrl: 'https://picsum.photos/seed/event1/800/400',
      status: 'akan_datang',
      hasSeatMap: true,
      ticketTypes: [
        makeTicketType('tt-harmoni-reguler', EVENT_IDS[0], 'Reguler', 250000, 500, 120, 30, 'Akses area penonton umum'),
        makeTicketType('tt-harmoni-vip', EVENT_IDS[0], 'VIP', 750000, 100, 45, 10, 'Kursi VIP dengan akses backstage pass'),
        makeTicketType('tt-harmoni-vvip', EVENT_IDS[0], 'VVIP', 1500000, 20, 8, 2, 'Paket eksklusif: meet & greet + merchandise'),
      ],
      createdAt: ts(daysAgo(20)),
      updatedAt: ts(daysAgo(1)),
    },

    // ── Acara 2: Olahraga — berlangsung ─────────────────────────────
    {
      id: EVENT_IDS[1],
      organizerId: ORG_IDS[1],
      organizerName: 'Sport Arena Indonesia',
      name: 'Liga Futsal Jakarta Open 2025',
      description:
        'Turnamen futsal bergengsi tingkat nasional yang mempertemukan 32 tim terbaik dari seluruh Indonesia. Saksikan aksi para pemain profesional di lapangan.',
      startDate: ts(daysAgo(2)),
      endDate: ts(daysFromNow(5)),
      location: 'GOR Soemantri Brodjonegoro, Jakarta',
      city: 'Jakarta',
      category: 'olahraga',
      bannerUrl: 'https://picsum.photos/seed/event2/800/400',
      status: 'berlangsung',
      hasSeatMap: true,
      ticketTypes: [
        makeTicketType('tt-futsal-reguler', EVENT_IDS[1], 'Reguler', 75000, 800, 650, 50, 'Tribun umum'),
        makeTicketType('tt-futsal-vip', EVENT_IDS[1], 'VIP', 200000, 150, 130, 10, 'Tribun VIP dengan kursi nyaman'),
      ],
      createdAt: ts(daysAgo(45)),
      updatedAt: ts(daysAgo(2)),
    },

    // ── Acara 3: Teater — akan_datang ────────────────────────────────
    {
      id: EVENT_IDS[2],
      organizerId: ORG_IDS[2],
      organizerName: 'Budaya Nusantara',
      name: 'Pertunjukan Wayang Kulit: Mahabharata',
      description:
        'Pertunjukan wayang kulit semalam suntuk oleh dalang Ki Manteb Soedharsono, menampilkan kisah epik Mahabharata dengan iringan gamelan Jawa klasik.',
      startDate: ts(daysFromNow(14)),
      endDate: ts(new Date(daysFromNow(14).getTime() + 8 * 60 * 60 * 1000)),
      location: 'Pendopo Agung Keraton Yogyakarta',
      city: 'Yogyakarta',
      category: 'teater',
      bannerUrl: 'https://picsum.photos/seed/event3/800/400',
      status: 'akan_datang',
      hasSeatMap: true,
      ticketTypes: [
        makeTicketType('tt-wayang-reguler', EVENT_IDS[2], 'Reguler', 100000, 300, 180, 20, 'Tempat duduk lesehan'),
        makeTicketType('tt-wayang-vip', EVENT_IDS[2], 'VIP', 350000, 50, 35, 5, 'Kursi VIP dengan hidangan tradisional'),
      ],
      createdAt: ts(daysAgo(30)),
      updatedAt: ts(daysAgo(3)),
    },

    // ── Acara 4: Seminar — akan_datang ───────────────────────────────
    {
      id: EVENT_IDS[3],
      organizerId: ORG_IDS[0],
      organizerName: 'Soundwave Entertainment',
      name: 'Seminar Teknologi AI & Machine Learning 2025',
      description:
        'Seminar nasional membahas perkembangan terkini kecerdasan buatan dan machine learning. Hadirkan para pakar dari Google, Microsoft, dan startup unicorn Indonesia.',
      startDate: ts(daysFromNow(21)),
      endDate: ts(new Date(daysFromNow(21).getTime() + 8 * 60 * 60 * 1000)),
      location: 'Jakarta Convention Center, Jakarta',
      city: 'Jakarta',
      category: 'seminar',
      bannerUrl: 'https://picsum.photos/seed/event4/800/400',
      status: 'akan_datang',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-seminar-ai-reguler', EVENT_IDS[3], 'Reguler', 500000, 400, 250, 30, 'Akses seminar + materi digital'),
        makeTicketType('tt-seminar-ai-vip', EVENT_IDS[3], 'VIP', 1200000, 50, 30, 5, 'Akses seminar + workshop eksklusif + networking dinner'),
      ],
      createdAt: ts(daysAgo(25)),
      updatedAt: ts(daysAgo(2)),
    },

    // ── Acara 5: Pameran — berlangsung ───────────────────────────────
    {
      id: EVENT_IDS[4],
      organizerId: ORG_IDS[2],
      organizerName: 'Budaya Nusantara',
      name: 'Pameran Seni Kontemporer Nusantara',
      description:
        'Pameran seni rupa kontemporer menampilkan karya 50 seniman Indonesia terpilih. Eksplorasi identitas, budaya, dan isu sosial melalui medium lukisan, instalasi, dan seni digital.',
      startDate: ts(daysAgo(5)),
      endDate: ts(daysFromNow(10)),
      location: 'Galeri Nasional Indonesia, Jakarta',
      city: 'Jakarta',
      category: 'pameran',
      bannerUrl: 'https://picsum.photos/seed/event5/800/400',
      status: 'berlangsung',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-pameran-seni-umum', EVENT_IDS[4], 'Tiket Umum', 50000, 1000, 750, 0, 'Akses pameran sepanjang hari'),
        makeTicketType('tt-pameran-seni-guided', EVENT_IDS[4], 'Guided Tour', 150000, 100, 80, 5, 'Tur berpemandu oleh kurator'),
      ],
      createdAt: ts(daysAgo(40)),
      updatedAt: ts(daysAgo(5)),
    },

    // ── Acara 6: Musik — selesai ─────────────────────────────────────
    {
      id: EVENT_IDS[5],
      organizerId: ORG_IDS[0],
      organizerName: 'Soundwave Entertainment',
      name: 'Bali Jazz Festival 2024',
      description:
        'Festival jazz tahunan di Bali yang mempertemukan musisi jazz lokal dan internasional. Nikmati alunan jazz di tepi pantai dengan pemandangan sunset yang memukau.',
      startDate: ts(daysAgo(60)),
      endDate: ts(new Date(daysAgo(60).getTime() + 6 * 60 * 60 * 1000)),
      location: 'Pantai Seminyak, Bali',
      city: 'Bali',
      category: 'musik',
      bannerUrl: 'https://picsum.photos/seed/event6/800/400',
      status: 'selesai',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-jazz-reguler', EVENT_IDS[5], 'Reguler', 300000, 600, 600, 0, 'Akses area festival'),
        makeTicketType('tt-jazz-vip', EVENT_IDS[5], 'VIP', 800000, 80, 80, 0, 'Area VIP dengan bar eksklusif'),
      ],
      createdAt: ts(daysAgo(90)),
      updatedAt: ts(daysAgo(60)),
    },

    // ── Acara 7: Olahraga — selesai ──────────────────────────────────
    {
      id: EVENT_IDS[6],
      organizerId: ORG_IDS[1],
      organizerName: 'Sport Arena Indonesia',
      name: 'Bandung Marathon 2024',
      description:
        'Lomba lari maraton internasional melewati rute ikonik Kota Bandung. Tersedia kategori full marathon (42km), half marathon (21km), dan fun run (10km).',
      startDate: ts(daysAgo(45)),
      endDate: ts(new Date(daysAgo(45).getTime() + 8 * 60 * 60 * 1000)),
      location: 'Gedung Sate, Bandung',
      city: 'Bandung',
      category: 'olahraga',
      bannerUrl: 'https://picsum.photos/seed/event7/800/400',
      status: 'selesai',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-marathon-full', EVENT_IDS[6], 'Full Marathon 42km', 450000, 500, 480, 0, 'Termasuk jersey, medali, dan snack'),
        makeTicketType('tt-marathon-half', EVENT_IDS[6], 'Half Marathon 21km', 300000, 800, 790, 0, 'Termasuk jersey dan medali'),
        makeTicketType('tt-marathon-fun', EVENT_IDS[6], 'Fun Run 10km', 150000, 1000, 950, 0, 'Termasuk kaos dan snack'),
      ],
      createdAt: ts(daysAgo(75)),
      updatedAt: ts(daysAgo(45)),
    },

    // ── Acara 8: Teater — akan_datang ────────────────────────────────
    {
      id: EVENT_IDS[7],
      organizerId: ORG_IDS[2],
      organizerName: 'Budaya Nusantara',
      name: 'Opera Jawa: Roro Jonggrang',
      description:
        'Pertunjukan opera kontemporer yang memadukan tari Jawa klasik, musik gamelan modern, dan teknologi proyeksi visual. Kisah legenda Roro Jonggrang dalam balutan seni pertunjukan masa kini.',
      startDate: ts(daysFromNow(45)),
      endDate: ts(new Date(daysFromNow(45).getTime() + 3 * 60 * 60 * 1000)),
      location: 'Taman Budaya Yogyakarta',
      city: 'Yogyakarta',
      category: 'teater',
      bannerUrl: 'https://picsum.photos/seed/event8/800/400',
      status: 'akan_datang',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-opera-reguler', EVENT_IDS[7], 'Reguler', 200000, 250, 80, 15, 'Kursi reguler'),
        makeTicketType('tt-opera-vip', EVENT_IDS[7], 'VIP', 500000, 60, 20, 5, 'Kursi VIP baris depan'),
      ],
      createdAt: ts(daysAgo(15)),
      updatedAt: ts(daysAgo(1)),
    },

    // ── Acara 9: Seminar — selesai ───────────────────────────────────
    {
      id: EVENT_IDS[8],
      organizerId: ORG_IDS[1],
      organizerName: 'Sport Arena Indonesia',
      name: 'Seminar Bisnis Digital & E-Commerce 2024',
      description:
        'Seminar bisnis membahas strategi sukses di era digital: e-commerce, digital marketing, dan transformasi bisnis. Pembicara dari Tokopedia, Shopee, dan Gojek.',
      startDate: ts(daysAgo(30)),
      endDate: ts(new Date(daysAgo(30).getTime() + 7 * 60 * 60 * 1000)),
      location: 'Hotel Majapahit, Surabaya',
      city: 'Surabaya',
      category: 'seminar',
      bannerUrl: 'https://picsum.photos/seed/event9/800/400',
      status: 'selesai',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-bisnis-reguler', EVENT_IDS[8], 'Reguler', 350000, 300, 295, 0, 'Akses seminar + materi'),
        makeTicketType('tt-bisnis-premium', EVENT_IDS[8], 'Premium', 900000, 30, 30, 0, 'Akses seminar + workshop + networking lunch'),
      ],
      createdAt: ts(daysAgo(60)),
      updatedAt: ts(daysAgo(30)),
    },

    // ── Acara 10: Pameran — akan_datang ──────────────────────────────
    {
      id: EVENT_IDS[9],
      organizerId: ORG_IDS[2],
      organizerName: 'Budaya Nusantara',
      name: 'Pameran Foto Nasional: Wajah Indonesia',
      description:
        'Pameran fotografi nasional menampilkan 200 karya foto terbaik dari fotografer Indonesia. Mengangkat tema keberagaman budaya, alam, dan kehidupan masyarakat Indonesia.',
      startDate: ts(daysFromNow(60)),
      endDate: ts(daysFromNow(75)),
      location: 'Museum Nasional Indonesia, Jakarta',
      city: 'Jakarta',
      category: 'pameran',
      bannerUrl: 'https://picsum.photos/seed/event10/800/400',
      status: 'akan_datang',
      hasSeatMap: false,
      ticketTypes: [
        makeTicketType('tt-foto-umum', EVENT_IDS[9], 'Tiket Umum', 35000, 2000, 150, 0, 'Akses pameran'),
        makeTicketType('tt-foto-pelajar', EVENT_IDS[9], 'Pelajar/Mahasiswa', 15000, 500, 80, 0, 'Diskon khusus pelajar dan mahasiswa (wajib tunjukkan kartu)'),
      ],
      createdAt: ts(daysAgo(10)),
      updatedAt: ts(daysAgo(1)),
    },
  ];

  for (const event of events) {
    const { id, ...eventData } = event;
    addOp(db.collection('events').doc(id), eventData);
  }

  // ════════════════════════════════════════════════════════════════════
  // 4. SEAT MAP untuk 3 acara (hasSeatMap: true)
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[4/7] Membuat konfigurasi seat map...');

  // Helper: buat daftar kursi untuk grid rows x cols
  const makeSeatGrid = (rows, cols, ticketTypeId, reservedSeats = []) => {
    const seats = [];
    for (let r = 1; r <= rows; r++) {
      const rowLetter = String.fromCharCode(64 + r); // A, B, C, ...
      for (let c = 1; c <= cols; c++) {
        const seatNumber = `${rowLetter}${c}`;
        seats.push({
          seatNumber,
          ticketTypeId,
          status: reservedSeats.includes(seatNumber) ? 'terisi' : 'tersedia',
        });
      }
    }
    return seats;
  };

  // Acara 1: Konser Harmoni — 10 baris x 20 kursi (Reguler) + 2 baris x 10 kursi (VIP)
  const seatMapHarmoni = [
    ...makeSeatGrid(10, 20, 'tt-harmoni-reguler', ['A1','A2','B3','C5','D10','E15','F7','G12','H8','I3']),
    ...(() => {
      const vipSeats = [];
      for (let c = 1; c <= 10; c++) {
        vipSeats.push({
          seatNumber: `K${c}`,
          ticketTypeId: 'tt-harmoni-vip',
          status: [1,2,3,4,5].includes(c) ? 'terisi' : 'tersedia',
        });
        vipSeats.push({
          seatNumber: `L${c}`,
          ticketTypeId: 'tt-harmoni-vip',
          status: [1,2].includes(c) ? 'terisi' : 'tersedia',
        });
      }
      return vipSeats;
    })(),
  ];

  addOp(db.collection('seat_maps').doc(EVENT_IDS[0]), {
    eventId: EVENT_IDS[0],
    rows: 12,
    columns: 20,
    seats: seatMapHarmoni,
    createdAt: ts(daysAgo(20)),
    updatedAt: ts(daysAgo(1)),
  });

  // Acara 2: Liga Futsal — 8 baris x 15 kursi (Reguler) + 2 baris x 10 kursi (VIP)
  const seatMapFutsal = [
    ...makeSeatGrid(8, 15, 'tt-futsal-reguler', ['A1','A2','A3','B1','B2','C4','D5','E6','F7','G8']),
    ...(() => {
      const vipSeats = [];
      for (let c = 1; c <= 10; c++) {
        vipSeats.push({
          seatNumber: `I${c}`,
          ticketTypeId: 'tt-futsal-vip',
          status: c <= 8 ? 'terisi' : 'tersedia',
        });
        vipSeats.push({
          seatNumber: `J${c}`,
          ticketTypeId: 'tt-futsal-vip',
          status: c <= 5 ? 'terisi' : 'tersedia',
        });
      }
      return vipSeats;
    })(),
  ];

  addOp(db.collection('seat_maps').doc(EVENT_IDS[1]), {
    eventId: EVENT_IDS[1],
    rows: 10,
    columns: 15,
    seats: seatMapFutsal,
    createdAt: ts(daysAgo(45)),
    updatedAt: ts(daysAgo(2)),
  });

  // Acara 3: Wayang Kulit — 6 baris x 10 kursi (Reguler) + 1 baris x 5 kursi (VIP)
  const seatMapWayang = [
    ...makeSeatGrid(6, 10, 'tt-wayang-reguler', ['A1','A2','B3','C4','D5','E6','F7']),
    ...(() => {
      const vipSeats = [];
      for (let c = 1; c <= 5; c++) {
        vipSeats.push({
          seatNumber: `G${c}`,
          ticketTypeId: 'tt-wayang-vip',
          status: c <= 3 ? 'terisi' : 'tersedia',
        });
      }
      return vipSeats;
    })(),
  ];

  addOp(db.collection('seat_maps').doc(EVENT_IDS[2]), {
    eventId: EVENT_IDS[2],
    rows: 7,
    columns: 10,
    seats: seatMapWayang,
    createdAt: ts(daysAgo(30)),
    updatedAt: ts(daysAgo(3)),
  });

  // ════════════════════════════════════════════════════════════════════
  // 5. RIWAYAT PEMESANAN DUMMY (5 booking untuk pengguna demo)
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[5/7] Membuat riwayat pemesanan dummy...');

  const SERVICE_FEE = 5000;

  // Booking 1: berhasil — Bali Jazz Festival (selesai)
  const booking1Id = 'booking-demo-001-berhasil-jazz';
  const ticket1Code = uuidv4();
  const ticket2Code = uuidv4();
  const booking1CreatedAt = daysAgo(58);
  const booking1PaidAt = new Date(booking1CreatedAt.getTime() + 10 * 60 * 1000);

  addOp(db.collection('bookings').doc(booking1Id), {
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[5],
    eventName: 'Bali Jazz Festival 2024',
    ticketTypeId: 'tt-jazz-reguler',
    ticketTypeName: 'Reguler',
    quantity: 2,
    pricePerTicket: 300000,
    serviceFee: SERVICE_FEE * 2,
    totalAmount: 300000 * 2 + SERVICE_FEE * 2,
    status: 'berhasil',
    ticketCodes: [ticket1Code, ticket2Code],
    seatNumbers: null,
    ordererName: 'Budi Santoso',
    ordererEmail: 'pengguna@demo.com',
    ordererPhone: '081234567890',
    createdAt: ts(booking1CreatedAt),
    expiresAt: ts(new Date(booking1CreatedAt.getTime() + 15 * 60 * 1000)),
    paidAt: ts(booking1PaidAt),
    cancelledAt: null,
  });

  // Booking 2: berhasil — Bandung Marathon (selesai)
  const booking2Id = 'booking-demo-002-berhasil-marathon';
  const ticket3Code = uuidv4();
  const booking2CreatedAt = daysAgo(43);
  const booking2PaidAt = new Date(booking2CreatedAt.getTime() + 5 * 60 * 1000);

  addOp(db.collection('bookings').doc(booking2Id), {
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[6],
    eventName: 'Bandung Marathon 2024',
    ticketTypeId: 'tt-marathon-half',
    ticketTypeName: 'Half Marathon 21km',
    quantity: 1,
    pricePerTicket: 300000,
    serviceFee: SERVICE_FEE,
    totalAmount: 300000 + SERVICE_FEE,
    status: 'berhasil',
    ticketCodes: [ticket3Code],
    seatNumbers: null,
    ordererName: 'Budi Santoso',
    ordererEmail: 'pengguna@demo.com',
    ordererPhone: '081234567890',
    createdAt: ts(booking2CreatedAt),
    expiresAt: ts(new Date(booking2CreatedAt.getTime() + 15 * 60 * 1000)),
    paidAt: ts(booking2PaidAt),
    cancelledAt: null,
  });

  // Booking 3: menunggu_pembayaran — Konser Harmoni 2025 (akan datang)
  const booking3Id = 'booking-demo-003-menunggu-harmoni';
  const booking3CreatedAt = daysAgo(1);

  addOp(db.collection('bookings').doc(booking3Id), {
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[0],
    eventName: 'Konser Harmoni 2025',
    ticketTypeId: 'tt-harmoni-reguler',
    ticketTypeName: 'Reguler',
    quantity: 2,
    pricePerTicket: 250000,
    serviceFee: SERVICE_FEE * 2,
    totalAmount: 250000 * 2 + SERVICE_FEE * 2,
    status: 'menunggu_pembayaran',
    ticketCodes: [],
    seatNumbers: null,
    ordererName: 'Budi Santoso',
    ordererEmail: 'pengguna@demo.com',
    ordererPhone: '081234567890',
    createdAt: ts(booking3CreatedAt),
    expiresAt: ts(new Date(booking3CreatedAt.getTime() + 15 * 60 * 1000)),
    paidAt: null,
    cancelledAt: null,
  });

  // Booking 4: dibatalkan — Seminar Bisnis Digital (selesai)
  const booking4Id = 'booking-demo-004-dibatalkan-seminar';
  const booking4CreatedAt = daysAgo(35);
  const booking4CancelledAt = new Date(booking4CreatedAt.getTime() + 2 * 24 * 60 * 60 * 1000);

  addOp(db.collection('bookings').doc(booking4Id), {
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[8],
    eventName: 'Seminar Bisnis Digital & E-Commerce 2024',
    ticketTypeId: 'tt-bisnis-reguler',
    ticketTypeName: 'Reguler',
    quantity: 1,
    pricePerTicket: 350000,
    serviceFee: SERVICE_FEE,
    totalAmount: 350000 + SERVICE_FEE,
    status: 'dibatalkan',
    ticketCodes: [],
    seatNumbers: null,
    ordererName: 'Budi Santoso',
    ordererEmail: 'pengguna@demo.com',
    ordererPhone: '081234567890',
    createdAt: ts(booking4CreatedAt),
    expiresAt: ts(new Date(booking4CreatedAt.getTime() + 15 * 60 * 1000)),
    paidAt: null,
    cancelledAt: ts(booking4CancelledAt),
  });

  // Booking 5: kadaluarsa — Pameran Seni Kontemporer (berlangsung)
  const booking5Id = 'booking-demo-005-kadaluarsa-pameran';
  const booking5CreatedAt = daysAgo(3);

  addOp(db.collection('bookings').doc(booking5Id), {
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[4],
    eventName: 'Pameran Seni Kontemporer Nusantara',
    ticketTypeId: 'tt-pameran-seni-umum',
    ticketTypeName: 'Tiket Umum',
    quantity: 3,
    pricePerTicket: 50000,
    serviceFee: SERVICE_FEE * 3,
    totalAmount: 50000 * 3 + SERVICE_FEE * 3,
    status: 'kadaluarsa',
    ticketCodes: [],
    seatNumbers: null,
    ordererName: 'Budi Santoso',
    ordererEmail: 'pengguna@demo.com',
    ordererPhone: '081234567890',
    createdAt: ts(booking5CreatedAt),
    expiresAt: ts(new Date(booking5CreatedAt.getTime() + 15 * 60 * 1000)),
    paidAt: null,
    cancelledAt: null,
  });

  // ════════════════════════════════════════════════════════════════════
  // 6. DOKUMEN TIKET untuk 2 booking berhasil
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[6/7] Membuat dokumen tiket untuk booking berhasil...');

  // Tiket dari Booking 1: Bali Jazz Festival (2 tiket)
  addOp(db.collection('tickets').doc(ticket1Code), {
    bookingId: booking1Id,
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[5],
    eventName: 'Bali Jazz Festival 2024',
    eventDate: ts(daysAgo(60)),
    eventLocation: 'Pantai Seminyak, Bali',
    ticketTypeName: 'Reguler',
    seatNumber: null,
    status: 'sudah_digunakan',
    issuedAt: ts(booking1PaidAt),
    usedAt: ts(daysAgo(60)),
  });

  addOp(db.collection('tickets').doc(ticket2Code), {
    bookingId: booking1Id,
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[5],
    eventName: 'Bali Jazz Festival 2024',
    eventDate: ts(daysAgo(60)),
    eventLocation: 'Pantai Seminyak, Bali',
    ticketTypeName: 'Reguler',
    seatNumber: null,
    status: 'sudah_digunakan',
    issuedAt: ts(booking1PaidAt),
    usedAt: ts(daysAgo(60)),
  });

  // Tiket dari Booking 2: Bandung Marathon (1 tiket)
  addOp(db.collection('tickets').doc(ticket3Code), {
    bookingId: booking2Id,
    userId: DEMO_USER_ID,
    eventId: EVENT_IDS[6],
    eventName: 'Bandung Marathon 2024',
    eventDate: ts(daysAgo(45)),
    eventLocation: 'Gedung Sate, Bandung',
    ticketTypeName: 'Half Marathon 21km',
    seatNumber: null,
    status: 'sudah_digunakan',
    issuedAt: ts(booking2PaidAt),
    usedAt: ts(daysAgo(45)),
  });

  // ════════════════════════════════════════════════════════════════════
  // 7. COMMIT SEMUA BATCH
  // ════════════════════════════════════════════════════════════════════
  functions.logger.info('[7/7] Menyimpan semua data ke Firestore...');

  let totalOps = 0;
  for (let i = 0; i < batches.length; i++) {
    await batches[i].commit();
    functions.logger.info(`Batch ${i + 1}/${batches.length} berhasil di-commit.`);
    totalOps += (i === batches.length - 1) ? opCount : 490;
  }

  functions.logger.info('Data dummy berhasil dimuat ke Firestore.');

  return {
    exists: false,
    message: 'Data dummy berhasil dimuat ke Firestore.',
    seeded: true,
    summary: {
      users: 2,
      organizers: organizers.length,
      events: events.length,
      seatMaps: 3,
      bookings: 5,
      tickets: 3,
    },
  };
});

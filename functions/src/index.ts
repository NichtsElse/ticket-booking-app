import * as functions from 'firebase-functions';
import { createDemoUser } from './create-demo-user';

// Export functions
export { createDemoUser };

// Log untuk debugging
export const helloWorld = functions.https.onRequest((request, response) => {
  functions.logger.info('Hello logs!', {structuredData: true});
  response.send('Hello from Firebase!');
});
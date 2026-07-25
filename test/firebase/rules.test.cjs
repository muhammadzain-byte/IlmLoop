const fs = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, describe, it } = require('node:test');

const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} = require('firebase/firestore');
const {
  get: getDatabaseValue,
  ref: databaseRef,
  set: setDatabaseValue,
} = require('firebase/database');
const {
  deleteObject,
  getBytes,
  ref: storageRef,
  uploadBytes,
} = require('firebase/storage');

const PROJECT_ID = 'demo-ilmloop';
const EXCHANGE_ID = 'abcdefghijklmnopqrst';
const OFFER_ID = `${EXCHANGE_ID}_offer`;
const REQUEST_ID = `${EXCHANGE_ID}_request`;
const PROVIDER_EXCHANGE_ID = 'bcdefghijklmnopqrstu';
const PROVIDER_OFFER_ID = `${PROVIDER_EXCHANGE_ID}_offer`;
const PROVIDER_REQUEST_ID = `${PROVIDER_EXCHANGE_ID}_request`;
const CHAT_ID = 'alice_bob';

let testEnvironment;

function readRules(fileName) {
  return fs.readFileSync(path.join(process.cwd(), fileName), 'utf8');
}

function firestoreFor(userId) {
  return testEnvironment.authenticatedContext(userId).firestore();
}

function skillPair(timestampValue = serverTimestamp()) {
  const common = {
    description: 'Practical lessons for beginners.',
    duration: '60 minutes',
    exchangeId: EXCHANGE_ID,
    experienceLevel: 'Beginner',
    location: 'Online',
    mode: 'Remote',
    timestamp: timestampValue,
    userId: 'alice',
    userName: 'Alice',
  };

  const offer = {
    ...common,
    type: 'offer',
    title: 'JavaScript tutoring',
    category: 'Technology',
  };
  const requested = {
    ...common,
    type: 'request',
    title: 'Conversational Spanish',
    category: 'Languages',
    exchangeSkill: offer.title,
    exchangeDescription: offer.description,
    exchangeCategory: offer.category,
  };

  return { offer, requested };
}

async function createSkillPair(database = firestoreFor('alice')) {
  const { offer, requested } = skillPair();
  const batch = writeBatch(database);
  batch.set(doc(database, 'skills', OFFER_ID), offer);
  batch.set(doc(database, 'skills', REQUEST_ID), requested);
  await batch.commit();
}

function chatDocument(timestampValue = serverTimestamp()) {
  return {
    participants: ['alice', 'bob'],
    participantNames: { alice: 'Alice', bob: 'Bob' },
    lastMessage: 'Chat started from marketplace',
    lastMessageTime: timestampValue,
    createdAt: timestampValue,
    isActive: true,
    unreadCount: { alice: 0, bob: 0 },
  };
}

async function createChat(database = firestoreFor('alice')) {
  await setDoc(doc(database, 'chats', CHAT_ID), chatDocument());
}

function sessionDocument({
  status = 'pending',
  timestampValue = serverTimestamp(),
} = {}) {
  return {
    skillId: PROVIDER_OFFER_ID,
    skillTitle: 'JavaScript tutoring',
    providerId: 'bob',
    providerName: 'Bob',
    requesterId: 'alice',
    requesterName: 'Alice',
    dateTime: Timestamp.fromDate(new Date(Date.now() + 86_400_000)),
    notes: '',
    status,
    createdAt: timestampValue,
  };
}

async function seedProviderSkill() {
  const timestamp = Timestamp.now();
  const common = {
    description: 'Practical lessons for beginners.',
    duration: '60 minutes',
    exchangeId: PROVIDER_EXCHANGE_ID,
    experienceLevel: 'Beginner',
    location: 'Online',
    mode: 'Remote',
    timestamp,
    userId: 'bob',
    userName: 'Bob',
  };
  const offer = {
    ...common,
    type: 'offer',
    title: 'JavaScript tutoring',
    category: 'Technology',
  };
  const requested = {
    ...common,
    type: 'request',
    title: 'Conversational Spanish',
    category: 'Languages',
    exchangeSkill: offer.title,
    exchangeDescription: offer.description,
    exchangeCategory: offer.category,
  };

  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const database = context.firestore();
    const batch = writeBatch(database);
    batch.set(doc(database, 'skills', PROVIDER_OFFER_ID), offer);
    batch.set(doc(database, 'skills', PROVIDER_REQUEST_ID), requested);
    await batch.commit();
  });
}

async function seedSession(sessionId, status = 'confirmed') {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      doc(context.firestore(), 'sessions', sessionId),
      sessionDocument({ status, timestampValue: Timestamp.now() }),
    );
  });
}

function reviewDocument(sessionId, timestampValue = serverTimestamp()) {
  return {
    reviewerId: 'alice',
    reviewerName: 'Alice',
    rating: 5,
    review: 'Clear and helpful.',
    skillTitle: 'JavaScript tutoring',
    sessionId,
    timestamp: timestampValue,
  };
}

before(async function initializeEmulators() {
  testEnvironment = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readRules('firestore.rules'),
    },
    database: {
      host: '127.0.0.1',
      port: 9000,
      rules: readRules('database.rules.json'),
    },
    storage: {
      host: '127.0.0.1',
      port: 9199,
      rules: readRules('storage.rules'),
    },
  });
});

beforeEach(async function clearEmulators() {
  await testEnvironment.clearFirestore();
  await testEnvironment.clearDatabase();
  await testEnvironment.clearStorage();
});

after(async function shutDownEmulators() {
  await testEnvironment.cleanup();
});

describe('Cloud Firestore rules', () => {
  describe('paired skills', () => {
    it('allows only an atomic, deterministic, schema-valid owner pair', async () => {
      await assertSucceeds(createSkillPair());

      const alice = firestoreFor('alice');
      await assertSucceeds(getDoc(doc(alice, 'skills', OFFER_ID)));
    });

    it('denies a single document, a wrong ID, malformed fields, and extras', async () => {
      const alice = firestoreFor('alice');
      const { offer, requested } = skillPair();

      await assertFails(setDoc(doc(alice, 'skills', OFFER_ID), offer));

      const wrongIdBatch = writeBatch(alice);
      wrongIdBatch.set(doc(alice, 'skills', 'wrong_offer'), offer);
      wrongIdBatch.set(doc(alice, 'skills', REQUEST_ID), requested);
      await assertFails(wrongIdBatch.commit());

      const malformedBatch = writeBatch(alice);
      malformedBatch.set(doc(alice, 'skills', OFFER_ID), {
        ...offer,
        timestamp: 'not-a-timestamp',
      });
      malformedBatch.set(doc(alice, 'skills', REQUEST_ID), requested);
      await assertFails(malformedBatch.commit());

      const extraFieldBatch = writeBatch(alice);
      extraFieldBatch.set(doc(alice, 'skills', OFFER_ID), {
        ...offer,
        isFeatured: true,
      });
      extraFieldBatch.set(doc(alice, 'skills', REQUEST_ID), requested);
      await assertFails(extraFieldBatch.commit());
    });

    it('requires pair-consistent edits and preserves exchange identity', async () => {
      await createSkillPair();
      const alice = firestoreFor('alice');

      await assertSucceeds(
        updateDoc(doc(alice, 'skills', REQUEST_ID), {
          title: 'Advanced conversational Spanish',
          updatedAt: serverTimestamp(),
        }),
      );

      await assertFails(
        updateDoc(doc(alice, 'skills', OFFER_ID), {
          title: 'Modern JavaScript tutoring',
          updatedAt: serverTimestamp(),
        }),
      );

      const pairUpdate = writeBatch(alice);
      pairUpdate.update(doc(alice, 'skills', OFFER_ID), {
        title: 'Modern JavaScript tutoring',
        updatedAt: serverTimestamp(),
      });
      pairUpdate.update(doc(alice, 'skills', REQUEST_ID), {
        exchangeSkill: 'Modern JavaScript tutoring',
        updatedAt: serverTimestamp(),
      });
      await assertSucceeds(pairUpdate.commit());

      await assertFails(
        updateDoc(doc(alice, 'skills', OFFER_ID), {
          exchangeId: 'zyxwvutsrqponmlkjihg',
          updatedAt: serverTimestamp(),
        }),
      );
    });

    it('allows only atomic pair deletion by the owner', async () => {
      await createSkillPair();
      const alice = firestoreFor('alice');

      await assertFails(deleteDoc(doc(alice, 'skills', OFFER_ID)));

      const deletion = writeBatch(alice);
      deletion.delete(doc(alice, 'skills', OFFER_ID));
      deletion.delete(doc(alice, 'skills', REQUEST_ID));
      await assertSucceeds(deletion.commit());
    });
  });

  describe('chats and messages', () => {
    it('allows an authenticated transaction to read a missing chat safely', async () => {
      const result = await assertSucceeds(
        getDoc(doc(firestoreFor('alice'), 'chats', CHAT_ID)),
      );
      if (result.exists()) {
        throw new Error('Expected the deterministic chat to be absent.');
      }
    });

    it('requires canonical participants and keeps existing chats private', async () => {
      await assertSucceeds(createChat());

      await assertFails(
        getDoc(doc(firestoreFor('mallory'), 'chats', CHAT_ID)),
      );

      const reversed = {
        ...chatDocument(),
        participants: ['bob', 'alice'],
        participantNames: { bob: 'Bob', alice: 'Alice' },
        unreadCount: { bob: 0, alice: 0 },
      };
      await assertFails(
        setDoc(doc(firestoreFor('bob'), 'chats', CHAT_ID), reversed),
      );
    });

    it('allows operational metadata updates but denies identity changes and deletion', async () => {
      await createChat();
      const alice = firestoreFor('alice');
      const chat = doc(alice, 'chats', CHAT_ID);

      await assertSucceeds(
        updateDoc(chat, {
          lastMessage: 'Hello Bob',
          lastMessageTime: serverTimestamp(),
          isActive: true,
        }),
      );
      await assertFails(
        updateDoc(chat, {
          participantNames: { alice: 'Bob', bob: 'Alice' },
        }),
      );
      await assertFails(deleteDoc(chat));
    });

    it('accepts valid messages and denies malformed, spoofed, edited, or deleted messages', async () => {
      await createChat();
      const alice = firestoreFor('alice');
      const message = doc(alice, 'chats', CHAT_ID, 'messages', 'message-1');

      await assertSucceeds(
        setDoc(message, {
          senderId: 'alice',
          receiverId: 'bob',
          message: 'Hello Bob',
          timestamp: serverTimestamp(),
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'chats', CHAT_ID, 'messages', 'spoofed'), {
          senderId: 'bob',
          receiverId: 'alice',
          message: 'Forged message',
          timestamp: serverTimestamp(),
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'chats', CHAT_ID, 'messages', 'malformed'), {
          senderId: 'alice',
          receiverId: 'bob',
          message: 42,
          timestamp: 'now',
        }),
      );
      await assertFails(updateDoc(message, { senderId: 'bob' }));
      await assertFails(deleteDoc(message));
    });
  });

  describe('sessions and reviews', () => {
    it('validates session schema and participant-only state transitions', async () => {
      await seedProviderSkill();
      const alice = firestoreFor('alice');
      const session = doc(alice, 'sessions', 'session-1');
      await assertSucceeds(setDoc(session, sessionDocument()));

      await assertFails(
        setDoc(doc(alice, 'sessions', 'bad-session'), {
          ...sessionDocument(),
          dateTime: 'tomorrow',
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'sessions', 'past-session'), {
          ...sessionDocument(),
          dateTime: Timestamp.fromDate(new Date(Date.now() - 86_400_000)),
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'sessions', 'forged-provider'), {
          ...sessionDocument(),
          providerId: 'mallory',
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'sessions', 'forged-skill'), {
          ...sessionDocument(),
          skillId: PROVIDER_REQUEST_ID,
          skillTitle: 'Conversational Spanish',
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'sessions', 'forged-title'), {
          ...sessionDocument(),
          skillTitle: 'A different skill',
        }),
      );
      await assertFails(
        updateDoc(session, {
          status: 'confirmed',
          updatedAt: serverTimestamp(),
        }),
      );
      await assertSucceeds(
        updateDoc(doc(firestoreFor('bob'), 'sessions', 'session-1'), {
          status: 'confirmed',
          updatedAt: serverTimestamp(),
        }),
      );
      await assertFails(
        updateDoc(doc(firestoreFor('mallory'), 'sessions', 'session-1'), {
          status: 'cancelled',
          updatedAt: serverTimestamp(),
        }),
      );
    });

    it('allows one deterministic review by the opposite participant of a confirmed session', async () => {
      const sessionId = 'confirmed-session';
      const reviewId = `${sessionId}_alice`;
      await seedSession(sessionId, 'confirmed');
      const alice = firestoreFor('alice');
      const review = doc(alice, 'reviews', 'bob', 'items', reviewId);

      await assertSucceeds(setDoc(review, reviewDocument(sessionId)));
      await assertFails(setDoc(review, reviewDocument(sessionId)));
      await assertFails(
        setDoc(
          doc(alice, 'reviews', 'bob', 'items', 'random-auto-id'),
          reviewDocument(sessionId),
        ),
      );
      await assertFails(updateDoc(review, { rating: 1 }));
      await assertFails(deleteDoc(review));
    });

    it('denies reviews for pending sessions and unrelated users', async () => {
      await seedSession('pending-session', 'pending');
      const alice = firestoreFor('alice');
      await assertFails(
        setDoc(
          doc(
            alice,
            'reviews',
            'bob',
            'items',
            'pending-session_alice',
          ),
          reviewDocument('pending-session'),
        ),
      );

      await seedSession('confirmed-session', 'confirmed');
      await assertFails(
        setDoc(
          doc(
            firestoreFor('mallory'),
            'reviews',
            'bob',
            'items',
            'confirmed-session_mallory',
          ),
          {
            ...reviewDocument('confirmed-session'),
            reviewerId: 'mallory',
            reviewerName: 'Mallory',
          },
        ),
      );
    });
  });

  describe('notifications and private tokens', () => {
    it('allows a relationship-bound chat notification and owner read transition', async () => {
      await createChat();
      const notification = doc(
        firestoreFor('alice'),
        'notifications',
        'bob',
        'items',
        'chat-notification',
      );
      await assertSucceeds(
        setDoc(notification, {
          title: 'New message from Alice',
          body: 'Hello Bob',
          type: 'chat',
          timestamp: serverTimestamp(),
          senderId: 'alice',
          read: false,
          relatedId: CHAT_ID,
        }),
      );

      const bobNotification = doc(
        firestoreFor('bob'),
        'notifications',
        'bob',
        'items',
        'chat-notification',
      );
      await assertSucceeds(updateDoc(bobNotification, { read: true }));
      await assertFails(updateDoc(bobNotification, { body: 'Rewritten' }));
    });

    it('denies arbitrary, malformed, spoofed, and unrelated notifications', async () => {
      await createChat();
      const alice = firestoreFor('alice');
      const base = {
        title: 'New message',
        body: 'Hello',
        type: 'chat',
        timestamp: serverTimestamp(),
        senderId: 'alice',
        read: false,
        relatedId: CHAT_ID,
      };

      await assertFails(
        setDoc(
          doc(alice, 'notifications', 'charlie', 'items', 'unrelated'),
          base,
        ),
      );
      await assertFails(
        setDoc(doc(alice, 'notifications', 'bob', 'items', 'extra'), {
          ...base,
          actionUrl: 'https://example.invalid',
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'notifications', 'bob', 'items', 'read'), {
          ...base,
          read: true,
        }),
      );
      await assertFails(
        setDoc(doc(alice, 'notifications', 'bob', 'items', 'arbitrary'), {
          ...base,
          type: 'marketplace',
        }),
      );
      await assertFails(
        setDoc(
          doc(
            firestoreFor('mallory'),
            'notifications',
            'bob',
            'items',
            'spoofed',
          ),
          base,
        ),
      );
    });

    it('allows session, rating, and self skill-post notifications only for their referenced data', async () => {
      await seedSession('confirmed-session', 'confirmed');
      const alice = firestoreFor('alice');

      await assertSucceeds(
        setDoc(
          doc(alice, 'notifications', 'bob', 'items', 'session-event'),
          {
            title: 'Session update',
            body: 'The session is ready.',
            type: 'session',
            timestamp: serverTimestamp(),
            senderId: 'alice',
            read: false,
            relatedId: 'confirmed-session',
          },
        ),
      );

      const reviewId = 'confirmed-session_alice';
      await assertSucceeds(
        setDoc(
          doc(alice, 'reviews', 'bob', 'items', reviewId),
          reviewDocument('confirmed-session'),
        ),
      );
      await assertSucceeds(
        setDoc(doc(alice, 'notifications', 'bob', 'items', 'rating-event'), {
          title: 'New rating from Alice',
          body: 'You received a 5.0 star rating!',
          type: 'rating',
          timestamp: serverTimestamp(),
          senderId: 'alice',
          read: false,
          relatedId: reviewId,
          rating: 5,
        }),
      );

      await createSkillPair(alice);
      await assertSucceeds(
        setDoc(
          doc(alice, 'notifications', 'alice', 'items', 'skill-posted'),
          {
            title: 'Skill Offer Posted!',
            body: 'Your skill offer is now live.',
            type: 'skill_posted',
            timestamp: serverTimestamp(),
            senderId: 'alice',
            read: false,
            relatedId: OFFER_ID,
            skillTitle: 'JavaScript tutoring',
            skillType: 'offer',
            category: 'Technology',
          },
        ),
      );
    });

    it('keeps the messaging token private and schema constrained', async () => {
      const alice = firestoreFor('alice');
      const token = doc(alice, 'users', 'alice', 'private', 'messaging');
      await assertSucceeds(
        setDoc(token, {
          fcmToken: 'test-fcm-token',
          lastTokenUpdate: serverTimestamp(),
        }),
      );
      await assertSucceeds(getDoc(token));
      await assertFails(
        getDoc(
          doc(
            firestoreFor('bob'),
            'users',
            'alice',
            'private',
            'messaging',
          ),
        ),
      );
      await assertFails(
        setDoc(doc(alice, 'users', 'alice', 'private', 'other'), {
          fcmToken: 'leaked-token',
          lastTokenUpdate: serverTimestamp(),
        }),
      );
      await assertFails(
        setDoc(token, {
          fcmToken: 42,
          lastTokenUpdate: serverTimestamp(),
        }),
      );
    });

    it('keeps account email private with an exact owner-only schema', async () => {
      const alice = firestoreFor('alice');
      const account = doc(alice, 'users', 'alice', 'private', 'account');
      await assertSucceeds(
        setDoc(account, {
          email: 'alice@example.com',
          updatedAt: serverTimestamp(),
        }),
      );
      await assertSucceeds(getDoc(account));
      await assertFails(
        getDoc(
          doc(
            firestoreFor('bob'),
            'users',
            'alice',
            'private',
            'account',
          ),
        ),
      );
      await assertFails(
        setDoc(account, {
          email: 'alice@example.com',
          role: 'admin',
          updatedAt: serverTimestamp(),
        }),
      );
    });
  });

  describe('public user profiles', () => {
    it('supports partial presence creation and typed profile updates', async () => {
      const alice = firestoreFor('alice');
      const profile = doc(alice, 'users', 'alice');
      await assertSucceeds(
        setDoc(profile, {
          isOnline: true,
          lastSeen: serverTimestamp(),
        }),
      );
      await assertSucceeds(
        setDoc(
          profile,
          {
            name: 'Alice',
            bio: 'Peer learner',
            skillsOffered: ['JavaScript'],
            skillsRequested: ['Spanish'],
            createdAt: serverTimestamp(),
            updatedAt: serverTimestamp(),
          },
          { merge: true },
        ),
      );
      await assertSucceeds(getDoc(profile));
    });

    it('denies public email, token, rating, arbitrary fields, malformed types, and non-owner writes', async () => {
      const alice = firestoreFor('alice');
      const profile = doc(alice, 'users', 'alice');
      for (const forbidden of [
        { email: 'alice@example.com' },
        { fcmToken: 'public-token' },
        { averageRating: 5 },
        { role: 'admin' },
        { isOnline: 'yes' },
      ]) {
        await assertFails(setDoc(profile, forbidden));
      }
      await assertFails(
        setDoc(doc(firestoreFor('bob'), 'users', 'alice'), {
          name: 'Impostor',
        }),
      );
    });
  });
});

describe('Realtime Database rules', () => {
  it('allows signed-in presence reads and only valid owner writes', async () => {
    const aliceDatabase = testEnvironment.authenticatedContext('alice').database();
    const alicePresence = databaseRef(aliceDatabase, 'presence/alice');
    const validPresence = {
      online: true,
      lastSeen: Date.now() - 1000,
      timestamp: Date.now() - 1000,
    };

    await assertSucceeds(setDatabaseValue(alicePresence, validPresence));
    await assertSucceeds(
      getDatabaseValue(databaseRef(aliceDatabase, 'presence')),
    );
    await assertFails(
      setDatabaseValue(
        databaseRef(
          testEnvironment.authenticatedContext('bob').database(),
          'presence/alice',
        ),
        validPresence,
      ),
    );
    await assertFails(
      setDatabaseValue(alicePresence, {
        ...validPresence,
        role: 'admin',
      }),
    );
    await assertFails(
      getDatabaseValue(
        databaseRef(testEnvironment.unauthenticatedContext().database(), 'presence'),
      ),
    );
  });
});

describe('Cloud Storage rules', () => {
  it('allows authenticated profile-photo reads and owner image writes only', async () => {
    const aliceStorage = testEnvironment.authenticatedContext('alice').storage();
    const alicePhoto = storageRef(aliceStorage, 'profile_photos/alice.jpg');
    const imageBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);

    await assertSucceeds(
      uploadBytes(alicePhoto, imageBytes, { contentType: 'image/jpeg' }),
    );
    await assertSucceeds(
      getBytes(
        storageRef(
          testEnvironment.authenticatedContext('bob').storage(),
          'profile_photos/alice.jpg',
        ),
      ),
    );
    await assertFails(
      getBytes(
        storageRef(
          testEnvironment.unauthenticatedContext().storage(),
          'profile_photos/alice.jpg',
        ),
      ),
    );
    await assertFails(
      uploadBytes(
        storageRef(aliceStorage, 'profile_photos/bob.jpg'),
        imageBytes,
        { contentType: 'image/jpeg' },
      ),
    );
    await assertFails(
      uploadBytes(alicePhoto, imageBytes, { contentType: 'text/plain' }),
    );
    await assertFails(
      uploadBytes(alicePhoto, new Uint8Array(5 * 1024 * 1024), {
        contentType: 'image/jpeg',
      }),
    );
    await assertSucceeds(deleteObject(alicePhoto));
  });
});
